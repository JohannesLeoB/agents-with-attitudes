// ProjectFacts, the small JSON file (default projekt.json) the Swift app keeps in each project folder: every key optional, decoding tolerant.
// `mergeFacts` is FolderProjectAdapter.store: only what changed between `old` and `next` is laid over what is stored, so keys nobody here knows survive.
// Pure functions: the main process lays them over the file, the browser's sample adapter over its kept copy.

export type Facts = {
  title: string; customer: string; code: string; phase: string; kind: string
  favorite: boolean; lead: boolean; archived: boolean; supplementTo: string
  fields: Record<string, string>; note: string
  cart: unknown[]; links: unknown[]
}

export const emptyFacts = (): Facts => ({
  title: '', customer: '', code: '', phase: '', kind: '', favorite: false, lead: false, archived: false, supplementTo: '',
  fields: {}, note: '', cart: [], links: [],
})

const isObject = (value: unknown): value is Record<string, unknown> => !!value && typeof value === 'object' && !Array.isArray(value)

/** ProjectFacts.init(from:): a key that is missing or holds something else reads as its empty value; fields keep only their string values. */
export function readFacts(raw: unknown): Facts {
  const facts = emptyFacts()
  if (!isObject(raw)) return facts
  for (const key of ['title', 'customer', 'code', 'phase', 'kind', 'supplementTo', 'note'] as const) {
    if (typeof raw[key] === 'string') facts[key] = raw[key]
  }
  for (const key of ['favorite', 'lead', 'archived'] as const) {
    if (typeof raw[key] === 'boolean') facts[key] = raw[key]
  }
  if (isObject(raw.fields)) {
    for (const [name, value] of Object.entries(raw.fields)) if (typeof value === 'string') facts.fields[name] = value
  }
  if (Array.isArray(raw.cart)) facts.cart = raw.cart.filter(isObject)
  if (Array.isArray(raw.links)) facts.links = raw.links.filter(isObject)
  return facts
}

const same = (left: unknown, right: unknown) => JSON.stringify(left) === JSON.stringify(right)

/** Lays the difference between `old` and `next` over `stored` (the parsed file, or {} when there is none). */
export function mergeFacts(stored: Record<string, unknown>, old: Facts, next: Facts): { merged: Record<string, unknown>; changed: boolean } {
  const merged: Record<string, unknown> = { ...stored }
  const before = old as unknown as Record<string, unknown>
  let changed = false
  for (const [key, value] of Object.entries(next)) {
    const past = before[key]
    if (isObject(value) && isObject(past)) {
      if (same(past, value)) continue
      const kept: Record<string, unknown> = isObject(merged[key]) ? { ...merged[key] } : {}
      for (const [name, entry] of Object.entries(value)) if (!same(past[name], entry)) kept[name] = entry
      for (const name of Object.keys(past)) if (value[name] === undefined) delete kept[name]
      merged[key] = kept
      changed = true
    } else if (!same(past, value)) {
      merged[key] = value
      changed = true
    }
  }
  return { merged, changed }
}

/** Foundation's pretty printing with sorted keys, as the Swift app writes the file: two spaces, " : " after a key, "/" escaped. */
export function appleJSON(value: unknown, indent = ''): string {
  if (Array.isArray(value)) {
    if (!value.length) return '[]'
    const inner = indent + '  '
    return '[\n' + value.map((entry) => inner + appleJSON(entry, inner)).join(',\n') + '\n' + indent + ']'
  }
  if (isObject(value)) {
    const keys = Object.keys(value).sort()
    if (!keys.length) return '{}'
    const inner = indent + '  '
    return '{\n' + keys.map((key) => `${inner}${appleJSON(key)} : ${appleJSON(value[key], inner)}`).join(',\n') + '\n' + indent + '}'
  }
  return JSON.stringify(value).replaceAll('/', '\\/')
}
