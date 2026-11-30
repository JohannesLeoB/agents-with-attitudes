// Builds the junior design system page from the repo: tokens from Resources/tokens.json, the bundle from src/renderer/chrome,
// one preview per part from previews.tsx, each part's guide from its doc comment. Nothing is copied by hand.
// Usage: node tools/design-system/build.mjs <out dir>   — writes <out>/project/…, ready to publish to the design system page.
import { build } from 'esbuild'
import { copyFileSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import ts from 'typescript'

const here = dirname(new URL(import.meta.url).pathname)
const desktop = join(here, '../..')
const resources = join(desktop, '../Resources')
const chrome = join(desktop, 'src/renderer/chrome')
const out = join(process.argv[2] ?? join(desktop, 'out/design-system'), 'project')
const usage = JSON.parse(readFileSync(join(here, 'usage.json'), 'utf8'))
const source = JSON.parse(readFileSync(join(resources, 'tokens.json'), 'utf8'))
const write = (path, text) => {
  mkdirSync(dirname(join(out, path)), { recursive: true })
  writeFileSync(join(out, path), text)
}

// Tokens: the page reads lists, so every family becomes {tokens: [{name, value, usage}]}; names are the CSS variable names.
const hex = (v) => (v.hex && (v.alpha ?? 1) === 1 ? v.hex : `rgba(${v.components.map((c) => Math.round(c * 255)).join(', ')}, ${v.alpha})`)
const dim = (v) => (typeof v === 'object' && v && 'unit' in v ? `${v.value}${v.unit}` : v)
const ref = (v) => (typeof v === 'string' && v.startsWith('{') ? v.slice(1, -1).split('.').reduce((node, key) => node[key], source).$value : v)
const shadow = (layers, theme) =>
  layers
    .map((s) => {
      const c = typeof s.color === 'string' ? hex(source.color[theme][s.color.slice(1, -1).split('.').pop()].$value) : hex(s.color)
      return `${s.inset ? 'inset ' : ''}${['offsetX', 'offsetY', 'blur', 'spread'].map((k) => dim(s[k])).join(' ')} ${c}`
    })
    .join(', ')
const gray = source.color.lightGrayOverrides
const colors = [
  ...Object.keys(source.color.light).map((name) => ({
    name: `color-${name}`,
    value: { light: hex(source.color.light[name].$value), dark: hex((source.color.dark[name] ?? source.color.light[name]).$value), ...(gray[name] && { 'light-gray': hex(gray[name].$value) }) },
    usage: usage.color[name],
  })),
  ...source.stack.light.flatMap((step, i) =>
    ['surface', 'ink'].map((part) => ({
      name: `stack-${i}-${part}`,
      value: { light: hex(step[part].$value), dark: hex(source.stack.dark[i][part].$value) },
      usage: `Stapel-Reiter Tiefe ${i}: ${part === 'surface' ? 'Fläche' : 'Text auf der Fläche'}.`,
    })),
  ),
]
const shadows = [
  ...Object.keys(source.shadow.light).map((name) => ({
    name: `shadow-${name}`,
    value: {
      light: shadow(source.shadow.light[name].$value, 'light'),
      dark: shadow(source.shadow.dark[name].$value, 'dark'),
      ...(source.shadow.lightGrayOverrides[name] && { 'light-gray': shadow(source.shadow.lightGrayOverrides[name].$value, 'light') }),
    },
    usage: usage.shadow[name],
  })),
  {
    name: 'surface-glass-card',
    value: { light: shadow(source.surface.light.glass.card.$value, 'light'), dark: shadow(source.surface.dark.glass.card.$value, 'dark') },
    usage: usage.glass['surface-glass-card'],
  },
]
const family = (group, prefix, notes, format = (v) => String(dim(v))) =>
  Object.entries(notes).map(([key, note]) => ({ name: `${prefix}-${key}`, value: format(source[group][key].$value), usage: note }))
const typography = ['size', 'weight', 'lineHeight', 'tracking'].flatMap((part) =>
  Object.entries(source.typography[part]).map(([key, t]) => ({
    name: `typography-${part}-${key}`,
    value: part === 'tracking' ? `${t.$value}em` : String(dim(t.$value)),
    usage: usage.typography[part].replace('%s', key),
  })),
)
const styles = Object.entries(source.typography.textStyle).map(([name, t]) => {
  const s = t.$value
  const tracking = ref(s.letterSpacing)
  return { name, family: String(s.fontFamily).includes('code') ? 'code' : 'text', fontSize: dim(ref(s.fontSize)), fontWeight: ref(s.fontWeight), lineHeight: dim(ref(s.lineHeight)), letterSpacing: tracking ? `${tracking}em` : '0', usage: usage.textStyle[name] }
})
const tokens = {
  name: 'junior',
  version: 1,
  meta: { source: 'Resources/tokens.json' },
  color: { themes: [{ id: 'light', name: 'Hell' }, { id: 'dark', name: 'Dunkel' }, { id: 'light-gray', name: 'Hellgrau' }], tokens: colors },
  type: {
    fonts: [{ family: 'Geist', file: 'fonts/Geist-VariableFont_wght.ttf', weight: '100 900' }],
    families: { text: 'Geist, "SF Pro Text", system-ui, sans-serif', code: '"SF Mono", ui-monospace, monospace' },
    groups: ['text', 'code'].map((key) => ({ name: key === 'text' ? 'Text' : 'Code', family: key, styles: styles.filter((s) => s.family === key).map(({ family: _, ...s }) => s) })),
  },
  radius: { tokens: family('radius', 'radius', usage.radius) },
  shadow: { tokens: shadows },
  size: { tokens: family('size', 'size', usage.size) },
  typography: { tokens: typography },
  opacity: { tokens: Object.entries(source.opacity).map(([key, t]) => ({ name: `opacity-${key}`, value: String(t.$value), usage: t.$description ?? `Deckkraft „${key}“.` })) },
  scale: { tokens: family('scale', 'scale', usage.scale) },
  duration: { tokens: Object.entries(usage.duration).map(([key, note]) => ({ name: `motion-duration-${key}`, value: dim(source.motion.duration[key].$value), usage: note })) },
  easing: { tokens: Object.entries(usage.easing).map(([key, note]) => ({ name: `motion-easing-${key}`, value: `cubic-bezier(${source.motion.easing[key].$value.join(', ')})`, usage: note })) },
  layer: { tokens: Object.entries(source.layer).filter(([, t]) => '$value' in t).map(([key, t]) => ({ name: `layer-${key}`, value: String(t.$value), usage: `Ebene „${key}“.` })) },
  count: { tokens: family('count', 'count', usage.count) },
}
write('tokens.json', JSON.stringify(tokens, null, 1))
mkdirSync(join(out, 'fonts'), { recursive: true })
copyFileSync(join(resources, 'Fonts/Geist-VariableFont_wght.ttf'), join(out, 'fonts/Geist-VariableFont_wght.ttf'))

// The page needs every CSS variable the parts use; tokens.json above holds the families the page shows, the rest ride along in bundle.css.
const shownNames = new Set(Object.values(tokens).flatMap((f) => (f && f.tokens ? f.tokens.map((t) => t.name) : [])))
const tokenCss = readFileSync(join(resources, 'tokens.css'), 'utf8')
const missing = [...tokenCss.matchAll(/^\s*--([A-Za-z0-9-]+):\s*([^;]+);/gm)].filter(([, name]) => !shownNames.has(name))
const rootBlock = `:root {\n${[...new Map(missing.map(([, name, value]) => [name, value])).entries()].map(([n, v]) => `  --${n}: ${v};`).join('\n')}\n  --typography-family-text: var(--font-text);\n  --typography-family-code: var(--font-code);\n}\n`

// The texts the parts read (chrome.*, assistant.*, the open and preview words), in German, so the bundle needs no Resources at run time.
const texts = {}
for (const file of readdirSync(resources).filter((f) => f.endsWith('.localizable.json')))
  for (const [key, entry] of Object.entries(JSON.parse(readFileSync(join(resources, file), 'utf8')).keys)) if (/^(chrome\.|assistant\.|estimate\.|shell\.action\.|projects\.file\.preview)/.test(key)) texts[key] = entry.de

const plugins = [
  {
    name: 'junior',
    setup(b) {
      // React comes from the page (window.React); the automatic JSX runtime maps onto it.
      b.onResolve({ filter: /^react$/ }, () => ({ path: 'react', namespace: 'global' }))
      b.onLoad({ filter: /^react$/, namespace: 'global' }, () => ({ contents: 'module.exports = window.React', loader: 'js' }))
      b.onResolve({ filter: /^react\/jsx-(dev-)?runtime$/ }, () => ({ path: 'jsx', namespace: 'global' }))
      b.onLoad({ filter: /^jsx$/, namespace: 'global' }, () => ({
        contents: `const R = window.React; const jsx = (type, props, key) => R.createElement(type, key === undefined ? props : { ...props, key });
          module.exports = { jsx, jsxs: jsx, jsxDEV: jsx, Fragment: R.Fragment }`,
        loader: 'js',
      }))
      b.onResolve({ filter: /(core\/|^\.\/)texts$/ }, () => ({ path: 'texts', namespace: 'texts' }))
      b.onLoad({ filter: /.*/, namespace: 'texts' }, () => ({
        contents: `const table = ${JSON.stringify(texts)};
          const fill = (s, v) => v.reduce((x, y, i) => x.replaceAll('{' + (i + 1) + '}', String(y)), s);
          export const locale = 'de-DE';
          export const named = (k, f) => (table[k] === undefined ? f : t(k));
          export const language = 'de';
          export const money = (v) => v.toLocaleString('de-DE', { style: 'currency', currency: 'EUR' });
          export const sentence = (n) => n.arguments.map((a) => (a.startsWith('estimate.') ? table[a] ?? a : a)).reduce((x, a, i) => x.replaceAll('{' + (i + 1) + '}', a), table[n.key] ?? n.key);
          export const statusLabel = (v, s) => named(v + '.status.' + s, s);
          export const t = (k, ...v) => { const s = table[k]; return fill(typeof s === 'string' ? s : s?.other ?? k, v) };
          export const tn = (k, n, ...v) => { const s = table[k]; const f = typeof s === 'string' ? s : n === 1 ? s?.one ?? s?.other : s?.other; return fill((f ?? k).replace('%lld', String(n)), v) };`,
        loader: 'js',
      }))
      b.onResolve({ filter: /^@resources\// }, (args) => ({ path: join(resources, args.path.slice('@resources/'.length)) }))
      // The previews use the parts from the bundle the page already loaded, not a second copy.
      b.onResolve({ filter: /src\/renderer\/chrome$/ }, () => ({ path: 'chrome', namespace: 'parts' }))
      b.onLoad({ filter: /.*/, namespace: 'parts' }, () => ({ contents: 'module.exports = window.Junior', loader: 'js' }))
    },
  },
]
const common = { bundle: true, format: 'iife', target: 'es2020', jsx: 'transform', jsxFactory: 'React.createElement', jsxFragment: 'React.Fragment', plugins, logLevel: 'error', loader: { '.ttf': 'empty' } }
const parts = await build({ ...common, entryPoints: [join(chrome, 'index.ts')], globalName: 'Junior', write: false, outdir: '/', banner: { js: 'var React = window.React;' } })
const previews = await build({ ...common, entryPoints: [join(here, 'previews.tsx')], globalName: 'JuniorPreviews', write: false, outdir: '/', banner: { js: 'var React = window.React;' } })
const pick = (result, ending) => result.outputFiles.find((f) => f.path.endsWith(ending))?.text ?? ''

// Parts and their guides: every exported function component of chrome with a doc comment becomes a card.
const guides = {}
for (const file of readdirSync(chrome).filter((f) => f.endsWith('.tsx'))) {
  const sf = ts.createSourceFile(file, readFileSync(join(chrome, file), 'utf8'), ts.ScriptTarget.Latest, true, ts.ScriptKind.TSX)
  for (const statement of sf.statements) {
    const exported = statement.modifiers?.some((m) => m.kind === ts.SyntaxKind.ExportKeyword)
    const name = ts.isFunctionDeclaration(statement) ? statement.name?.text : ts.isVariableStatement(statement) ? statement.declarationList.declarations[0].name.getText() : undefined
    if (!exported || !name || !/^[A-Z]/.test(name)) continue
    const doc = ts.getJSDocCommentsAndTags(ts.isVariableStatement(statement) ? statement.declarationList.declarations[0] : statement).map((d) => (typeof d.comment === 'string' ? d.comment : '')).join('\n')
    guides[name] = { file, doc: doc || (ts.getLeadingCommentRanges(sf.text, statement.pos) ?? []).map((r) => sf.text.slice(r.pos, r.end)).join('\n').replace(/^\/\/ ?|^\/\*\*?|\*\/$|^\s*\* ?/gm, '').trim() }
  }
}
const scenes = Object.keys(JSON.parse(readFileSync(join(here, 'scenes.json'), 'utf8')))
const sceneInfo = JSON.parse(readFileSync(join(here, 'scenes.json'), 'utf8'))
const names = scenes.filter((name) => guides[name])
write('components/bundle.js', `/* @ds-bundle: ${JSON.stringify({ format: 4, namespace: 'Junior', components: names.map((name) => ({ name })) })} */\n` + pick(parts, '.js').replace('var Junior =', 'window.Junior ='))
write('components/bundle.css', rootBlock + pick(parts, '.css').replace(/@font-face\s*\{[^}]*\}/g, ''))
write('components/previews.js', pick(previews, '.js').replace('var JuniorPreviews =', 'window.JuniorPreviews ='))
for (const name of names) {
  const { group, height } = sceneInfo[name]
  write(`components/${name}/preview.html`, `<!-- @dsCard group="${group}" height=${height} -->
<!doctype html>
<html>
<head><meta charset="utf-8"><title>${name}</title></head>
<body>
<div id="root"></div>
<script src="../previews.js"></script>
<script>window.JuniorPreviews.mount(${JSON.stringify(name)}, document.getElementById("root"));</script>
</body>
</html>
`)
  write(`components/${name}/README.md`, `${guides[name].doc || name}\n\nQuelle: \`desktop/src/renderer/chrome/${guides[name].file}\`.\n`)
}
console.log(`junior: ${colors.length} colours, ${names.length} parts with preview → ${out}`)
