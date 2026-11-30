// The keys the Swift app keeps in the Mac's Keychain, read with the `security` tool: KeychainStore.keychainService is
// `<bundle id>.hub.<connector>` with the field name as account. Only the Mac has them; elsewhere nothing is offered.
import { execFile } from 'node:child_process'

const prefix = 'com.johannesleoberger.alfaos.hub.'

function find(connector: string, name: string): Promise<string | undefined> {
  return new Promise((resolve) => {
    if (process.platform !== 'darwin' && !process.env.ALFA_SECURITY) return resolve(undefined)
    execFile(process.env.ALFA_SECURITY ?? 'security', ['find-generic-password', '-s', prefix + connector, '-a', name, '-w'], (error, stdout) => {
      const value = stdout.replace(/\n$/, '')
      resolve(error || !value ? undefined : value)
    })
  })
}

/** The values the Keychain holds for the named fields of a connection; a field it does not hold is left out. */
export async function held(connector: string, names: string[]): Promise<Record<string, string>> {
  const found = await Promise.all(names.map(async (name) => [name, await find(connector, name)] as const))
  return Object.fromEntries(found.filter((entry): entry is [string, string] => entry[1] !== undefined))
}
