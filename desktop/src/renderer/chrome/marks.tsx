// Glyphs and the round things that carry them: SymbolButton, Mark, Counter, Initials.
import type { ReactNode } from 'react'
import { icons, type IconName } from './icons'

export type GlyphSize = 'regular' | 'small' | 'tiny'

const glyphSizes: Record<GlyphSize, { size: string; stroke: string }> = {
  regular: { size: 'var(--size-icon)', stroke: 'var(--size-iconStroke)' },
  small: { size: 'var(--size-iconSmall)', stroke: 'var(--size-iconSmallStroke)' },
  tiny: { size: 'var(--size-iconTiny)', stroke: 'var(--size-iconTinyStroke)' },
}

export function Glyph({ name, size = 'regular' }: { name: IconName; size?: GlyphSize }) {
  const look = glyphSizes[size]
  return (
    <svg className="glyph" viewBox="0 0 16 16" style={{ width: look.size, height: look.size }} aria-hidden>
      <path d={icons[name]} style={{ strokeWidth: look.stroke }} />
    </svg>
  )
}

export function SymbolButton({ help, glyph, selected = false, disabled = false, onClick }: {
  help: string; glyph: IconName; selected?: boolean; disabled?: boolean; onClick?: () => void
}) {
  return (
    <button className={'symbol' + (selected ? ' selected' : '')} title={help} aria-label={help} aria-pressed={selected}
      disabled={disabled} onClick={onClick}>
      <Glyph name={glyph} />
    </button>
  )
}

export function Mark({ glyph, letters, inverted = false }: { glyph?: IconName; letters?: string; inverted?: boolean }) {
  return (
    <span className={'mark' + (inverted ? ' inverted' : '')}>
      {glyph ? <Glyph name={glyph} /> : <span className="mark-letters">{letters}</span>}
    </span>
  )
}

export function Counter({ value, tone }: { value: string | number; tone?: 'signal' | 'onInverse' }) {
  return <span className={'counter' + (tone ? ' ' + tone : '')}>{value}</span>
}

export function HeadTools({ children }: { children: ReactNode }) {
  return <div className="head-tools">{children}</div>
}

const particles = new Set(['ii', 'iii', 'iv', 'jr', 'jr.', 'sr', 'sr.', 'de', 'la', 'del', 'y', 'von', 'van', 'der', 'den', 'da', 'di', 'du'])
const titles = new Set(['prof', 'prof.', 'dr', 'dr.', 'dr.-ing.', 'dr.-ing', 'dipl.-ing.', 'dipl.-ing', 'dipl.', 'ing.', 'mag.', 'mag', 'med.',
  'rer.', 'nat.', 'herr', 'frau', 'mr', 'mr.', 'mrs', 'mrs.', 'ms', 'ms.', 'mme', 'mme.'])
const companyForms = new Set(['gmbh', 'mbh', 'ag', 'kg', 'co', 'co.', 'ohg', 'gbr', 'ug', 'e.k.', 'e.v.', 'se', 'ltd', 'ltd.', 'inc', 'inc.',
  'llc', 'plc', 'sa', 's.a.'])

const face = (word: string) => (word.match(/\p{L}/u)?.[0] ?? '').toUpperCase()

/** Port of Initials.from: first and last word's letter, skipping titles, particles, company forms and numbers with units. */
export function initials(name: string): string {
  let text = name.replace(/\([^)]*\)?|\[[^\]]*\]?/g, ' ').replace(/["'“”„«»]/g, '')
  const parts = text.split(/,(.*)/s).filter((part) => part !== undefined).slice(0, 2).map((part) => part.trim())
  if (parts.length === 2 && parts[1] && parts[0].split(' ').length <= 2 && !companyForms.has(parts[1].toLowerCase())) text = parts[1] + ' ' + parts[0]
  text = text.trim().replace(/^An\s+(?=\S+\s+\S)/, '')
  const all = text.split(/\s+/).filter(Boolean)
  const words = all.filter((word, index) => {
    if (/^\d/.test(word)) return false
    if (index > 0 && word.length <= 3 && /^\d/.test(all[index - 1])) return false
    const lower = word.toLowerCase()
    return /\p{L}/u.test(word) && !particles.has(lower) && !titles.has(lower) && !companyForms.has(lower) && !companyForms.has(lower.replace(/^[,.]+|[,.]+$/g, ''))
  })
  if (!words.length) return ''
  const lead = face(words[0])
  if (words.length === 1 || lead.toLowerCase() === lead.toUpperCase()) return lead
  return lead + face(words[words.length - 1])
}

export const avatar = (code: string, name: string) => (code.trim() ? code.trim().slice(0, 3) : initials(name))
