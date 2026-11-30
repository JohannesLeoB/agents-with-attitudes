// App texts come from Resources/*.localizable.json, the same files the Swift app reads.
import { noteText } from '../../shared/estimate/types'
const files = import.meta.glob('@resources/*.localizable.json', { eager: true, import: 'default' }) as Record<
  string,
  { keys: Record<string, Record<string, Text>> }
>

type Text = string | { one?: string; other: string }

const table: Record<string, Record<string, Text>> = {}
for (const file of Object.values(files)) Object.assign(table, file.keys)

export const language: 'de' | 'en' = navigator.language.slice(0, 2) === 'en' ? 'en' : 'de'
// Hyphenation and the system's spell checking follow the language the texts are in.
document.documentElement.lang = language
export const locale = t('app.locale')
/** An amount in the app's currency (Resources `app.currency`; Swift keeps no currency setting and writes EUR itself). */
export const money = (value: number) => value.toLocaleString(locale, { style: 'currency', currency: t('app.currency') })

function fill(text: string, values: (string | number)[]) {
  values.forEach((value, index) => { text = text.replaceAll(`{${index + 1}}`, String(value)) })
  return text
}

function raw(key: string): Text {
  const entry = table[key]
  return entry?.[language] ?? entry?.de ?? key
}

export function t(key: string, ...values: (string | number)[]): string {
  const text = raw(key)
  return fill(typeof text === 'string' ? text : text.other, values)
}

/** A text with a count: picks the plural form and puts the count where the Swift strings say %lld. */
export function tn(key: string, count: number, ...values: (string | number)[]): string {
  const text = raw(key)
  const form = typeof text === 'string' ? text : count === 1 ? text.one ?? text.other : text.other
  return fill(form.replace('%lld', new Intl.NumberFormat(locale).format(count)), values)
}

/** The text of a key, or `fallback` when no text names it (a value the data has and the texts do not know). */
export function named(key: string, fallback: string) {
  const text = t(key)
  return text === key ? fallback : text
}

/** A refusal or failure kept as data (a key and its values) as a sentence. */
export const said = (failure: { key: string; args: string[] }) => t(failure.key, ...failure.args)

/** A status of a vocabulary kept as data (project tasks, stash items, knowledge atoms) as its label. The texts are `<vocabulary>.status.<status>`; a status the texts do not know shows as it is. */
export const statusLabel = (vocabulary: string, status: string) => named(`${vocabulary}.status.${status}`, status)

/** A sentence kept as data (a key and its values; a value that is itself a key is resolved first), as the estimator and its ledger keep them. */
export const sentence = (note: { key: string; arguments: string[] }) =>
  noteText(note, (key) => {
    const text = t(key)
    return text === key ? undefined : text
  })
