// Findings for review: order in desktop/ – file names, area folders, text files, tokens, CSS classes and the parts register.
// Prints one line per finding and a count per rule. A report: it exits 0.
import { readFileSync, readdirSync, statSync, existsSync } from 'node:fs'
import { join, relative, basename } from 'node:path'

const desktop = new URL('..', import.meta.url).pathname
const repo = join(desktop, '..')
const src = join(desktop, 'src')
const renderer = join(src, 'renderer')
const chrome = join(renderer, 'chrome')
const areasDir = join(renderer, 'areas')
const resources = join(repo, 'Resources')
// Text prefixes that live in another topic's file: the frame's own words in shell, the start page with the areas, the connection fields with settings, the sign-in offers with the hub.
const placed = { app: 'shell', card: 'shell', chrome: 'shell', common: 'shell', lane: 'shell', menu: 'shell', partsSheet: 'shell', sync: 'shell', today: 'area', field: 'settings', offer: 'hub' }

const read = (file) => readFileSync(file, 'utf8')
const walk = (dir) => readdirSync(dir, { recursive: true }).map((f) => join(dir, f)).filter((f) => statSync(f).isFile())
const code = (file) => /\.(ts|tsx|mjs)$/.test(file)
const findings = new Map()
const report = (rule, line) => findings.set(rule, [...(findings.get(rule) ?? []), line])
const rel = (file) => relative(repo, file)

// 1. File names: one scheme, lower case; words joined by "_".
for (const file of [...walk(src), ...walk(join(desktop, 'tools'))])
  if (!/^[a-z0-9_]+(\.[a-z0-9]+)+$/.test(basename(file))) report('file names', `${rel(file)}: lower case and "_" only`)

// 2. Area folders: every area has pane.tsx and model.ts and no CSS of its own (styles live in chrome/), and its folder is an area in Resources/areas.json.
// The start page (today) is no area of the list: it holds what the areas report and has no model.
const listed = new Set(JSON.parse(read(join(resources, 'areas.json'))).groups.flatMap((g) => g.areas.map((a) => a.id)))
for (const area of readdirSync(areasDir)) {
  const files = new Set(readdirSync(join(areasDir, area)))
  for (const needed of area === 'today' ? ['pane.tsx'] : ['pane.tsx', 'model.ts'])
    if (!files.has(needed)) report('area folders', `desktop/src/renderer/areas/${area}: ${needed} missing`)
  for (const file of files) if (file.endsWith('.css')) report('area folders', `desktop/src/renderer/areas/${area}/${file}: styles belong in chrome/`)
  if (files.has('card.tsx')) report('area folders', `desktop/src/renderer/areas/${area}/card.tsx: the other areas call it cards.tsx`)
  if (area !== 'today' && !listed.has(area)) report('area folders', `desktop/src/renderer/areas/${area}: no area "${area}" in Resources/areas.json`)
}

// 3. Text files: a key starts with its file's name, so every topic has one text file. The exceptions are in `placed`.
for (const file of readdirSync(resources).filter((f) => f.endsWith('.localizable.json'))) {
  const owner = file.replace('.localizable.json', '')
  const foreign = {}
  for (const key of Object.keys(JSON.parse(read(join(resources, file))).keys)) {
    const prefix = key.split('.')[0]
    if ((placed[prefix] ?? prefix) !== owner) foreign[prefix] = (foreign[prefix] ?? 0) + 1
  }
  for (const [prefix, count] of Object.entries(foreign))
    report('text files', `Resources/${file}: ${count} keys "${prefix}.*" belong in ${prefix}.localizable.json`)
}

// 4. Tokens: every token in Resources/tokens.css is used by desktop/ or by Swift.
const tokensCss = read(join(resources, 'tokens.css'))
const tokens = [...new Set([...tokensCss.matchAll(/--([A-Za-z0-9-]+)\s*:/g)].map((m) => m[1]))]
const desktopText = walk(src).map(read).join('\n')
const built = [...desktopText.matchAll(/--([a-zA-Z0-9-]+)\$\{/g)].map((m) => m[1])
const swiftText = ['Sources', 'App']
  .flatMap((dir) => walk(join(repo, dir)))
  .filter((f) => f.endsWith('.swift') && !f.includes('Sources/Design/Model'))
  .map(read).join('\n')
// A text style is one token whole: the design system page shows its members together (tools/design-system/build.mjs), so its members are in use.
const styleUsed = (token) => token.startsWith('typography-textStyle-')
for (const token of tokens) {
  if (desktopText.includes(`--${token}`) || built.some((p) => token.startsWith(p)) || styleUsed(token)) continue
  const leaf = token.split('-').pop()
  if (token.startsWith('glyph-') && new RegExp(`\\b${leaf}\\b`).test(desktopText)) continue // read from tokens.json (orb.tsx)
  if (new RegExp(`\\.${leaf}\\b`).test(swiftText)) continue
  report('tokens', `--${token}: used neither in desktop/ nor in Swift`)
}

// 5. CSS classes: a class is styled in one CSS file.
const owners = new Map()
for (const file of walk(src).filter((f) => f.endsWith('.css')))
  for (const m of read(file).replace(/\/\*[\s\S]*?\*\//g, '').matchAll(/(?:^|[\s,}])\.([a-z][a-z0-9-]*)[^{};]*\{/gm))
    owners.set(m[1], new Set([...(owners.get(m[1]) ?? []), basename(file)]))
for (const [name, files] of owners) if (files.size > 1) report('css classes', `.${name}: styled in ${[...files].join(' and ')}`)

// 6. Parts register: every part in chrome/ is on the design system page and used by an area, the shell or another part.
const parts = walk(chrome).filter(code).flatMap((f) => [...read(f).matchAll(/^export (?:function|const) ([A-Z][A-Za-z0-9]*)/gm)].map((m) => m[1]))
const page = walk(join(desktop, 'tools/design-system')).map(read).join('\n')
const files = walk(renderer).filter(code)
const app = files.filter((f) => !f.startsWith(chrome)).map(read).join('\n')
const mounted = new Set(['MenuHost'])
for (const part of parts) {
  if (!new RegExp(`\\b${part}\\b`).test(page) && !mounted.has(part)) report('parts register', `${part}: not on the design system page`)
  const inParts = files.filter((f) => f.startsWith(chrome)).map(read).join('\n').replace(new RegExp(`^export (?:function|const) ${part}\\b`, 'm'), '')
  if (!new RegExp(`\\b${part}\\b`).test(app + inParts)) report('parts register', `${part}: used by no area or shell`)
}

// 7. Parts in areas: a component in an area does not carry a part's name or a part's kind.
const kinds = /(Row|Button|Menu|Field|Toggle|Chip|Slider|Segmented|Choice|Fold|Hint|Toast|Table|Tiles|Deck|Swatch|Panel|Sheet)$/
for (const file of walk(areasDir).filter(code))
  for (const m of read(file).matchAll(/^(?:export )?(?:function|const) ([A-Z][A-Za-z0-9]*)\b/gm)) {
    if (parts.includes(m[1])) report('parts in areas', `${rel(file)}: ${m[1]} has the name of a chrome part`)
    else if (kinds.test(m[1])) report('parts in areas', `${rel(file)}: ${m[1]} looks like a chrome part; extend chrome/ instead`)
  }

let total = 0
for (const [rule, lines] of findings) {
  console.log(`\n${rule}: ${lines.length}`)
  for (const line of lines) console.log(`  ${line}`)
  total += lines.length
}
console.log(`\norder: ${total} findings`)
if (!existsSync(chrome)) console.log('order: chrome/ missing')
