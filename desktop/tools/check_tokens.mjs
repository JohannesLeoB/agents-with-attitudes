// Findings for review: every value in the renderer's styles is a token from Resources/tokens.css.
// Styles are CSS files, <style> text in TSX and inline style objects in TS/TSX (style={{ ... }}, anything typed CSSProperties).
// A variable must be a token, be declared from tokens in these styles (outside comments), or be set as a style key by the code itself.
// Fails on any other variable and on a literal length, time, angle or colour (hex, rgb(), hsl() ..., named) in a style value.
// A value built from a variable (`${size}pt`, x * scale) is data, not a literal, and passes; so do 0, var() and calc() of var().
import { readFileSync, readdirSync } from 'node:fs'
import { join, relative } from 'node:path'
import ts from 'typescript'

const root = new URL('..', import.meta.url).pathname
const renderer = join(root, 'src/renderer')
const files = readdirSync(renderer, { recursive: true }).map((file) => join(renderer, file))
const read = (file) => readFileSync(file, 'utf8')
const noComments = (text) => text.replace(/\/\*[\s\S]*?\*\//g, '')
const styles = files.filter((file) => file.endsWith('.css'))

const declared = (text) => [...noComments(text).matchAll(/(?:^|[;{}\s])--([A-Za-z0-9-]+)\s*:/g)].map((m) => m[1])
const tokens = new Set(declared(read(join(root, '../Resources/tokens.css'))))
const known = new Set(tokens)
for (const name of styles) for (const variable of declared(read(name))) known.add(variable)

// --- literals in a style value
const units = 'px|ms|s|rem|em|vh|vw|vmin|vmax|pt|deg|turn|rad|ch|cm|mm'
// Not literals: the window itself (100vh, 100vw: read from the system) and the unit a unitless token is multiplied by (`* 1em`, `* -1turn`).
const lengthRule = new RegExp(`(?:(?<![\\w.#])-|(?<![\\w.#-]))(?!100v[hw]\\b)(?:\\d*\\.\\d+|\\d+)(?:${units})\\b|(?<![\\w.#-])(?!100v[hw]\\b)(?:\\d*\\.\\d+|\\d+)(?:${units})\\b`, 'g')
const hexRule = /(?<![\w&])#[0-9a-fA-F]{3,8}\b/g
const functionRule = /(?<![\w-])(?:rgba?|hsla?|hwb|lab|lch|oklab|oklch|color)\(/g
const names = 'aliceblue antiquewhite aqua aquamarine azure beige bisque black blanchedalmond blue blueviolet brown burlywood cadetblue chartreuse chocolate coral cornflowerblue cornsilk crimson cyan darkblue darkcyan darkgoldenrod darkgray darkgreen darkgrey darkkhaki darkmagenta darkolivegreen darkorange darkorchid darkred darksalmon darkseagreen darkslateblue darkslategray darkslategrey darkturquoise darkviolet deeppink deepskyblue dimgray dimgrey dodgerblue firebrick floralwhite forestgreen fuchsia gainsboro ghostwhite gold goldenrod gray green greenyellow grey honeydew hotpink indianred indigo ivory khaki lavender lavenderblush lawngreen lemonchiffon lightblue lightcoral lightcyan lightgoldenrodyellow lightgray lightgreen lightgrey lightpink lightsalmon lightseagreen lightskyblue lightslategray lightslategrey lightsteelblue lightyellow lime limegreen linen magenta maroon mediumaquamarine mediumblue mediumorchid mediumpurple mediumseagreen mediumslateblue mediumspringgreen mediumturquoise mediumvioletred midnightblue mintcream mistyrose moccasin navajowhite navy oldlace olive olivedrab orange orangered orchid palegoldenrod palegreen paleturquoise palevioletred papayawhip peachpuff peru pink plum powderblue purple rebeccapurple red rosybrown royalblue saddlebrown salmon sandybrown seagreen seashell sienna silver skyblue slateblue slategray slategrey snow springgreen steelblue tan teal thistle tomato turquoise violet wheat white whitesmoke yellow yellowgreen'
const nameRule = new RegExp(`(?<![\\w-])(?:${names.split(' ').join('|')})(?![\\w-])`, 'gi')
// Properties whose values are names or text, not colours.
const nameProps = /^(font|font-?family|grid-?area|grid-?template-?areas?|grid-?(row|column)(-?(start|end))?|animation(-?name)?|will-?change|transition-?property|content|counter-?\w*|quotes|list-?style-?type)$/i
const unit = (text) => text.replace(/\*\s*-?1(?:r?em|turn)\b/g, ' ')
const bare = (text) => unit(text).replace(/url\([^)]*\)/g, ' ').replace(/(["'])(?:\\.|(?!\1).)*\1/g, ' ')

/** Literals found in one style value. `property` is the CSS name, `text` the value. */
function literalsIn(property, text) {
  const value = bare(text)
  const found = [...value.matchAll(lengthRule), ...value.matchAll(hexRule), ...value.matchAll(functionRule)].map((m) => m[0])
  if (!nameProps.test(property)) found.push(...[...value.matchAll(nameRule)].map((m) => m[0]))
  return found
}

const problems = []
const note = (shown, message) => problems.push(`${shown}: ${message}`)

// A name cut off by `${...}` or ending in a dash is built by the code: its start must belong to a known variable.
function checkVariables(shown, text) {
  for (const [, variable, rest] of text.matchAll(/var\(\s*--([A-Za-z0-9-]+)(\0?)/g)) {
    if (rest || variable.endsWith('-') ? [...known].some((name) => name.startsWith(variable)) : known.has(variable)) continue
    note(shown, `--${variable} is not a token`)
  }
}

function checkStyleText(shown, raw) {
  const text = unit(noComments(raw))
  checkVariables(shown, text)
  for (const [literal] of [...text.matchAll(lengthRule), ...text.matchAll(hexRule), ...text.matchAll(functionRule)]) note(shown, `literal ${literal}`)
  for (const [, property, value] of text.matchAll(/(?:^|[;{}\s])([A-Za-z-]+)\s*:\s*([^;{}]+)(?=[;}])/g)) {
    if (nameProps.test(property)) continue
    for (const literal of bare(value).matchAll(nameRule)) note(shown, `literal ${literal[0]}`)
  }
}

// --- TS and TSX
const config = ts.getParsedCommandLineOfConfigFile(join(root, 'tsconfig.web.json'), {}, { ...ts.sys, onUnRecoverableConfigFileDiagnostic: () => {} })
const program = ts.createProgram(config.fileNames, config.options)
const checker = program.getTypeChecker()
const sources = program.getSourceFiles().filter((source) => source.fileName.startsWith(renderer + '/'))

const isText = (n) => ts.isStringLiteral(n) || ts.isNoSubstitutionTemplateLiteral(n)
const nameOf = (name) => {
  if (!name) return ''
  if (ts.isIdentifier(name) || isText(name)) return name.text
  if (ts.isComputedPropertyName(name)) {
    let e = name.expression
    while (ts.isAsExpression(e) || ts.isParenthesizedExpression(e)) e = e.expression
    if (isText(e)) return e.text
  }
  return ''
}
const dash = (name) => name.replace(/[A-Z]/g, (c) => '-' + c.toLowerCase())
const where = (source, node) => `${relative(renderer, source.fileName)}:${source.getLineAndCharacterOfPosition(node.getStart()).line + 1}`
const partsOf = (template) => [template.head, ...template.templateSpans.map((span) => span.literal)]

// Custom properties the code sets as style keys.
for (const source of sources) {
  const visit = (node) => {
    if (ts.isPropertyAssignment(node)) {
      const key = nameOf(node.name)
      if (key.startsWith('--')) known.add(key.slice(2))
    }
    if (ts.isCallExpression(node) && ts.isPropertyAccessExpression(node.expression) && node.expression.name.text === 'setProperty') {
      const first = node.arguments[0]
      if (first && isText(first) && first.text.startsWith('--')) known.add(first.text.slice(2))
    }
    ts.forEachChild(node, visit)
  }
  visit(source)
}

for (const name of styles) checkStyleText(relative(renderer, name), read(name))

// Unitless numbers React leaves as they are.
const plain = new Set('animationIterationCount aspectRatio borderImageOutset borderImageSlice borderImageWidth boxFlex boxFlexGroup boxOrdinalGroup columnCount columns flex flexGrow flexPositive flexShrink flexNegative flexOrder gridArea gridRow gridRowEnd gridRowSpan gridRowStart gridColumn gridColumnEnd gridColumnSpan gridColumnStart fontWeight lineClamp lineHeight opacity order orphans scale tabSize widows zIndex zoom fillOpacity floodOpacity stopOpacity strokeDasharray strokeDashoffset strokeMiterlimit strokeOpacity strokeWidth'.split(' '))

// Whether an object literal is a style object: the style attribute, or typed CSSProperties.
function styleObject(object) {
  let up = object.parent
  while (up && (ts.isParenthesizedExpression(up) || ts.isAsExpression(up) || ts.isSatisfiesExpression(up))) up = up.parent
  if (up && ts.isJsxExpression(up) && up.parent && ts.isJsxAttribute(up.parent) && up.parent.name.getText() === 'style') return true
  const type = checker.getContextualType(object)
  if (!type) return false
  const parts = type.isUnion() ? type.types : [type]
  return parts.some((part) => {
    const symbol = part.aliasSymbol ?? part.getSymbol()
    if (symbol?.name === 'CSSProperties') return true
    return (symbol?.declarations ?? []).some((d) => d.getSourceFile().fileName.includes('/csstype/'))
  })
}

// Literals inside a style value: every string or template part; numbers only where they stand for the value itself.
function checkValue(source, property, node) {
  const custom = property.startsWith('--')
  const css = custom ? 'x' : dash(property)
  const walk = (n, standing) => {
    if (isText(n)) {
      for (const literal of literalsIn(css, n.text)) note(where(source, n), `literal ${literal} in style ${property}`)
      return
    }
    if (ts.isTemplateExpression(n)) {
      for (const part of partsOf(n)) for (const literal of literalsIn(css, part.text)) note(where(source, n), `literal ${literal} in style ${property}`)
      for (const span of n.templateSpans) walk(span.expression, false)
      return
    }
    if (ts.isPrefixUnaryExpression(n) && ts.isNumericLiteral(n.operand)) return walk(n.operand, standing)
    if (ts.isNumericLiteral(n)) {
      if (standing && !custom && !plain.has(property) && Number(n.text) !== 0) note(where(source, n), `literal ${n.getText()} in style ${property}`)
      return
    }
    if (ts.isParenthesizedExpression(n) || ts.isAsExpression(n) || ts.isNonNullExpression(n) || ts.isSatisfiesExpression(n)) return walk(n.expression, standing)
    if (ts.isConditionalExpression(n)) {
      walk(n.whenTrue, standing)
      walk(n.whenFalse, standing)
      return
    }
    if (ts.isBinaryExpression(n)) {
      const op = n.operatorToken.kind
      const keeps = standing && (op === ts.SyntaxKind.BarBarToken || op === ts.SyntaxKind.QuestionQuestionToken || op === ts.SyntaxKind.AmpersandAmpersandToken)
      walk(n.left, keeps)
      walk(n.right, keeps)
      return
    }
    if (ts.isObjectLiteralExpression(n)) return // a nested style object is visited as a style object on its own
    ts.forEachChild(n, (child) => walk(child, false))
  }
  walk(node, true)
}

for (const source of sources) {
  const visit = (node) => {
    if (isText(node)) {
      checkVariables(where(source, node), node.text)
      // A colour literal is a colour wherever it sits: a style key, a prop such as `ground`, a variable.
      if (/^\s*(?:#[0-9a-fA-F]{3,8}|(?:rgba?|hsla?|hwb|lab|lch|oklab|oklch|color)\(.*)\s*$/.test(node.text)) note(where(source, node), `literal colour ${node.text}`)
    }
    if (ts.isTemplateExpression(node)) for (const part of [partsOf(node).map((p) => p.text).join('\0')]) checkVariables(where(source, node), part)
    if (ts.isJsxElement(node) && node.openingElement.tagName.getText() === 'style') {
      const text = node.children
        .map((child) => {
          if (ts.isJsxText(child)) return child.text
          const e = ts.isJsxExpression(child) ? child.expression : undefined
          if (e && isText(e)) return e.text
          if (e && ts.isTemplateExpression(e)) return partsOf(e).map((part) => part.text).join(' ')
          return ' '
        })
        .join('')
      checkStyleText(where(source, node), text)
    }
    if (ts.isObjectLiteralExpression(node) && styleObject(node)) {
      for (const property of node.properties) if (ts.isPropertyAssignment(property)) checkValue(source, nameOf(property.name), property.initializer)
    }
    ts.forEachChild(node, visit)
  }
  visit(source)
}

const unique = [...new Set(problems)]
if (unique.length) {
  console.error(unique.join('\n'))
}
// --- sizes off the ladder: boxes, gaps, heights and widths lie on multiples of 4, with 2 for special cases. Strokes (1, 1.3) are not boxes. Font sizes, icon sizes,
// motion and foreign sizes are not size tokens. The list only reports; it stops nothing.
const offLadder = [...read(join(root, '../Resources/tokens.css')).matchAll(/--size-[0-9p]+:\s*([0-9.]+)px/g)].map((m) => Number(m[1])).filter((n) => n > 2 && n % 4)
if (offLadder.length) console.error(`off the 4 ladder: ${offLadder.map((n) => `size ${n}`).join(', ')}`)
console.log(`styles: ${styles.length} css files and ${sources.length} scripts on ${tokens.size} tokens, no literal values`)
