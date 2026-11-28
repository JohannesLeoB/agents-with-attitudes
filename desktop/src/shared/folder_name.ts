// Project folder names, the way the Swift app reads and makes them: RootNameParser (Sources/Project/Logic) and FolderSchemeEngine.safeName.
// Pure functions, no file access: the main process and the browser's sample adapter both use them, so there is one implementation.

export type RootNamePart = 'STR-Nr' | 'Kunde' | 'JJJJ' | 'NNN'
export type RootName = { year?: number; serial?: number; customer: string; code: string }
type Piece = { literal: string } | { part: RootNamePart; width: number }

const parts: RootNamePart[] = ['STR-Nr', 'Kunde', 'JJJJ', 'NNN']
const serialWidth = 3
/** The scheme's name pattern may be fenced in angle brackets and spaces. */
const fence = /^[<>\s]+|[<>\s]+$/g

function pieces(pattern: string): Piece[] {
  let rest = pattern.replace(fence, '')
  const found: Piece[] = []
  let literal = ''
  while (rest) {
    const part = parts.find((candidate) => rest.startsWith(candidate))
    if (part) {
      if (literal) found.push({ literal })
      literal = ''
      const width = part === 'NNN' ? rest.length - rest.replace(/^N+/, '').length : part.length
      found.push({ part, width })
      rest = rest.slice(width)
    } else {
      literal += rest[0]
      rest = rest.slice(1)
    }
  }
  if (literal) found.push({ literal })
  return found
}

/** A pattern with a year and a serial can number projects. */
export const numbered = (pattern: string) => {
  const found = pieces(pattern).flatMap((piece) => ('part' in piece ? [piece.part] : []))
  return found.includes('JJJJ') && found.includes('NNN')
}

const escape = (text: string) => text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')
const padded = (serial: number, width: number) => String(serial).padStart(width, '0')

export function parse(name: string, pattern: string): RootName | undefined {
  const list = pieces(pattern)
  if (!list.some((piece) => 'part' in piece)) return undefined
  const order: RootNamePart[] = []
  let expression = '^'
  for (const piece of list) {
    if ('literal' in piece) expression += escape(piece.literal)
    else {
      order.push(piece.part)
      expression += piece.part === 'JJJJ' ? '(\\d{4})' : piece.part === 'NNN' ? '(\\d+)' : '(.*?)'
    }
  }
  const match = new RegExp(expression + '$').exec(name)
  if (!match) return undefined
  const values: Partial<Record<RootNamePart, string>> = {}
  order.forEach((part, index) => { if (match[index + 1] !== undefined) values[part] = match[index + 1] })
  const integer = (value?: string) => (value === undefined ? undefined : Number.parseInt(value, 10))
  return { year: integer(values.JJJJ), serial: integer(values.NNN), customer: values.Kunde ?? '', code: values['STR-Nr'] ?? '' }
}

/** Like parse, but a folder that does not follow the pattern still gives its year and serial when it starts with them (2024_007 …). */
export function read(name: string, pattern: string): RootName | undefined {
  const parsed = parse(name, pattern)
  if (parsed?.year !== undefined && parsed.serial !== undefined) return parsed
  const lead = /^(\d{4})[\s_.-]+(\d+)/.exec(name)
  if (!lead) return parsed
  return { year: Number(lead[1]), serial: Number(lead[2]), customer: parsed?.customer ?? '', code: parsed?.code ?? '' }
}

/** What goes into a folder name: no path separators (FolderSchemeEngine.safeName). */
export const safeName = (value: string) => value.trim().replace(/[/:]/g, '-')

/** RootNameParser.name */
export function name(pattern: string, year: number, serial: number, customer: string, code: string) {
  return pieces(pattern).map((piece) => {
    if ('literal' in piece) return piece.literal
    switch (piece.part) {
      case 'JJJJ': return String(year)
      case 'NNN': return padded(serial, piece.width)
      case 'Kunde': return safeName(customer)
      case 'STR-Nr': return safeName(code)
    }
  }).join('')
}

/** The project id: year and serial (RootNameParser.id). */
export const id = (year: number, serial: number) => `${year}-${padded(serial, serialWidth)}`

/** ProjectListEngine.nextSerial */
export const nextSerial = (year: number, among: { year?: number; serial?: number }[]) =>
  Math.max(0, ...among.filter((project) => project.year === year).map((project) => project.serial ?? 0)) + 1
