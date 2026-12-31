// Which components of the library a piece of Swift uses, by what stands in the code: the types and the modifiers of the
// library itself, and the parts of iOS that the first paragraph of a specification names. So a flow that nobody has
// recorded can show the real pictures of what it is made of.
//
//   node scripts/ios/used-components.mjs     checks itself
import assert from 'node:assert/strict'
import { readdirSync, readFileSync } from 'node:fs'
import { basename, join } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'
import { blocksIn, withoutComments, wordsIn, wordsOf } from './swift-names.mjs'

/** The group that says how things look, and has no part of a screen. */
const rules = '基礎'
/** The first paragraph of these names what a whole screen is made of. */
const whole = '畫面'
/** `Toggle`, `.alert`, `.badge(_:)` and `.pickerStyle(.segmented)`, but no way to make something many things are made of: `Section(isExpanded:)`. */
const wordsOfIOS = (text) => [...text.matchAll(/`(\.?\w+?)(Style)?(\(.*?\))?`/g)].flatMap(([, word, style, list = '(_:)']) => {
  if (style) return /\(\.\w+/.exec(list) ? [`Style${/\(\.\w+/.exec(list)[0]}`] : []
  return list === '(_:)' ? [word] : []
})

/** Every word of Swift that says which component it is. */
function readWords(library, groups) {
  const known = new Map()
  const folders = readdirSync(join(library, 'Components'))
  const all = folders.flatMap((component) => readdirSync(join(library, 'Components', component)).map((file) => ({ component, file: join(library, 'Components', component, file) })))
  const blocks = all.filter(({ file }) => file.endsWith('.swift'))
    .flatMap(({ component, file }) => blocksIn(file, withoutComments(readFileSync(file, 'utf8'), '//+')).map((block) => ({ component, ...block })))
  const types = new Set(blocks.filter(({ kind, name }) => name && kind !== 'extension').map(({ name }) => name))
  /** Whether an app can use it. */
  const isPublic = ({ text, kind }, word) => /^(?:@\w+ )*public\b/.test(text) || (kind === 'extension' && new RegExp(`\\bpublic [^\\n]*\\b${/\w+/.exec(word.replace('Style(', ''))[0]}\\b`).test(text))
  for (const block of blocks) for (const word of wordsOf(block, types)) if (isPublic(block, word)) known.set(word, block.component)
  const isOurs = (word) => word.startsWith('.') && blocks.some(({ text }) => new RegExp(`\\b(?:case|static)\\b[^\\n]*\\b${word.slice(1)}\\b`).test(text))
  // What iOS has under the same name comes before what another component only mentions.
  const natives = all.filter(({ component, file }) => file.endsWith('.spec.md') && ![rules, whole].includes(groups[component])).map(({ component, file }) => {
    const [intro] = readFileSync(file, 'utf8').replace(/^# .*\n+/, '').split(/\n\s*\n/)
    return { component, isNative: /層級：\*\*原生\*\*/.test(intro), words: wordsOfIOS(intro) }
  })
  for (const { component } of natives) if (!known.has(component)) known.set(component, component)
  for (const { component, isNative, words } of natives) if (isNative) for (const word of words) if (!known.has(word) && !isOurs(word)) known.set(word, component)
  return new Map([...known].filter(([, component]) => groups[component] !== rules))
}

/** @param groups The group of every component, which the pictures of the library tell. */
export function componentsIn(library, groups) {
  const known = readWords(library, groups)
  const order = Object.keys(groups)
  const named = (words) => [...new Set([...words].flatMap((word) => known.get(word) ?? []))].sort((a, b) => order.indexOf(a) - order.indexOf(b))
  return {
    ofCode: (code) => named(wordsIn(withoutComments(code, '//+').replace(/"(?:[^"\\\n]|\\.)*"/g, '""'))),
    /** What a text of Markdown names as code: `ItemRow`, `.searchable(text:)`. */
    ofText: (text) => named([...text.matchAll(/`(\.?\w+)[^`]*`/g)].map(([, word]) => word)),
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const { components } = await import('./definitions.mjs')
  const library = fileURLToPath(new URL('../../Sources/AppDesignSystem', import.meta.url))
  const groups = Object.fromEntries(components.map(({ component, group }) => [component, group]))
  if (process.argv.includes('--list')) console.log([...readWords(library, groups)].map((one) => one.join(' → ')).join('\n'))
  const { ofCode, ofText } = componentsIn(library, groups)
  const template = fileURLToPath(new URL('../../packaging/template/apps/starter/Starter/WorkshopsView.swift', import.meta.url))
  if (process.argv.includes('--list')) console.log(basename(template), ofCode(readFileSync(template, 'utf8')))
  assert.deepEqual(ofCode(readFileSync(template, 'utf8')).sort(), ['Avatar', 'Button', 'ItemHeader', 'ItemRow', 'LabeledContent', 'List', 'NavigationBar', 'Tag'])
  assert.deepEqual(ofText('一列的排法：`ItemRow`；兩欄：`NavigationSplitView`；找東西：`.searchable(text:)`').sort(), ['ItemRow', 'NavigationBar', 'Search'])
  // A text, a comment and a name of the app are no use of a component.
  assert.deepEqual(ofCode('// Avatar\nlet Toggles = "Gallery"\nform.loading()'), [])
  assert.deepEqual(ofCode('Picker("樣式", selection: $one) { }.pickerStyle(.segmented)').sort(), ['Picker', 'SegmentedControl'])
  console.log('It names the parts that a piece of Swift or a line of the plan uses')
}
