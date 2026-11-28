// Build check: every value in chrome's styles is a token from Resources/tokens.css.
// A variable must be a token, or be defined from tokens in these styles, or be set by the parts themselves (inline style).
// Fails on any other variable and on a literal length, time or colour.
import { readFileSync, readdirSync } from 'node:fs'
import { join } from 'node:path'

const root = new URL('..', import.meta.url).pathname
const dir = join(root, 'src/renderer/chrome')
const read = (name) => readFileSync(join(dir, name), 'utf8')
const files = readdirSync(dir)
const styles = files.filter((file) => file.endsWith('.css'))
const scripts = files.filter((file) => /\.tsx?$/.test(file))

const tokens = new Set([...readFileSync(join(root, '../Resources/tokens.css'), 'utf8').matchAll(/--([A-Za-z0-9-]+):/g)].map((m) => m[1]))
const known = new Set(tokens)
for (const name of styles) for (const [, variable] of read(name).matchAll(/(?:^|[;{\s])--([A-Za-z0-9-]+)\s*:/g)) known.add(variable)
for (const name of scripts) for (const [, variable] of read(name).matchAll(/['"`]--([A-Za-z0-9-]+)['"`]/g)) known.add(variable)

const problems = []
for (const name of styles) {
  const text = read(name).replace(/\/\*[\s\S]*?\*\//g, '')
  for (const [, variable] of text.matchAll(/var\(--([A-Za-z0-9-]+)/g)) if (!known.has(variable)) problems.push(`${name}: --${variable} is not a token`)
  for (const [literal] of text.matchAll(/(?<![-\w(.#])(\d*\.?\d+(?:px|ms|s)\b|#[0-9a-fA-F]{3,8}\b)/g)) problems.push(`${name}: literal ${literal}`)
}
if (problems.length) {
  console.error(problems.join('\n'))
  process.exit(1)
}
console.log(`chrome: ${tokens.size} tokens, no literal values`)
