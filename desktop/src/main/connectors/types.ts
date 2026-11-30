import type { ConnectorField } from '../../shared/connector_record'
import type { Values } from './store'

/** What a service connection is: the fields the user enters, how it is checked (the account it answers with, when it names one) and what it can do. */
export type Definition = {
  id: string
  fields: ConnectorField[]
  /** The field names the Swift app keeps in the Keychain under this connection; they can be taken over. */
  keychain?: string[]
  /** Signs in in the browser (OAuth). */
  browser?: boolean
  /** Whether the values suffice for a check; a connection that waits for its sign-in is not set up yet. */
  ready?: (values: Values) => boolean
  /** `keep` stores a grant the check renewed. */
  check: (values: Values, keep: (next: Values) => void) => Promise<string | undefined>
  /** The calls the app makes. `values` is what the connection holds; an operation may return a changed copy to keep (a renewed token). */
  ops: Record<string, (values: Values, args: any, keep: (next: Values) => void) => Promise<unknown>>
}
