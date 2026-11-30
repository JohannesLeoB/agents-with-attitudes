// The lines that differ between two texts: what a card of a code change shows and what a pull request counts. Common head and tail are cut off first, the
// rest is compared by longest common subsequence; a middle too large for that is shown as removed and added whole.

export type DiffLine = { op: ' ' | '+' | '-'; text: string }

const lines = (text: string) => (text === '' ? [] : text.replace(/\r\n?/g, '\n').split('\n'))

export function lineDiff(before: string, after: string): DiffLine[] {
  const a = lines(before)
  const b = lines(after)
  let head = 0
  while (head < a.length && head < b.length && a[head] === b[head]) head++
  let tail = 0
  while (tail < a.length - head && tail < b.length - head && a[a.length - 1 - tail] === b[b.length - 1 - tail]) tail++
  const left = a.slice(head, a.length - tail)
  const right = b.slice(head, b.length - tail)
  const out: DiffLine[] = a.slice(0, head).map((text) => ({ op: ' ', text }))
  if (left.length * right.length > 4_000_000) {
    out.push(...left.map((text) => ({ op: '-' as const, text })), ...right.map((text) => ({ op: '+' as const, text })))
  } else {
    // table[i][j]: the longest common run of left[i..] and right[j..]
    const table = Array.from({ length: left.length + 1 }, () => new Uint32Array(right.length + 1))
    for (let i = left.length - 1; i >= 0; i--)
      for (let j = right.length - 1; j >= 0; j--) table[i][j] = left[i] === right[j] ? table[i + 1][j + 1] + 1 : Math.max(table[i + 1][j], table[i][j + 1])
    let i = 0
    let j = 0
    while (i < left.length && j < right.length) {
      if (left[i] === right[j]) { out.push({ op: ' ', text: left[i] }); i++; j++ }
      else if (table[i + 1][j] >= table[i][j + 1]) out.push({ op: '-', text: left[i++] })
      else out.push({ op: '+', text: right[j++] })
    }
    while (i < left.length) out.push({ op: '-', text: left[i++] })
    while (j < right.length) out.push({ op: '+', text: right[j++] })
  }
  out.push(...a.slice(a.length - tail).map((text) => ({ op: ' ' as const, text })))
  return out
}

/** The lines of a diff worth showing: the changed ones with `context` lines around them, the rest folded into a gap marker (`op` ' ' with `skipped` set). */
export type Hunk = DiffLine & { skipped?: number }
export function hunks(diff: DiffLine[], context = 3): Hunk[] {
  const near = diff.map(() => false)
  diff.forEach((line, index) => {
    if (line.op === ' ') return
    for (let k = Math.max(0, index - context); k <= Math.min(diff.length - 1, index + context); k++) near[k] = true
  })
  const out: Hunk[] = []
  let skipped = 0
  diff.forEach((line, index) => {
    if (near[index]) {
      if (skipped) out.push({ op: ' ', text: '', skipped })
      skipped = 0
      out.push(line)
    } else skipped++
  })
  if (skipped && out.length) out.push({ op: ' ', text: '', skipped })
  return out
}

export const counts = (diff: DiffLine[]) => ({ additions: diff.filter((line) => line.op === '+').length, deletions: diff.filter((line) => line.op === '-').length })
