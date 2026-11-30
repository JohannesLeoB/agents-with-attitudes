// The assistant's tools of the estimator: `estimate_project` makes an estimate with the same engine the Projects and Draws areas use, and `import_offer_positions` hands over the price positions
// the assistant read in an offer. A position taken in is only pending; it becomes an anchor of the estimator when the user confirms it in the estimate card of a project.
import { createHash } from 'node:crypto'
import type { Card } from '../shared/estimate/engine'
import type { Position } from '../shared/estimate/learning'
import { note, type Note } from '../shared/estimate/notes'
import type { ComponentType } from '../shared/estimate/types'
import { SaidError, foreign, object, text, type Context, type Outcome, type Tool } from './assistant_tools'
import { estimator, lookupIn, sentence, theLedger } from './estimate'
import type { Schema } from './assistant_validate'

const COMPONENT_TYPES: ComponentType[] = ['base_cabinet_run', 'island', 'tall_cabinet_block', 'wall_cabinets', 'stone_countertop', 'worktop_scope', 'appliance_scope', 'drawer_addon', 'delivery', 'installation', 'project_logistics', 'aggregate_kitchen', 'other']
const number = (description: string): Schema => ({ type: 'number', description })

const euro = (value: number, language: 'de' | 'en') => `${Math.round(value).toLocaleString(language === 'en' ? 'en-GB' : 'de-DE')} €`

/** The card as lines the model reads: the range, where each base value came from, what is open. */
function summary(card: Card, language: 'de' | 'en'): string[] {
  const say = (value: Note) => sentence(value, language)
  const label = lookupIn(language)
  const lines = [
    say(note('estimate.card.summary', card.model === 'cabinet' ? 'estimate.model.cabinet' : 'estimate.model.evidence', euro(card.minNet, language), euro(card.midNet, language), euro(card.maxNet, language), String(Math.round(card.confidence * 100)))),
  ]
  if (card.setup.company === 'failed' && card.setup.companyFailure) lines.push(say(note('estimate.card.companyFailed', sentence(card.setup.companyFailure, language))))
  else if (card.setup.company === 'notSet') lines.push(say(note('estimate.card.companyNotSet')))
  if (card.setup.corpus === 'failed' && card.setup.corpusFailure) lines.push(say(note('estimate.card.corpusFailed', sentence(card.setup.corpusFailure, language))))
  for (const line of card.lines) lines.push('– ' + say(line.label) + (line.amount !== undefined && line.kind !== 'open' ? `: ${euro(line.amount, language)}` : ': ' + (label('estimate.card.open') ?? '')))
  lines.push(label('estimate.card.basis') ?? '')
  for (const entry of card.basis) lines.push(`– ${entry.label ?? label('estimate.cabinetTarget.' + entry.key) ?? entry.key}: ${Math.round(entry.value * 100) / 100} (${label('estimate.source.' + entry.source) ?? entry.source}${entry.detail ? ', ' + entry.detail : ''})`)
  for (const hint of card.hints) lines.push('• ' + say(hint))
  return lines
}

