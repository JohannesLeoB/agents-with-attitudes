// DHL shipment tracking, as Sources/Connectors/Shipping has it: api-eu.dhl.com/track/shipments with the key in the DHL-API-Key header, language de.
import { refuse } from './failure'
import { endpoint, list, object, send, str, url } from './http'
import type { Definition } from './types'
import type { Values } from './store'

const base = () => endpoint('dhl', 'https://api-eu.dhl.com/track/shipments')
/** ShippingCheck.probeNumber: a number that does not exist; a 404 for it means the key is accepted. */
const probeNumber = '00000000000000000000'

/** CarrierEngine.detect: DHL numbers start with JJD, GM or LX, or are 12 to 22 digits. Hermes (H and digits) is recognised but not tracked. */
export function carrier(raw: string): 'dhl' | 'hermes' | 'unknown' {
  const number = raw.replace(/\s/g, '').toUpperCase()
  if (!number) return 'unknown'
  if (/^(JJD|GM|LX)/.test(number)) return 'dhl'
  if (/^H\d+$/.test(number) && number.length >= 8) return 'hermes'
  if (/^\d{12,22}$/.test(number)) return 'dhl'
  return 'unknown'
}

/** StatusEngine.status: a text that says delivery is under way wins, else the status code. */
export function statusOf(code: string, text?: string): string {
  const lowered = text?.toLowerCase() ?? ''
  if (lowered.includes('zustellung') || lowered.includes('out for delivery') || lowered.includes('in delivery')) return 'outForDelivery'
  switch (code.toLowerCase()) {
    case 'pre-transit': return 'registered'
    case 'transit': return 'inTransit'
    case 'delivered': return 'delivered'
    case 'failure': return 'exception'
    default: return 'unknown'
  }
}

async function track(values: Values, number: string, accept: number[] = []) {
  if (!values.key) return refuse('connector.fail.notSet')
  return send(url(base(), '', { trackingNumber: number, language: 'de' }), { headers: { 'DHL-API-Key': values.key }, accept })
}

export const dhl: Definition = {
  id: 'dhl',
  fields: [{ id: 'key', secret: true }],
  keychain: ['key'],
  /** ShippingCheck: tracking the probe number answers 404 (key accepted) or something that cannot be read as a shipment (also fine); other statuses are failures. */
  async check(values) {
    await track(values, probeNumber, [404])
    return undefined
  },
  ops: {
    /** ShipmentClient.track: the status as `shipping.status.<status>` and the text (the estimated delivery, else the status text). */
    async track(values, [raw]: [string]) {
      const number = raw.replace(/\s/g, '').toUpperCase()
      if (carrier(number) !== 'dhl') return refuse('connector.fail.unknown', raw)
      const root = object((await track(values, number)).json())
      const first = list(root.shipments)[0]
      if (first === undefined) return refuse('connector.fail.shape')
      const entry = object(first)
      const status = entry.status && typeof entry.status === 'object' ? (entry.status as Record<string, unknown>) : {}
      const text = str(status.status)
      const state = statusOf(str(status.statusCode) ?? 'unknown', text)
      return { number, carrier: 'dhl', status: state, statusKey: `shipping.status.${state}`, detail: str(entry.estimatedTimeOfDelivery) ?? text }
    },
  },
}
