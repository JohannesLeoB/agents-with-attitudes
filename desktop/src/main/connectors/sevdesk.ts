// sevDesk, as Sources/Connectors/Sevdesk has it: API v1 on my.sevdesk.de, the token in the Authorization header as it is, 404 is "not there".
// It reads contacts and offers (orders of type AN), looks into the account for what an offer needs (TenantFinding) and files an offer draft (OfferDraftClient).
import type { OfferDraft, SevdeskContact, SevdeskOrder } from '../../shared/connector_record'
import { message } from '../settings'
import { refuse } from './failure'
import { endpoint, list, num, object, send, str, url, type Call, type Query } from './http'
import type { Definition } from './types'
import type { Values } from './store'

const base = () => endpoint('sevdesk', 'https://my.sevdesk.de/api/v1')
const versionPath = 'Tools/bookkeepingSystemVersion'
const offerType = 'AN'
const draftStatus = 100

/** SevdeskClient.send: undefined for a 404. */
async function call(values: Values, path: string, options: Call & { query?: Query } = {}) {
  if (!values.token) return refuse('connector.fail.notSet')
  const answer = await send(url(base(), path, options.query), {
    ...options,
    query: undefined,
    accept: [404],
    headers: { Authorization: values.token, Accept: 'application/json' },
  })
  return answer.status === 404 ? undefined : answer
}

const objects = (answer: { json: () => unknown } | undefined): unknown => (answer ? object(answer.json()).objects : undefined)

const text = (value: unknown): string | undefined => {
  const found = str(value)
  return found === '' ? undefined : found
}

function contactOf(entry: Record<string, unknown>): SevdeskContact {
  return { id: text(entry.id) ?? '', name: text(entry.name) ?? '', customerNumber: text(entry.customerNumber) }
}

function orderOf(entry: Record<string, unknown>): SevdeskOrder {
  const amount = (value: unknown) => num(value) ?? 0
  return {
    id: text(entry.id) ?? '',
    number: text(entry.orderNumber),
    type: text(entry.orderType) ?? '',
    status: text(entry.status) ?? '',
    net: amount(entry.sumNet),
    tax: amount(entry.sumTax),
    gross: amount(entry.sumGross),
    contact: text(entry.contact && typeof entry.contact === 'object' ? (entry.contact as Record<string, unknown>).id : undefined),
    note: text(entry.customerInternalNote),
    header: text(entry.header),
  }
}

async function orders(values: Values, type = offerType): Promise<SevdeskOrder[]> {
  const found = objects(await call(values, 'Order', { query: { orderType: type } }))
  return found === undefined ? [] : list(found).map((entry) => orderOf(object(entry)))
}

async function order(values: Values, id: string): Promise<SevdeskOrder | undefined> {
  const found = objects(await call(values, 'Order/' + encodeURIComponent(id)))
  const first = found === undefined ? undefined : list(found)[0]
  return first === undefined ? undefined : orderOf(object(first))
}

async function contact(values: Values, id: string): Promise<SevdeskContact | undefined> {
  const found = objects(await call(values, 'Contact/' + encodeURIComponent(id)))
  const first = found === undefined ? undefined : list(found)[0]
  return first === undefined ? undefined : contactOf(object(first))
}

type Candidate = { id: string; name?: string; contactPerson: boolean }
type Match = { kind: 'none' } | { kind: 'unique'; id: string; name?: string } | { kind: 'person'; name?: string } | { kind: 'ambiguous'; candidates: Candidate[] }

const hasParent = (entry: Record<string, unknown>) => !!(entry.parent && typeof entry.parent === 'object' && text((entry.parent as Record<string, unknown>).id))

function contactName(entry: Record<string, unknown>): string | undefined {
  const name = text(entry.name)
  if (name) return name
  const parts = [text(entry.surename), text(entry.familyname)].filter((part): part is string => !!part)
  return parts.length ? parts.join(' ') : undefined
}

/** SevdeskResponseParser.resolve: no candidate, one (a contact person alone is not a company), or several. */
function resolve(found: Candidate[]): Match {
  if (found.length === 0) return { kind: 'none' }
  if (found.length === 1) return found[0].contactPerson ? { kind: 'person', name: found[0].name } : { kind: 'unique', id: found[0].id, name: found[0].name }
  return { kind: 'ambiguous', candidates: found }
}

