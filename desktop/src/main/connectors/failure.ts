// The one shape of a refusal inside the connectors: a text key with values, thrown and caught as Refused, handed to the renderer as a Failure.
import type { Failure } from '../../shared/basics'

export class Refused extends Error {
  constructor(readonly failure: Failure['error']) {
    super(failure.key + ' ' + failure.args.join(' '))
  }
}

export const refuse = (key: string, ...args: (string | number)[]): never => {
  throw new Refused({ key, args: args.map(String) })
}

/** What any error becomes for the renderer. */
export function failureOf(error: unknown): Failure['error'] {
  if (error instanceof Refused) return error.failure
  return { key: 'connector.fail.other', args: [String((error as Error)?.message ?? error)] }
}
