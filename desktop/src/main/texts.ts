// The few texts the main process shows (the native context menu, the names of fields it makes), from the same Resources files as the app.
import { app } from 'electron'
import shell from '../../../Resources/shell.localizable.json'
import stash from '../../../Resources/stash.localizable.json'

type Entry = { de: string; en: string }
const keys = { ...(shell.keys as unknown as Record<string, Entry>), ...(stash.keys as unknown as Record<string, Entry>) }

/** A text of the app's language; {1}, {2} are filled from the values. */
export function text(key: string, ...values: string[]): string {
  const language = app.getLocale().slice(0, 2) === 'en' ? 'en' : 'de'
  const found = keys[key]?.[language] ?? key
  return values.reduce((made, value, index) => made.replaceAll(`{${index + 1}}`, value), found)
}
