// Electron cannot resolve a macOS bookmark (NSURL bookmarkData), but the data holds the path: this reads it out, nothing else.
// The format is Apple's undocumented "book" format, as described by the mac_alias project:
//   header:  'book', total size u32, version u32, header size u32 (little endian); every offset below counts from the header's end
//   at the header's end: u32 offset of the first TOC; a TOC is size u32, magic 0xFFFFFFFE, id u32, next TOC u32, count u32, then count x (key u32, value offset u32, u32)
//   an item is length u32, type/subtype u32, then the bytes; strings are UTF-8, an array holds u32 item offsets
//   key 0x1004 is the array of path components below the volume, key 0x2002 the volume's mount path ("/" for the startup volume)
// A blob that does not follow this reads as nothing: the caller (projects.ts root) then uses the folder chosen in the app, kept as a plain path setting.

const keyPath = 0x1004
const keyVolumePath = 0x2002
const typeMask = 0xffffff00
const typeString = 0x0100
const typeArray = 0x0600
const dataVolume = '/System/Volumes/Data'

type Item = string | Item[] | undefined

function item(data: Buffer, base: number, offset: number, depth = 0): Item {
  const at = base + offset
  if (depth > 4 || offset < 0 || at + 8 > data.length) return undefined
  const length = data.readUInt32LE(at)
  const kind = data.readUInt32LE(at + 4) & typeMask
  if (at + 8 + length > data.length) return undefined
  if (kind === typeString) return data.toString('utf8', at + 8, at + 8 + length)
  if (kind === typeArray) {
    const list: Item[] = []
    for (let slot = at + 8; slot + 4 <= at + 8 + length; slot += 4) list.push(item(data, base, data.readUInt32LE(slot), depth + 1))
    return list
  }
  return undefined
}

/** The POSIX path a bookmark points at, or undefined when the data is not a bookmark this reader understands. */
export function bookmarkPath(data: Buffer): string | undefined {
  try {
    if (data.length < 16 || data.toString('latin1', 0, 4) !== 'book') return undefined
    const size = data.readUInt32LE(4)
    const header = data.readUInt32LE(12)
    if (size !== data.length || header < 16 || header + 4 > size) return undefined
    let components: string[] | undefined
    let volume = ''
    for (let toc = data.readUInt32LE(header), seen = 0; toc !== 0 && seen < 8; seen++) {
      const at = header + toc
      if (at + 20 > size || data.readUInt32LE(at + 4) !== 0xfffffffe) break
      const count = data.readUInt32LE(at + 16)
      for (let index = 0; index < count && at + 20 + 12 * (index + 1) <= size; index++) {
        const entry = at + 20 + 12 * index
        const key = data.readUInt32LE(entry)
        const found = item(data, header, data.readUInt32LE(entry + 4))
        if (key === keyPath && Array.isArray(found) && found.every((part) => typeof part === 'string')) components ??= found as string[]
        if (key === keyVolumePath && typeof found === 'string') volume ||= found
      }
      toc = data.readUInt32LE(at + 12)
    }
    if (!components?.length) return undefined
    let path = (volume === '/' ? '' : volume.replace(/\/+$/, '')) + '/' + components.join('/')
    if (path.startsWith(dataVolume + '/')) path = path.slice(dataVolume.length)
    return path
  } catch {
    return undefined
  }
}
