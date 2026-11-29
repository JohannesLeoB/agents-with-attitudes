// The one shape of a refusal the person reads: a key of Resources/*.localizable.json and its values, shown with t().
export type Failure = { error: { key: string; args: string[] } }
export type Result = { error?: Failure['error'] }
