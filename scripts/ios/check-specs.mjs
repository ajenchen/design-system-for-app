// What the specifications say and what is written elsewhere stay the same: the symbols, and which components are our own.
// The screens that iOS draws alone have nothing of ours, and the words of the specifications still tell which component a
// piece of Swift or a line of a plan uses (used-components.mjs).
import { readdirSync, readFileSync } from 'node:fs'
import { basename, join } from 'node:path'
import { faultSet, layoutSet } from '../../apps/template/src/ios/graph.ts'
import { levelIn } from '../../apps/template/src/ios/not-native.ts'
import { own } from '../../apps/template/src/ios/own.ts'
import { components } from './definitions.mjs'
import { definitions, root, specs } from './project.mjs'
import { componentsIn } from './used-components.mjs'

function same(what, [one, ones], [other, others]) {
  if (ones.length === 0 || others.length === 0) throw Error(`Found no ${what} in ${ones.length === 0 ? one : other}`)
  const only = [[one, ones, others], [other, others, ones]]
    .map(([file, all, known]) => [file, all.filter((entry) => !known.includes(entry))])
    .filter(([, entries]) => entries.length > 0)
  if (only.length > 0) throw Error(`The ${what} differ:\n${only.map(([file, entries]) => `only in ${file}: ${entries.join('、')}`).join('\n')}`)
}

const part = (file, from, to) => readFileSync(file, 'utf8').split(from)[1]?.split(to)[0] ?? ''
const symbols = (text, pattern) => [...text.matchAll(pattern)].map(([, meaning, symbol]) => `${meaning.trim()}：${symbol}`)

export function checkSpecs() {
  for (const set of [faultSet, layoutSet].map((name) => join(definitions, 'Components', name))) {
    for (const file of readdirSync(set).filter((name) => name.endsWith('.swift'))) {
      // What the library does instead stands in a file of its own, for the second picture of a fault.
      if (file !== 'Ours.swift' && /^\s*(@\w+ )?import AppDesignSystem\b/m.test(readFileSync(join(set, file), 'utf8'))) throw Error(`${file} shows iOS alone, so it cannot import AppDesignSystem`)
    }
  }

  const table = join(specs, 'Icon/Icon.spec.md')
  const example = join(definitions, 'Components/Icon/IconExamples.swift')
  same('symbols',
    [table, symbols(part(table, '\n## 對照表', '\n## '), /\| ([^|`]+?) \| `([a-z0-9.]+)`/g)],
    [example, symbols(part(example, 'private static let actions', 'private struct SymbolGroup'), /\("([^"]+)", "([a-z0-9.]+)"/g)])

  const files = readdirSync(specs, { recursive: true }).filter((file) => file.endsWith('.spec.md'))
  same('components of our own',
    ['the specifications (自製)', files.filter((file) => levelIn(readFileSync(join(specs, file), 'utf8')) === '自製').map((file) => basename(file, '.spec.md'))],
    ['apps/template/src/ios/own.ts', own.flatMap((group) => group.components).map(({ component }) => component)])

  const { ofCode, ofText } = componentsIn(join(specs, '..'), Object.fromEntries(components.map(({ component, group }) => [component, group])))
  const template = readFileSync(join(root, 'packaging/template/apps/starter/Starter/WorkshopRegistration/WorkshopsView.swift'), 'utf8')
  for (const [found, wanted] of [
    [ofCode(template), 'Avatar Button ItemHeader ItemRow LabeledContent List NavigationBar Tag'],
    [ofText('一列的排法：`ItemRow`；兩欄：`NavigationSplitView`；找東西：`.searchable(text:)`'), 'ItemRow NavigationBar Search'],
    [ofCode('Picker("樣式", selection: $one) { }.pickerStyle(.segmented)'), 'Picker SegmentedControl'],
    // A text, a comment and a name of the app are no use of a component.
    [ofCode('// Avatar\nlet Toggles = "Gallery"\nform.loading()'), ''],
  ]) if (found.toSorted().join(' ') !== wanted) throw Error(`These components are used: ${wanted || 'none'}. Found: ${found.join(' ') || 'none'}`)
}
