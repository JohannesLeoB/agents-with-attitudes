import { readFileSync } from 'node:fs'
import { decodeVariant } from '../src/draws/model'
import { loadPacks } from '../src/draws/setup'
import { kitchenSpec, packLibrary, parseSegments } from '../src/draws/plan'
import { generate } from '../src/draws/kitchen'

const packs = loadPacks()
const library = packLibrary(packs.kitchen)
const raw = JSON.parse(readFileSync(process.argv[2], 'utf8'))
const round = (v: number) => Math.round(v * 1000) / 1000
for (const variant of raw.map(decodeVariant)) {
  variant.zones.forEach((zone, index) => {
    const spec = kitchenSpec(zone, library, packs.kitchen, 'z' + index)
    if (!spec) return
    let parts
    try { parts = generate(spec, packs.kitchen).parts } catch (e) { console.log(variant.letter, 'zone', index, 'error'); return }
    for (const p of parts) {
      console.log([variant.letter, p.id, p.material, p.role, round(p.x), round(p.y), round(p.z), round(p.w), round(p.d), round(p.h)].join(' '))
    }
  })
}

import { drawingScale, extent, frontView, rowSize } from '../src/draws/front'
if (process.argv[3]) {
  const { writeFileSync } = await import('node:fs')
  const lines: string[] = []
  for (const variant of raw.map(decodeVariant)) {
    const zones = variant.zones.map((zone, index) => {
      const spec = kitchenSpec(zone, library, packs.kitchen, 'z' + index)
      try { return spec ? generate(spec, packs.kitchen).parts : undefined } catch { return undefined }
    })
    const drawn = zones.filter((z): z is NonNullable<typeof z> => !!z)
    const size = rowSize(packs, variant.zones.filter((z) => parseSegments(z.segments).length).length)
    const n = drawingScale(drawn.map(extent), packs, size)!
    zones.forEach((parts, index) => {
      if (!parts) return
      for (const item of frontView(parts, packs, { x: 0, y: 0, w: size.width * packs.frontCell.width, h: size.height * packs.frontCell.height }, n)) {
        if (item.t === 'line') lines.push([variant.letter, index, ...[item.x1, item.y1, item.x2, item.y2].map((v) => v.toFixed(2)), item.width].join(' '))
        if (item.t === 'text') lines.push([variant.letter, index, 'T', item.text, item.x.toFixed(2), item.y.toFixed(2)].join(' '))
      }
    })
  }
  writeFileSync(process.argv[3], lines.join('\n') + '\n')
}
