// The company's ids (bases, tables, fields; Resources/company.example.json) live in company.json of the support folder, as CompanyValuesStore reads them.
// Google's client (google-client.json) and Drive's folders (google-drive.json) are the same kind of file.
import fs from 'node:fs'
import path from 'node:path'
import { support } from '../sqlite'

function file<T>(name: string, empty: T): T {
  try { return JSON.parse(fs.readFileSync(path.join(support, name), 'utf8')) } catch { return empty }
}

/** A company value, or '' when it is not set. */
export function value(key: string): string {
  const found = file<Record<string, unknown>>('company.json', {})[key]
  return typeof found === 'string' ? found : ''
}

/** ClientConfigStore.load for google-client.json. */
export function googleClient(): { clientId: string; clientSecret: string } {
  const raw = file<{ clientID?: string; clientSecret?: string }>('google-client.json', {})
  return { clientId: raw.clientID ?? '', clientSecret: raw.clientSecret ?? '' }
}

/** The client of the Microsoft sign-in: microsoft-client.json (OutlookAccess.clientFileName). */
export function microsoftClient(): { clientId: string } {
  return { clientId: file<{ clientID?: string }>('microsoft-client.json', {}).clientID ?? '' }
}

/** DriveConfigStore.load: the Drive folder holding the projects, and the folders nothing may be uploaded into. */
export function driveConfig(): { projectsRoot: string; forbiddenFolderIDs: string[] } {
  const raw = file<{ projectsRoot?: string; forbiddenFolderIDs?: string[] }>('google-drive.json', {})
  return { projectsRoot: raw.projectsRoot ?? '', forbiddenFolderIDs: raw.forbiddenFolderIDs ?? [] }
}
