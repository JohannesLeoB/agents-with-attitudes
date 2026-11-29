// The few texts the main process shows (the native context menu), from the same Resources files as the app.
import { app } from 'electron'
import shell from '../../../Resources/shell.localizable.json'

const keys = shell.keys as unknown as Record<string, { de: string; en: string }>

export function text(key: string): string {
  const language = app.getLocale().slice(0, 2) === 'en' ? 'en' : 'de'
  return keys[key]?.[language] ?? key
}