async function match(values: Values, by: 'customerNumber' | 'name', wanted: string): Promise<Match> {
  const trimmed = wanted.trim()
  if (!trimmed) return { kind: 'none' }
  const found = objects(await call(values, 'Contact', { query: { [by]: trimmed, depth: 1 } }))
  if (found === undefined) return { kind: 'none' }
  const candidates = list(found).flatMap((value): Candidate[] => {
    const entry = object(value)
    const id = text(entry.id)
    if (!id) return []
    if (by === 'customerNumber') return text(entry.customerNumber)?.trim() === trimmed ? [{ id, name: contactName(entry), contactPerson: hasParent(entry) }] : []
    const name = contactName(entry)
    return name && name.toLowerCase() === trimmed.toLowerCase() ? [{ id, name, contactPerson: hasParent(entry) }] : []
  })
  return resolve(candidates)
}

type Gap = { key: string; args: string[] }

type Tenant = {
  version?: string
  template?: { orderId: string; contactPersonId?: string; addressCountryId?: string; taxRuleId?: string; taxRate?: number; taxType?: string; currency?: string }
  units: { id: string; name: string }[]
  positionTaxRate?: number
  nextNumber?: string
  gaps: Gap[]
}

/** The most frequent tax rate of the positions, the larger one on a tie (SevdeskResponseParser.positionTaxRate). */
function positionRate(positions: Record<string, unknown>[]): number | undefined {
  const rates = positions.map((entry) => num(entry.taxRate)).filter((rate): rate is number => rate !== undefined)
  if (!rates.length) return undefined
  const counts = new Map<number, number>()
  for (const rate of rates) counts.set(rate, (counts.get(rate) ?? 0) + 1)
  return [...counts.entries()].sort((a, b) => (a[1] !== b[1] ? b[1] - a[1] : b[0] - a[0]))[0][0]
}

/** SevdeskClient.tenant: what the account's first offer (or the one with this number) says about the owner, the country, the tax and the units, and the next offer number. */
async function tenant(values: Values, orderNumber?: string): Promise<Tenant> {
  const gaps: Gap[] = []
  const gap = (key: string, ...args: string[]) => gaps.push({ key: 'sevdesk.gap.' + key, args })
  const numbered = !!orderNumber

  const versionAnswer = objects(await call(values, versionPath))
  const versionEntry = Array.isArray(versionAnswer) ? versionAnswer[0] : versionAnswer
  const version = versionEntry && typeof versionEntry === 'object' ? text((versionEntry as Record<string, unknown>).version) : undefined
  if (!version) gap('versionUnreadable')

  const found = objects(await call(values, 'Order', { query: { orderType: offerType, limit: 1, ...(numbered ? { orderNumber } : {}) } }))
  const first = Array.isArray(found) && found[0] && typeof found[0] === 'object' ? (found[0] as Record<string, unknown>) : undefined
  const nested = (key: string) => (first && first[key] && typeof first[key] === 'object' ? text((first[key] as Record<string, unknown>).id) : undefined)
  const template = first && text(first.id)
    ? {
        orderId: text(first.id)!,
        contactPersonId: nested('contactPerson'),
        addressCountryId: nested('addressCountry'),
        taxRuleId: nested('taxRule'),
        taxRate: num(first.taxRate),
        taxType: text(first.taxType),
        currency: text(first.currency),
      }
    : undefined
  if (template) {
    if (!template.contactPersonId) gap('contactPersonMissing')
    if (!template.addressCountryId) gap('addressCountryMissing')
    if (template.taxRate === undefined) gap('taxRateMissing')
  } else gap(numbered ? 'noOfferForNumber' : 'noOffer')

  let units: Tenant['units'] = []
  let positionTaxRate: number | undefined
  if (template) {
    const positions = objects(await call(values, `Order/${template.orderId}/getPositions`, { query: { embed: 'unity' } }))
    if (Array.isArray(positions)) {
      const seen = new Set<string>()
      for (const position of positions.map(object)) {
        const unity = position.unity && typeof position.unity === 'object' ? (position.unity as Record<string, unknown>) : undefined
        const id = text(unity?.id)
        const name = text(unity?.name) ?? text(unity?.translationCode)
        if (id && name && !seen.has(id)) {
          seen.add(id)
          units.push({ id, name })
        }
      }
      positionTaxRate = positionRate(positions.map(object))
    }
    if (!units.length) gap('unitsMissing')
    if (positionTaxRate === undefined) gap('positionTaxRateMissing')
    if (template.taxRate !== undefined && positionTaxRate !== undefined && template.taxRate !== positionTaxRate) gap('taxRateMismatch', String(template.taxRate), String(positionTaxRate))
  }

  const numberAnswer = objects(await call(values, 'Order/Factory/getNextOrderNumber', { query: { orderType: offerType, useNextNumber: false } }))
  let nextNumber: string | undefined
  if (typeof numberAnswer === 'string' && numberAnswer) nextNumber = numberAnswer
  else if (numberAnswer && typeof numberAnswer === 'object' && !Array.isArray(numberAnswer))
    for (const key of ['orderNumber', 'nextOrderNumber', 'number', 'value']) nextNumber ??= text((numberAnswer as Record<string, unknown>)[key])
  else if (Array.isArray(numberAnswer) && typeof numberAnswer[0] === 'string' && numberAnswer[0]) nextNumber = numberAnswer[0]
  if (!nextNumber) gap('nextNumberUnavailable')

  return { version, template, units, positionTaxRate, nextNumber, gaps }
}

