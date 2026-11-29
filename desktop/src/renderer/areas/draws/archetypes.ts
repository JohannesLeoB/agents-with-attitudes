// Zone templates of the pack (Resources/draws_archetypes.json): a zone's worth of cabinets, each a width and the Fächer it holds.
import archetypes from '@resources/draws_archetypes.json'
import type { Compartment, LibraryCabinet } from './model'

interface TemplateCabinet {
  width: number; kind?: string; type?: string; short?: string; height?: number; depth?: number; fits?: Compartment[]
}
interface Archetype { id: string; de: string; en: string; name: { de: string; en: string }; cabinets: TemplateCabinet[] }

export function templates(language: 'de' | 'en') {
  return (archetypes as { archetypes: Archetype[] }).archetypes.map((a) => ({ id: a.id, title: a[language] || a.de, zoneName: a.name[language] || a.name.de, count: a.cabinets.length, cabinets: a.cabinets }))
}
export type Template = ReturnType<typeof templates>[number]

/** The stored zone a template stands for. The shorthand after each width is the code of the cabinet's type in the library; everything else is typed values. */
export function templateZone(template: Template, library: LibraryCabinet[]) {
  const code = (c: TemplateCabinet) =>
    c.short ?? (c.type ? library.find((l) => l.id === 'catalogue/' + c.type)?.code : undefined) ?? (c.kind ? library.find((l) => l.id === 'pack/' + c.kind)?.code : undefined) ?? ''
  return {
    id: crypto.randomUUID().toUpperCase(),
    name: template.zoneName,
    segments: template.cabinets.map((c) => `${c.width}${code(c)}`).join(' '),
    compartments: template.cabinets.map((c) => c.fits ?? []),
    overrides: template.cabinets.map((c) => ({
      ...(c.height ? { height: c.height } : {}), ...(c.depth ? { depth: c.depth } : {}),
      origin: { width: 'typed', ...(c.height ? { height: 'typed' } : {}), ...(c.depth ? { depth: 'typed' } : {}) },
    })),
  }
}
