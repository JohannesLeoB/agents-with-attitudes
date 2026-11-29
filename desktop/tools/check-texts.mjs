// Build check: what the user reads comes from Resources/*.localizable.json through t() and tn(), never from the code.
// Fails on every string or template literal in the renderer that holds readable text (two letters in a row),
// wherever it sits: JSX, props, fallbacks, returns, arrays, variables.
// Not text, by rule: a key passed to t() or tn(); an identifier or code-shaped word; a string typed as a fixed code
// (union of literals); import paths; object keys; CSS, DOM and event names by the property or call they sit in;
// diagnostics handed to an Error or console; markup tags and entities; bare units; <style> content.
// Also fails on every literal key passed to t() or tn() that is missing from Resources, or lacks de or en.
import { readFileSync, readdirSync } from 'node:fs'
import { join, relative } from 'node:path'
import ts from 'typescript'

const root = new URL('..', import.meta.url).pathname
const renderer = join(root, 'src/renderer')

const resources = join(root, '../Resources')
const table = {}
for (const name of readdirSync(resources).filter((file) => file.endsWith('.localizable.json'))) Object.assign(table, JSON.parse(readFileSync(join(resources, name), 'utf8')).keys)

const letters = (value) => /\p{L}{2,}/u.test(value)
const units = /^(mm|cm|m|pt|px|em|rem|fr|vh|vw|deg|ms|s|kg|KB|MB|GB|EUR|%)$/
const markup = (value) => value.replace(/<[^>]*>|&#?\w+;/g, ' ')
// A word without spaces that looks like code: kebab-case, dotted key, path, MIME type, CSS variable, hex colour, charset, placeholder.
const symbols = /[#@%&<>{}()/.:_*=?-]/
const code = (value) => /^[a-z0-9#@%&<>{}()/.:_*=?-][\w#@%&<>{}()/.:*=?+-]*$/.test(value) && symbols.test(value.replace(/[.:,;!?]+$/, ''))
const codeShaped = (value) => code(value) || /^[a-z][A-Za-z0-9]*$/.test(value)
// A locale tag such as de-DE is text-dependent formatting: the language comes from texts.ts, never from a fixed tag.
const locale = (value) => /^[a-z]{2}-[A-Z]{2}$/.test(value)
// A CSS value such as "minmax(0, 1fr)" or "297mm 210mm": lowercase ASCII words with digits or brackets.
const cssValue = (value) => /^[\w\s.,()%#/+*-]+$/.test(value) && !/[A-Z]/.test(value) && /[\d()]/.test(value)
// A lowercase prefix such as "file:" directly before a placeholder is a key prefix; after a placeholder it is a word.
const wordy = (value, head = false) => {
  if (locale(value)) return true
  const text = markup(value)
  if (!letters(text)) return false
  const trimmed = text.trim()
  if (head && /^[a-z]+:$/.test(trimmed)) return false
  const tokens = trimmed.split(/[\s·,]+/).filter(Boolean)
  return !(units.test(trimmed) || codeShaped(trimmed) || units.test(trimmed.replace(/^[\d\s.,]+/, '')) || cssValue(trimmed) || tokens.every(code))
}

// Properties, attributes and calls whose string values are class names, CSS, DOM or event names, not text.
const codeProps = new Set(['className', 'type', 'key', 'role', 'rel', 'target', 'href', 'src', 'id', 'htmlFor', 'viewBox', 'd', 'fill', 'stroke', 'xmlns', 'style', 'accept', 'inputMode', 'autoComplete', 'dominantBaseline', 'textAnchor', 'font', 'fontFamily', 'fontWeight', 'fillStyle', 'strokeStyle', 'textBaseline', 'textAlign', 'cursor', 'display', 'position', 'overflow', 'color', 'background', 'border', 'transform', 'transition', 'gridTemplateColumns', 'gridTemplateRows', 'gridColumn', 'gridRow', 'margin', 'padding', 'width', 'height', 'gap', 'minWidth', 'maxWidth', 'minHeight', 'maxHeight', 'inset', 'top', 'left', 'right', 'bottom', 'zIndex', 'opacity', 'filter', 'boxShadow', 'outline', 'content', 'aspectRatio', 'alignItems', 'justifyContent', 'flex', 'folder', 'effectAllowed', 'dropEffect', 'direction', 'encoding', 'charset'])
const codeCalls = new Set(['addEventListener', 'removeEventListener', 'dispatchEvent', 'querySelector', 'querySelectorAll', 'getElementById', 'matches', 'closest', 'getPropertyValue', 'setProperty', 'removeProperty', 'getAttribute', 'setAttribute', 'removeAttribute', 'matchMedia', 'createElement', 'getData', 'setData', 'startsWith', 'endsWith', 'import', 'require', 'Event', 'CustomEvent', 'RegExp', 'Blob', 'File', 'toDataURL', 'toBlob', 'getContext', 'DOMParser', 'parseFromString'])
const isCodeProp = (name) => codeProps.has(name) || name.startsWith('data-') || (name.startsWith('aria-') && name !== 'aria-label') || /^on[A-Z]/.test(name)
// A code slot holds code only when its value is shaped like code: a lowercase word (camelCase, kebab-case), a CSS value, a path.
// A capitalised word, a word with non-ASCII letters or a sentence under a code-named property is text.
const word = (value) => /^[a-z][A-Za-z0-9]*(-[A-Za-z0-9]+)*$/.test(value) || code(value) || /^[A-Z][A-Z0-9_]+$/.test(value) || /^[a-z]+\/[\w.+-]+(;[\w-]+=[\w-]+)*$/.test(value)
const fonts = new Set(['font', 'fontFamily'])
const lists = new Set(['className', 'transition', 'transform', 'gridTemplateColumns', 'gridTemplateRows', 'gridColumn', 'gridRow', 'margin', 'padding', 'gap', 'border', 'boxShadow', 'outline', 'filter', 'inset', 'background', 'fill', 'stroke', 'viewBox', 'rel', 'role'])
const shaped = (name, value) => {
  const text = value.trim()
  if (name.startsWith('data-') || name.startsWith('aria-') || /^on[A-Z]/.test(name)) return true
  if (name === 'd') return /^[MmLlHhVvCcSsQqTtAaZz\d\s.,-]+$/.test(text)
  if (fonts.has(name)) return /^[\w\s.,"'-]+$/.test(text)
  const tokens = text.split(/[\s,]+/).filter(Boolean)
  if (tokens.length > 1 && !lists.has(name) && !cssValue(text)) return false
  return tokens.every((token) => word(token) || units.test(token) || cssValue(token) || /^[\d.+-]+(px|ms|s|%)?$/.test(token))
}
const nameOf = (name) => (name && (ts.isIdentifier(name) || ts.isStringLiteral(name) || ts.isNoSubstitutionTemplateLiteral(name)) ? name.text : '')
const calleeOf = (call) => {
  const e = call.expression
  return ts.isPropertyAccessExpression(e) ? e.name.text : ts.isIdentifier(e) ? e.text : e.kind === ts.SyntaxKind.ImportKeyword ? 'import' : ''
}

const config = ts.getParsedCommandLineOfConfigFile(join(root, 'tsconfig.web.json'), {}, { ...ts.sys, onUnRecoverableConfigFileDiagnostic: () => {} })
const program = ts.createProgram(config.fileNames, config.options)
const checker = program.getTypeChecker()
const problems = []

// A literal the type system reads as one of a fixed set of codes, such as a folder or a view name.
function fixedCode(node) {
  const type = checker.getContextualType(node)
  if (!type) return false
  const parts = type.isUnion() ? type.types : [type]
  const empty = (part) => (part.flags & (ts.TypeFlags.Undefined | ts.TypeFlags.Null)) !== 0
  return parts.every((part) => part.isStringLiteral() || empty(part)) && parts.some((part) => part.isStringLiteral())
}

// Whether a literal is code by where it sits; climbs through grouping, ternaries, fallbacks and template spans.
function isCode(literal, text) {
  let child = literal
  for (let up = child.parent; up; child = up, up = up.parent) {
    if (ts.isParenthesizedExpression(up) || ts.isAsExpression(up) || ts.isNonNullExpression(up) || ts.isTemplateSpan(up) || ts.isTemplateExpression(up) || ts.isSatisfiesExpression(up)) continue
    if (ts.isConditionalExpression(up) && up.condition !== child) continue
    if (ts.isBinaryExpression(up)) {
      const op = up.operatorToken.kind
      if (op === ts.SyntaxKind.PlusToken || op === ts.SyntaxKind.BarBarToken || op === ts.SyntaxKind.QuestionQuestionToken || op === ts.SyntaxKind.AmpersandAmpersandToken) continue
      if (op === ts.SyntaxKind.EqualsToken && ts.isPropertyAccessExpression(up.left) && isCodeProp(up.left.name.text)) return shaped(up.left.name.text, text)
      return [ts.SyntaxKind.EqualsEqualsEqualsToken, ts.SyntaxKind.ExclamationEqualsEqualsToken, ts.SyntaxKind.EqualsEqualsToken, ts.SyntaxKind.ExclamationEqualsToken].includes(op)
    }
    if (ts.isImportDeclaration(up) || ts.isExportDeclaration(up) || ts.isExternalModuleReference(up) || ts.isLiteralTypeNode(up) || ts.isCaseClause(up)) return true
    if (ts.isPropertyAssignment(up)) return up.name === child || (isCodeProp(nameOf(up.name)) && shaped(nameOf(up.name), text))
    if (ts.isJsxExpression(up) && ts.isJsxAttribute(up.parent)) return isCodeProp(up.parent.name.getText()) && shaped(up.parent.name.getText(), text)
    if (ts.isJsxAttribute(up)) return isCodeProp(up.name.getText()) && shaped(up.name.getText(), text)
    if (ts.isElementAccessExpression(up)) return up.argumentExpression === child
    if (ts.isCallExpression(up) || ts.isNewExpression(up)) {
      const callee = ts.isNewExpression(up) ? up.expression.getText() : calleeOf(up)
      if (ts.isCallExpression(up) && ts.isPropertyAccessExpression(up.expression) && up.expression.expression.getText() === 'console') return true
      return /^(t|tn)$/.test(callee) || /Error$/.test(callee) || codeCalls.has(callee)
    }
    return false
  }
  return false
}

// Whether a call is the app's t() or tn() from core/texts.ts, not a local variable of that name.
function textCall(call) {
  if (!ts.isIdentifier(call.expression) || !/^(t|tn)$/.test(call.expression.text)) return false
  let symbol = checker.getSymbolAtLocation(call.expression)
  if (symbol && symbol.flags & ts.SymbolFlags.Alias) symbol = checker.getAliasedSymbol(symbol)
  return (symbol?.declarations ?? []).some((d) => d.getSourceFile().fileName === join(renderer, 'core/texts.ts'))
}

function check(source) {
  const report = (node, message = node.getText().slice(0, 80)) => {
    const { line } = source.getLineAndCharacterOfPosition(node.getStart())
    problems.push(`${relative(renderer, source.fileName)}:${line + 1}: ${message}`)
  }
  const visit = (node) => {
    if (ts.isCallExpression(node) && textCall(node)) {
      const key = node.arguments[0]
      if (key && (ts.isStringLiteral(key) || ts.isNoSubstitutionTemplateLiteral(key))) {
        const entry = table[key.text]
        if (!entry) report(key, `key ${key.text} is not in Resources`)
        else if (!entry.de || !entry.en) report(key, `key ${key.text} lacks ${entry.de ? 'en' : 'de'}`)
      }
    }
    if (ts.isJsxElement(node) && node.openingElement.tagName.getText() === 'style') return
    if (ts.isJsxText(node)) {
      if (wordy(node.text)) report(node)
      return
    }
    if (ts.isStringLiteral(node) || ts.isNoSubstitutionTemplateLiteral(node)) {
      if (wordy(node.text) && !isCode(node, node.text) && !fixedCode(node)) report(node)
      return
    }
    if (ts.isTemplateExpression(node)) {
      const parts = [node.head, ...node.templateSpans.map((span) => span.literal)]
      if (parts.some((part, index) => wordy(part.text, index === 0)) && !isCode(node, node.getText().slice(1, -1)) && !fixedCode(node)) report(node)
    }
    ts.forEachChild(node, visit)
  }
  visit(source)
}

for (const source of program.getSourceFiles()) if (source.fileName.startsWith(renderer + '/')) check(source)
if (problems.length) {
  console.error(problems.join('\n') + `\n${problems.length} problems: texts belong in Resources/*.localizable.json, keys must exist there`)
  process.exit(1)
}
console.log('texts: all from Resources')
