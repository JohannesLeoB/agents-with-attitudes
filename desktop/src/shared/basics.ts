// What every process shares: the shape of a refusal, number reading and rounding, the day. Topic records (stash, mail, project, knowledge) have their own files.

/** The one shape of a refusal the person reads: a key of Resources/*.localizable.json and its values, shown with t(). */
export type Failure = { error: { key: string; args: string[] } }
export type Result = { error?: Failure['error'] }

/** A sum or difference without the noise of binary fractions: 2.5 - 0.1 is 2.4. */
export const tidy = (value: number) => Number(value.toPrecision(15))

/** Whether two values hold the same JSON. */
export const sameJson = (left: unknown, right: unknown) => JSON.stringify(left) === JSON.stringify(right)

/** A moment as ISO 8601 to the second, the way Swift stores a date. */
export const isoSeconds = (date = new Date()) => date.toISOString().replace(/\.\d+Z$/, 'Z')

/** Today as yyyy-mm-dd. */
export const today = () => new Date().toISOString().slice(0, 10)

/**
 * How a text is read as a number. Strictness and notation are the caller's:
 * - `guess`: German or English notation ("1.234,50 €", "1,234.50", "2,5"); only a currency sign may stand around it.
 * - `locale`: the given group and decimal characters, as the language writes them ("720,5" and "1.200" in German).
 * - `comma`: a comma counts as the decimal point. `strict` allows nothing but digits and one separator; otherwise whatever Number reads.
 * - `whole`: an integer, optionally signed.
 */
type NumberRule =
  | { kind: 'guess' }
  | { kind: 'locale'; group: string; decimal: string }
  | { kind: 'comma'; strict?: boolean }
  | { kind: 'whole' }

/** The number a text stands for, or undefined when it is none (or empty). */
export function readNumber(text: string, rule: NumberRule): number | undefined {
  let clean: string
  switch (rule.kind) {
    case 'whole': {
      const value = text.trim()
      return /^[+-]?\d+$/.test(value) ? Number(value) : undefined
    }
    case 'locale': {
      clean = text.replace(/\s/g, '').split(rule.group).join('').split(rule.decimal).join('.')
      if (!/^-?\d*\.?\d+$/.test(clean)) return undefined
      break
    }
    case 'comma': {
      const value = text.trim()
      if (rule.strict && !/^[-+]?(\d+([.,]\d*)?|[.,]\d+)$/.test(value)) return undefined
      if (value === '') return undefined
      clean = value.replace(',', '.')
      break
    }
    case 'guess': {
      const value = text.trim().replace(/^(€|\$|£|EUR)\s*/, '').replace(/\s*(€|\$|£|EUR)$/, '')
      if (/^[+-]?\d+$/.test(value)) clean = value
      else if (/^[+-]?\d*,\d+$/.test(value)) clean = value.replace(',', '.')
      else if (/^[+-]?\d{1,3}(\.\d{3})+$/.test(value)) clean = value.replace(/\./g, '')
      else if (/^[+-]?\d*\.\d+$/.test(value)) clean = value
      else if (/^[+-]?\d{1,3}(\.\d{3})+,\d+$/.test(value)) clean = value.replace(/\./g, '').replace(',', '.')
      else if (/^[+-]?\d{1,3}(,\d{3})+\.\d+$/.test(value)) clean = value.replace(/,/g, '')
      else return undefined
      break
    }
  }
  const number = Number(clean)
  return Number.isFinite(number) ? number : undefined
}

/** The seconds an undo-send setting stands for ("seconds10" is 10); "off" and anything unknown is none. */
export const undoSeconds = (value: string) => Number(value.replace('seconds', '')) || 0
