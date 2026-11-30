// A sentence the estimator says, as data: a text key of Resources/estimate.localizable.json and its values. An argument that starts with `estimate.` is itself a key, resolved before it is filled in.
export type Note = { key: string; arguments: string[] }
export const note = (key: string, ...args: string[]): Note => ({ key, arguments: args })
export const sameNote = (a: Note, b: Note) => a.key === b.key && a.arguments.length === b.arguments.length && a.arguments.every((value, index) => value === b.arguments[index])

/** Half-even whole number, as the notices have always shown amounts. */
export function amount(value: number): string {
  const floor = Math.floor(value)
  const rest = value - floor
  const rounded = rest > 0.5 ? floor + 1 : rest < 0.5 ? floor : floor % 2 === 0 ? floor : floor + 1
  return String(rounded === 0 ? 0 : rounded)
}
export const fixed = (value: number, digits: number) => value.toFixed(digits)
export const measure = (value: number) => (value === Math.round(value) ? String(value) : value.toFixed(1))

/** The note as a sentence: `lookup` gives the text of a key (or nothing). */
export function noteText(value: Note, lookup: (key: string) => string | undefined): string {
  const resolve = (arg: string) => (arg.startsWith('estimate.') ? lookup(arg) ?? arg : arg)
  const template = lookup(value.key) ?? value.key
  return value.arguments.map(resolve).reduce((text, arg, index) => text.replaceAll(`{${index + 1}}`, arg), template)
}
