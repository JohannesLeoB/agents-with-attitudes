// Markdown as the assistant writes it: headings, paragraphs, lists, tables, quotes, code, rules, and bold, italic, code and links inside a line.
// One reader for both sides: the renderer shows the tree as parts, the main process turns it into HTML for a PDF. A half-written text reads as far as it goes.

export type Inline = { t: 'text'; text: string } | { t: 'strong'; children: Inline[] } | { t: 'em'; children: Inline[] } | { t: 'code'; text: string } | { t: 'link'; href: string; children: Inline[] }
export type Md =
  | { t: 'heading'; level: number; inline: Inline[] }
  | { t: 'paragraph'; inline: Inline[] }
  | { t: 'list'; ordered: boolean; items: Inline[][] }
  | { t: 'table'; head: Inline[][]; rows: Inline[][][]; align: ('left' | 'right' | 'center' | '')[] }
  | { t: 'quote'; blocks: Md[] }
  | { t: 'code'; language: string; text: string }
  | { t: 'rule' }

export function parseInline(text: string): Inline[] {
  const out: Inline[] = []
  let rest = text
  const push = (value: string) => value && out.push({ t: 'text', text: value })
  while (rest) {
    const next = /(`[^`]+`|\*\*[^*]+\*\*|__[^_]+__|\*[^*\s][^*]*\*|\[[^\]]+\]\([^)\s]+\))/.exec(rest)
    if (!next) {
      push(rest)
      break
    }
    push(rest.slice(0, next.index))
    const hit = next[0]
    if (hit.startsWith('`')) out.push({ t: 'code', text: hit.slice(1, -1) })
    else if (hit.startsWith('**') || hit.startsWith('__')) out.push({ t: 'strong', children: parseInline(hit.slice(2, -2)) })
    else if (hit.startsWith('*')) out.push({ t: 'em', children: parseInline(hit.slice(1, -1)) })
    else {
      const [, label, href] = /^\[([^\]]+)\]\(([^)\s]+)\)$/.exec(hit)!
      out.push({ t: 'link', href, children: parseInline(label) })
    }
    rest = rest.slice(next.index + hit.length)
  }
  return out
}

const cells = (line: string) => line.trim().replace(/^\|/, '').replace(/\|$/, '').split('|').map((cell) => cell.trim())
const isRule = (line: string) => /^\s*([-*_])(\s*\1){2,}\s*$/.test(line)
const isTableLine = (line: string) => line.includes('|')
const isDivider = (line: string) => /^\s*\|?\s*:?-{2,}:?\s*(\|\s*:?-{2,}:?\s*)*\|?\s*$/.test(line) && line.includes('-')
const bullet = /^\s*([-*+])\s+(.*)$/
const numbered = /^\s*\d+[.)]\s+(.*)$/

export function parseMarkdown(text: string): Md[] {
  const lines = text.replace(/\r\n?/g, '\n').split('\n')
  const out: Md[] = []
  let i = 0
  while (i < lines.length) {
    const line = lines[i]
    if (!line.trim()) { i++; continue }
    const fence = /^\s*(```|~~~)\s*([\w+-]*)/.exec(line)
    if (fence) {
      const body: string[] = []
      i++
      while (i < lines.length && !lines[i].trim().startsWith(fence[1])) body.push(lines[i++])
      i++
      out.push({ t: 'code', language: fence[2], text: body.join('\n') })
      continue
    }
    const heading = /^(#{1,6})\s+(.*)$/.exec(line)
    if (heading) { out.push({ t: 'heading', level: heading[1].length, inline: parseInline(heading[2].trim()) }); i++; continue }
    if (isRule(line)) { out.push({ t: 'rule' }); i++; continue }
    if (line.startsWith('>')) {
      const body: string[] = []
      while (i < lines.length && lines[i].startsWith('>')) body.push(lines[i++].replace(/^>\s?/, ''))
      out.push({ t: 'quote', blocks: parseMarkdown(body.join('\n')) })
      continue
    }
    if (isTableLine(line) && i + 1 < lines.length && isDivider(lines[i + 1])) {
      const head = cells(line).map(parseInline)
      const align = cells(lines[i + 1]).map((cell) => (cell.startsWith(':') && cell.endsWith(':') ? 'center' : cell.endsWith(':') ? 'right' : cell.startsWith(':') ? 'left' : '') as 'left' | 'right' | 'center' | '')
      i += 2
      const rows: Inline[][][] = []
      while (i < lines.length && lines[i].trim() && isTableLine(lines[i])) rows.push(cells(lines[i++]).map(parseInline))
      out.push({ t: 'table', head, rows, align })
      continue
    }
    if (bullet.test(line) || numbered.test(line)) {
      const ordered = numbered.test(line)
      const items: Inline[][] = []
      while (i < lines.length && (ordered ? numbered : bullet).test(lines[i])) {
        const match = (ordered ? numbered : bullet).exec(lines[i])!
        let item = match[ordered ? 1 : 2]
        i++
        // A line that continues the item: indented text.
        while (i < lines.length && /^\s{2,}\S/.test(lines[i]) && !bullet.test(lines[i]) && !numbered.test(lines[i])) item += ' ' + lines[i++].trim()
        items.push(parseInline(item))
      }
      out.push({ t: 'list', ordered, items })
      continue
    }
    const body: string[] = []
    while (i < lines.length && lines[i].trim() && !/^(#{1,6}\s|\s*(```|~~~)|>)/.test(lines[i]) && !bullet.test(lines[i]) && !numbered.test(lines[i]) && !isRule(lines[i])) body.push(lines[i++])
    out.push({ t: 'paragraph', inline: parseInline(body.join(' ')) })
  }
  return out
}

const escape = (text: string) => text.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;')
const safeHref = (href: string) => (/^(https?:|mailto:|#)/i.test(href) ? href : '')

function inlineHtml(list: Inline[]): string {
  return list
    .map((node) => {
      if (node.t === 'text') return escape(node.text)
      if (node.t === 'code') return `<code>${escape(node.text)}</code>`
      if (node.t === 'strong') return `<strong>${inlineHtml(node.children)}</strong>`
      if (node.t === 'em') return `<em>${inlineHtml(node.children)}</em>`
      return `<a href="${escape(safeHref(node.href))}">${inlineHtml(node.children)}</a>`
    })
    .join('')
}

function blocksHtml(blocks: Md[]): string {
  return blocks
    .map((block) => {
      switch (block.t) {
        case 'heading': return `<h${block.level}>${inlineHtml(block.inline)}</h${block.level}>`
        case 'paragraph': return `<p>${inlineHtml(block.inline)}</p>`
        case 'list': return `<${block.ordered ? 'ol' : 'ul'}>${block.items.map((item) => `<li>${inlineHtml(item)}</li>`).join('')}</${block.ordered ? 'ol' : 'ul'}>`
        case 'quote': return `<blockquote>${blocksHtml(block.blocks)}</blockquote>`
        case 'code': return `<pre><code>${escape(block.text)}</code></pre>`
        case 'rule': return '<hr>'
        case 'table': {
          const cell = (tag: string, content: Inline[], at: number) => `<${tag}${block.align[at] ? ` style="text-align:${block.align[at]}"` : ''}>${inlineHtml(content)}</${tag}>`
          return `<table><thead><tr>${block.head.map((content, at) => cell('th', content, at)).join('')}</tr></thead><tbody>${block.rows.map((row) => `<tr>${row.map((content, at) => cell('td', content, at)).join('')}</tr>`).join('')}</tbody></table>`
        }
      }
    })
    .join('\n')
}

export const markdownToHtml = (text: string) => blocksHtml(parseMarkdown(text))