const estimate: Tool = {
  name: 'estimate_project', kind: 'make', subject: (input) => input.description ?? '',
  description: 'Estimate the price of a kitchen or a part of one (net, in euros) from a description, with the estimator of the app: the kitchen model with its company values, or price evidence from offers. Gives a range, a middle, the confidence and, for each base value, where it came from (pack, company table, a promoted correction, or the user\'s input). Give what the user said or what is known: length in running metres, count of cabinets, front finish, drawers, workshop, distance. What is not given is assumed and the answer says so; ask the user for it when it matters.',
  schema: object({
    description: text('The request in the user\'s words: size, materials, drawers, scope (with or without delivery, installation, appliances, worktop)'),
    cabinet_count: { type: 'integer', description: 'Number of cabinets (carcasses) when known', minimum: 1 },
    front_finish: text('Front execution: e.g. linoleum, furnier, lack, edelstahl, massivholz, glas, melamin'),
    legrabox_drawers: { type: 'integer', description: 'Drawers with metal sides', minimum: 0 },
    wood_drawers: { type: 'integer', description: 'Solid wood drawers', minimum: 0 },
    workshop: text('The workshop that builds it, when known'),
    distance_km: number('Distance to the site in kilometres'),
    project: text('Project id to keep the estimate under; the project open in the app when left out'),
    keep: { type: 'boolean', description: 'Keep the estimate in the ledger under the project. Only when the user asked to keep it; an exploratory estimate is not kept' },
  }, ['description']),
  async run(input, context: Context): Promise<Outcome> {
    const language = context.grounding.language
    const selected = context.grounding.selection?.kind === 'project' ? context.grounding.selection.key : undefined
    try {
      const card = await estimator.estimate({
        text: input.description, projectID: input.project ?? selected, origin: 'assistant', keep: input.keep === true,
        override: { cabinetCount: input.cabinet_count, frontExecution: input.front_finish, drawersLegrabox: input.legrabox_drawers, drawersSolid: input.wood_drawers, workshop: input.workshop, distanceKm: input.distance_km },
      })
      const lines = summary(card, language)
      const rows = [
        { label: `raw:${lookupIn(language)('estimate.card.range') ?? ''}`, value: `${euro(card.minNet, language)} – ${euro(card.maxNet, language)}` },
        { label: `raw:${lookupIn(language)('estimate.card.mid') ?? ''}`, value: euro(card.midNet, language) },
        { label: `raw:${lookupIn(language)('estimate.card.confidence') ?? ''}`, value: `${Math.round(card.confidence * 100)} %` },
        ...(card.setup.company === 'failed' && card.setup.companyFailure ? [{ label: `raw:${lookupIn(language)('estimate.card.companyLabel') ?? ''}`, value: sentence(card.setup.companyFailure, language) }] : []),
        ...card.basis.slice(0, 6).map((entry) => ({ label: `raw:${entry.label ?? lookupIn(language)('estimate.cabinetTarget.' + entry.key) ?? entry.key}`, value: `${Math.round(entry.value * 100) / 100} · ${lookupIn(language)('estimate.source.' + entry.source) ?? entry.source}` })),
        ...card.hints.slice(0, 3).map((hint) => ({ label: `raw:${lookupIn(language)('estimate.card.hint') ?? ''}`, value: sentence(hint, language) })),
      ]
      context.emit({ type: 'card', id: context.id(), tool: 'estimate_project', title: input.description, rows, state: 'confirmed', result: { key: 'estimate.card.done', args: [euro(card.midNet, language)] } })
      return { text: foreign('estimate', lines.join('\n')), sources: card.projectID ? [{ kind: 'projects', label: card.projectID, key: card.projectID }] : [] }
    } catch (error) {
      if (error instanceof SaidError) throw error
      return { text: String((error as Error).message ?? error), error: true, said: { key: 'assistant.estimate.failed', args: [String((error as Error).message ?? error)] } }
    }
  },
}

const importPositions: Tool = {
  name: 'import_offer_positions', kind: 'make', subject: (input) => input.file ?? '',
  description: 'Hand the estimator the price positions you read in an incoming offer (a joiner\'s, a stonemason\'s). Give each position as the document states it: title, net price per unit as printed, unit, quantity, page. Nothing is derived. The positions are only kept as pending: they become price anchors of the estimator when the user confirms them in the estimate card of a project.',
  schema: object({
    file: text('The offer file the positions come from'),
    positions: { type: 'array', items: object({ title: text('The position as printed'), page: { type: 'integer', minimum: 1 }, type: { type: 'string', enum: COMPONENT_TYPES }, net_price: number('Net price per unit as printed'), unit: text('Unit as printed (Stk, lfm, m2, psch ...)'), quantity: number('Quantity as printed'), confidence: number('0 to 1: how sure you are that you read it right') }, ['title', 'net_price']) },
  }, ['file', 'positions']),
  async run(input, context): Promise<Outcome> {
    const stamp = new Date().toISOString().replace(/\.\d+Z$/, 'Z')
    const positions: Position[] = (input.positions as any[]).map((entry) => ({
      id: 'POS-' + createHash('sha1').update(`${input.file}|${entry.page ?? 0}|${entry.title}|${entry.net_price}|${entry.quantity ?? 1}`).digest('hex').slice(0, 12), sourceFile: input.file, pageNumber: entry.page ?? 0, title: entry.title,
      componentType: COMPONENT_TYPES.includes(entry.type) ? entry.type : 'other', netPrice: entry.net_price, unit: entry.unit ?? '', quantity: entry.quantity ?? 1, confidence: Math.min(1, Math.max(0, entry.confidence ?? 0.5)), extractedAt: stamp,
    }))
    const report = theLedger.importPositions(positions)
    const language = context.grounding.language
    const done = sentence(note('estimate.positions.imported', String(report.imported), String(report.skippedDuplicate)), language)
    context.emit({ type: 'card', id: context.id(), tool: 'import_offer_positions', title: input.file, rows: positions.slice(0, 8).map((p) => ({ label: `raw:${p.title}`, value: euro(p.netPrice, language) })), state: 'confirmed', result: { key: 'estimate.positions.cardDone', args: [String(report.imported)] } })
    return { text: foreign('estimate', done) }
  },
}

export const estimateTools: Tool[] = [estimate, importPositions]
