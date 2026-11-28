// Build check: what the user reads comes from Resources/*.localizable.json through t() and tn(), never from the code.
// Fails on text in JSX, on text in the props and fields that are shown (label, title, help, …) and on text handed to notify().
// A string counts as text when it holds two letters in a row; a key passed to t() or tn() is not text.
import { readFileSync, readdirSync } from 'node:fs'
import { join, relative } from 'node:path'
import ts from 'typescript'

const root = new URL('..', import.meta.url).pathname
const renderer = join(root, 'src/renderer')
const shown = new Set(['label', 'title', 'help', 'text', 'detail', 'name', 'empty', 'prompt', 'placeholder', 'action', 'meta', 'hint', 'sub', 'note', 'aria-label', 'alt', 'addHelp', 'foldHelp', 'section', 'group'])
// An identifier such as "inbox" or "rootPattern" is not text.
const wordy = (value) => /\p{L}{2,}/u.test(value) && !/^[a-z][A-Za-z0-9]*$/.test(value)
const problems = []

function textsIn(node, out = []) {
  if (ts.isCallExpression(node) && ts.isIdentifier(node.expression) && /^(t|tn)$/.test(node.expression.text)) return out
  if (ts.isStringLiteral(node) || ts.isNoSubstitutionTemplateLiteral(node)) {
    if (wordy(node.text)) out.push(node)
  } else if (ts.isTemplateExpression(node)) {
    if (wordy(node.head.text) || node.templateSpans.some((span) => wordy(span.literal.text))) out.push(node)
    node.templateSpans.forEach((span) => textsIn(span.expression, out))
    return out
  }
  ts.forEachChild(node, (child) => textsIn(child, out))
  return out
}

function check(file) {
  const source = ts.createSourceFile(file, readFileSync(file, 'utf8'), ts.ScriptTarget.Latest, true, file.endsWith('x') ? ts.ScriptKind.TSX : ts.ScriptKind.TS)
  const report = (node) => {
    const { line } = source.getLineAndCharacterOfPosition(node.getStart())
    problems.push(`${relative(renderer, file)}:${line + 1}: ${node.getText().slice(0, 80)}`)
  }
  const visit = (node) => {
    if (ts.isJsxText(node) && wordy(node.text)) report(node)
    else if (ts.isJsxExpression(node) && node.parent && (ts.isJsxElement(node.parent) || ts.isJsxFragment(node.parent)) && node.expression && !(ts.isJsxElement(node.parent) && node.parent.openingElement.tagName.getText() === 'style')) textsIn(node.expression).forEach(report)
    else if (ts.isJsxAttribute(node) && shown.has(node.name.getText()) && node.initializer) {
      textsIn(node.initializer).forEach(report)
      return
    } else if (ts.isPropertyAssignment(node) && shown.has(node.name.getText().replace(/['"]/g, ''))) {
      textsIn(node.initializer).forEach(report)
      return
    } else if (ts.isCallExpression(node) && ts.isIdentifier(node.expression) && node.expression.text === 'notify') {
      node.arguments.forEach((argument) => textsIn(argument).forEach(report))
      return
    }
    ts.forEachChild(node, visit)
  }
  visit(source)
}

for (const file of readdirSync(renderer, { recursive: true })) if (/\.tsx?$/.test(file)) check(join(renderer, file))
if (problems.length) {
  console.error(problems.join('\n') + `\n${problems.length} texts in code; they belong in Resources/*.localizable.json`)
  process.exit(1)
}
console.log('texts: all from Resources')
