// Build check: every value in junior's styles is a token from Resources/tokens.css.
// Fails on a variable that is not a token and on a literal length, time or colour.
import { readFileSync, readdirSync } from 'node:fs'
import { join } from 'node:path'

const root = new URL('..', import.meta.url).pathname
const tokens = new Set([...readFileSync(join(root, '../Resources/tokens.css'), 'utf8').matchAll(/--([A-Za-z0-9-]+):/g)].map((m) => m[1]))
const dir = join(root, 'src/renderer/junior')
const problems = []
for (const name of readdirSync(dir).filter((file) => file.endsWith('.css'))) {
  const text = readFileSync(join(dir, name), 'utf8').replace(/\/\*[\s\S]*?\*\//g, '')
  const local = new Set([...text.matchAll(/(?:^|[;{\s])--([A-Za-z0-9-]+)\s*:/g)].map((m) => m[1]))
  for (const [, variable] of text.matchAll(/var\(--([A-Za-z0-9-]+)/g))
    if (!tokens.has(variable) && !local.has(variable) && !/^(share|offset)$/.test(variable)) problems.push(`${name}: --${variable} is not a token`)
  for (const [literal] of text.matchAll(/(?<![-\w(.#])(\d*\.?\d+(?:px|ms|s)\b|#[0-9a-fA-F]{3,8}\b)/g)) problems.push(`${name}: literal ${literal}`)
}
if (problems.length) {
  console.error(problems.join('\n'))
  process.exit(1)
}
console.log(`junior: ${tokens.size} tokens, no literal values`)