/** The gaps that stop an offer draft (OfferDraftClient.fatal). */
const fatal = ['noOffer', 'noOfferForNumber', 'contactPersonMissing', 'addressCountryMissing', 'unitsMissing', 'nextNumberUnavailable'].map((name) => 'sevdesk.gap.' + name)

const day = (date: Date) => date.toISOString().slice(0, 10)

/** OfferDraftClient.save: finds the customer (by number, then by name), takes owner, country, unit and tax from the template offer, and saves a draft (status 100) with one position per line. Answers the text the person reads. */
async function saveOffer(values: Values, draft: OfferDraft): Promise<string> {
  let found = await match(values, 'customerNumber', draft.customer)
  if (found.kind === 'none') found = await match(values, 'name', draft.customer)
  let contactId: string
  switch (found.kind) {
    case 'unique': contactId = found.id; break
    case 'none': return refuse('sevdesk.offer.noContact', draft.customer)
    case 'person': return refuse('sevdesk.offer.personOnly', found.name ?? draft.customer)
    case 'ambiguous': return refuse('sevdesk.offer.manyContacts', draft.customer, found.candidates.flatMap((c) => (c.name ? [c.name] : [])).join(', '))
  }
  const finding = await tenant(values)
  const blocking = finding.gaps.filter((entry) => fatal.includes(entry.key))
  const taxRate = finding.positionTaxRate ?? finding.template?.taxRate
  const template = finding.template
  const unit = finding.units[0]
  if (blocking.length || !template?.contactPersonId || !template.addressCountryId || !unit || !finding.nextNumber || taxRate === undefined) {
    const missing = (blocking.length ? blocking : [{ key: 'sevdesk.gap.taxRateMissing', args: [] }]).map((entry) => message(entry.key, ...entry.args))
    return refuse('sevdesk.offer.gaps', missing.join(' '))
  }
  const order: Record<string, unknown> = {
    objectName: 'Order', mapAll: true, orderNumber: finding.nextNumber, orderType: offerType,
    contact: { id: contactId, objectName: 'Contact' }, contactPerson: { id: template.contactPersonId, objectName: 'SevUser' },
    addressCountry: { id: template.addressCountryId, objectName: 'StaticCountry' }, orderDate: day(new Date()),
    status: draftStatus, header: draft.title, version: 0, taxRate, currency: template.currency ?? 'EUR',
  }
  if (template.taxRuleId) order.taxRule = { id: template.taxRuleId, objectName: 'TaxRule' }
  else order.taxType = template.taxType ?? 'default'
  const positions = draft.positions.map((position) => ({
    objectName: 'OrderPos', mapAll: true, quantity: 1, price: position.amountNet, name: position.label, unity: { id: unit.id, objectName: 'Unity' }, taxRate,
  }))
  const answer = await call(values, 'Order/Factory/saveOrder', { method: 'POST', json: { order, orderPosSave: positions } })
  if (!answer) return refuse('connector.fail.shape')
  const saved = object(object(answer.json()).objects).order
  const number = saved && typeof saved === 'object' ? (text((saved as Record<string, unknown>).orderNumber) ?? text((saved as Record<string, unknown>).id)) : undefined
  return message('sevdesk.offer.saved', number ?? finding.nextNumber)
}

export const sevdesk: Definition = {
  id: 'sevdesk',
  fields: [{ id: 'token', secret: true }],
  keychain: ['token'],
  /** SevdeskCheck: the bookkeeping system's version can be read. */
  async check(values) {
    await call(values, versionPath)
    return undefined
  },
  ops: {
    contact: (values, [id]) => contact(values, id),
    order: (values, [id]) => order(values, id),
    orders: (values, [type]) => orders(values, type),
    findContact: async (values, [customer]) => {
      let found = await match(values, 'customerNumber', customer)
      if (found.kind === 'none') found = await match(values, 'name', customer)
      return found
    },
    tenant: (values, [orderNumber]) => tenant(values, orderNumber),
    saveOffer: (values, [draft]) => saveOffer(values, draft),
  },
}

