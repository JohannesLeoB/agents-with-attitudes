// The one reader of the Mac's Keychain, through the `security` tool. Only the Mac has one; elsewhere nothing is found and nothing is written.
// The connections' keys are the Swift app's: KeychainStore.keychainService is `<bundle id>.hub.<connector>` with the field name as account.
import { execFile } from 'node:child_process'

const prefix = 'com.johannesleoberger.alfaos.hub.'

const security = (...args: string[]) =>
  new Promise<string | undefined>((resolve) => {
    if (process.platform !== 'darwin') return resolve(undefined)
    execFile('security', args, (error, stdout) => resolve(error ? undefined : stdout.replace(/\n$/, '')))
  })

/** An item's value, or nothing. */
export async function read(service: string, account: string): Promise<string | undefined> {
  return (await security('find-generic-password', '-s', service, '-a', account, '-w')) || undefined
}

/** Adds or replaces an item; false when the Keychain did not take it. */
export async function write(service: string, account: string, value: string): Promise<boolean> {
  return (await security('add-generic-password', '-U', '-s', service, '-a', account, '-w', value)) !== undefined
}

export async function remove(service: string, account: string) {
  await security('delete-generic-password', '-s', service, '-a', account)
}

/** The values the Keychain holds for the named fields of a connection; a field it does not hold is left out. */
export async function held(connector: string, names: string[]): Promise<Record<string, string>> {
  const found = await Promise.all(names.map(async (name) => [name, await read(prefix + connector, name)] as const))
  return Object.fromEntries(found.filter((entry): entry is [string, string] => entry[1] !== undefined))
}
