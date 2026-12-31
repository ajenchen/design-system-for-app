#!/usr/bin/env node
// Finds what is left over, as a part of `npm run ios:clean`:
//
//   1. a name in Swift that nothing uses, and no document tells a product about
//   2. a test page that no specification, test or script names, and an example in Swift without an entry in its JSON file;
//      an example that left the sidebar because of another one (example-homes.json) that is not there or not public;
//      an example in the sidebar that only tries a limit, or that answers the same question as another one of its component,
//      without the sentence in example-homes.json that says what a reader would not learn without it
//      or a walk through an app of Apple whose screens no specification uses
//   3. a script, an `ios:` command, an option of a script or an export that nobody uses
//   4. a second type with the same name, which only a Mac would refuse, and a merge that nobody finished
//   5. trials: words such as 「量完就拿掉」, `Temporary:` or TODO, and code in a comment
//
// A page or a walk without a reader and a trial may wait for a recording, so they are only listed until somebody releases.
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { readFileSync } from 'node:fs'
import { basename, extname, join } from 'node:path'
import { exampleName, faultSet, isProof, isSet } from '../../apps/template/src/ios/graph.ts'
import { tableIn } from './job-table.mjs'
import { root } from './project.mjs'
import { withoutComments } from './swift-names.mjs'

// What there is. The files that come from the design system are its own matter.

const lock = readFileSync(join(root, 'governance/lock.json'), 'utf8')
const isManaged = (file) => file === 'governance/lock.json' || lock.includes(`"${file}":`) || /^\.(?:claude|agents|codex)\//.test(file)
const isText = (file) => /\.(?:swift|mjs|js|ts|tsx|md|mdx|json|sh|yml|yaml|py|ps1|cmd|command|m|pbxproj|xcscheme|css|html)$/.test(file) || !extname(file)
const files = () => execFileSync('git', ['ls-files', '--cached', '--others', '--exclude-standard'], { cwd: root, encoding: 'utf8', maxBuffer: 1 << 26 })
  .split('\n').filter((file) => file && isText(file) && file !== 'package-lock.json')
  .flatMap((file) => {
    try {
      return [{ file, text: readFileSync(join(root, file), 'utf8') }]
    } catch {
      // A link to a folder, or a file that somebody just took away.
      return []
    }
  })
const lineOf = (text, at) => text.slice(0, at).split('\n').length

// 1. Swift

/** SwiftUI, UIKit and Swift call these by themselves. */
const calledByApple = new Set(`body makeBody makeUIView updateUIView makeUIViewController updateUIViewController dismantleUIView dismantleUIViewController
makeCoordinator sizeThatFits placeSubviews makeCache updateCache explicitAlignment defaultValue reduce transferRepresentation hash encode path
animatableData setUp setUpWithError tearDown wrappedValue projectedValue allCases rawValue errorDescription description
numberOfComponents pickerView contactPicker`.split(/\s+/))
const declared = /^[ \t]*((?:@\w+(?:\([^)\n]*\))?\s+|[a-z]+(?:\(set\))? )*?)(func|var|let|struct|class|enum|protocol|actor|typealias|case) `?(\w+)/gm
/** A delegate of UIKit is told by its first word who speaks. */
const isDelegate = /^(?:\w*(?:View|Controller|Recognizer|Session|Interaction)|application|scene|numberOf\w+|textPaste\w+|[a-z]\w+(?:Did|Will|Should)[A-Z]\w+)$/

function unusedInSwift(all) {
  const swift = all.filter(({ file }) => file.endsWith('.swift') && file !== 'Package.swift').map(({ file, text }) => ({ file, text, code: withoutComments(text, '//') }))
  const used = new Map()
  for (const { code } of swift) for (const [word] of code.matchAll(/\w+/g)) used.set(word, (used.get(word) ?? 0) + 1)
  const told = new Set(all.filter(({ file }) => file.endsWith('.md')).flatMap(({ text }) => text.match(/\w+/g) ?? []))
  const declarations = swift.flatMap(({ file, text }) => [...text.matchAll(declared)].map(({ index, 1: before, 2: kind, 3: name }) => ({ file, line: lineOf(text, index + 1), before, kind, name })))
  const times = Map.groupBy(declarations, ({ name }) => name)
  return declarations.filter(({ file, before, kind, name }) => name !== '_' && used.get(name) <= times.get(name).length && !/\boverride\b|@main|@objc/.test(before)
    && !calledByApple.has(name) && !isDelegate.test(name) && !(/^public /.test(before.trimStart()) && told.has(name))
    && !(file.includes('UITests/') && (/^test/.test(name) || /Tests$/.test(name))) && !(kind === 'case' && /^[A-Z]/.test(name)))
    .map(({ file, line, kind, name }) => `${file}:${line}｜${kind} ${name}`)
}

/** Two types with one name in one target do not compile. Two are fine when both are private to their file. */
function twice(all) {
  const types = all.flatMap(({ file, text }) => {
    const [, target] = /^(Sources\/\w+|Catalog\/\w+)\/.*\.swift$/.exec(file) ?? []
    return target ? [...text.matchAll(/^((?:@\w+ |[a-z]+ )*?)(?:struct|class|enum|protocol|actor|typealias) (\w+)/gm)].map(([, before, name]) => ({ file, key: `${target}｜${name}`, isPrivate: /private /.test(before) })) : []
  })
  return [...Map.groupBy(types, ({ key }) => key)].filter(([, same]) => same.length > 1 && !same.every(({ isPrivate }) => isPrivate)).map(([key, same]) => `${key}：${same.map(({ file }) => basename(file)).join('、')}`)
}

// 2. Pages

const homes = 'scripts/ios/example-homes.json'
const isLimit = (id) => /^(?:long|longest|largest|near-end|scrolled)$/.test(id)
/** The first switch of the examples, which ends with what is shown for a name that it does not know: the names of a line and its view. */
const casesIn = (text) => [...text.split(/^ {8}default:/m)[0].matchAll(/^ {8}case ((?:"[\w-]+"(?:, )?)+):\s*(\w+)?/gm)]
  .map(({ index, 1: ids, 2: view }) => ({ index, view, ids: ids.match(/[\w-]+/g) }))

/**
 * The public examples that need a reason, each with the others that answer the same question: the same view draws them, or
 * they stand in one row of the table 「在 iOS 哪裡做同一件事」.
 */
function doubtful(all, { component, examples }) {
  const shown = examples.filter((one) => !isProof({ component }, one)).map(({ id }) => id)
  const textOf = (ending) => all.find(({ file }) => file.endsWith(`/${component}${ending}`))?.text ?? ''
  const views = Object.values(Object.groupBy(casesIn(textOf('Examples.swift')).filter(({ view }) => view), ({ view }) => view)).map((same) => same.flatMap(({ ids }) => ids))
  const rows = tableIn(textOf('.spec.md')).rows?.map((row) => row.examples) ?? []
  const groups = [...views, ...rows].map((ids) => shown.filter((id) => ids.includes(id))).filter(({ length }) => length > 1)
  return shown.map((id) => ({ id, others: [...new Set(groups.filter((ids) => ids.includes(id)).flat())].filter((one) => one !== id) }))
    .filter(({ id, others }) => isLimit(id) || others.length > 0)
}

/** The examples, who reads which, and what is wrong with each. */
function pagesIn(all) {
  const sets = all.filter(({ file }) => file.endsWith('.examples.json')).map(({ file, text }) => ({ file, ...JSON.parse(text) }))
  const readers = all.filter(({ file }) => !/\.examples\.json$|Examples\.swift$|stories\.tsx$|recordings\.json$|(?:leftovers|breakages)\.mjs$|checks\.json$/.test(file) && (/^(?:Sources|scripts|governance|docs)\//.test(file) || file.includes('UITests/')))
  const isRead = (component, id) => readers.some(({ file, text }) => text.includes(exampleName(component, id)) || text.includes(`${component}/${id}`)
    || (file.endsWith(`/${component}.spec.md`) && text.includes(`\`${id}\``))
    || (file.includes('UITests/') && text.includes(`"${id}"`) && new RegExp(`"${component}[/"]`).test(text)))
  const unread = sets.flatMap((set) => set.examples.filter((one) => one.proof && isProof(set, one) && !isRead(set.component, one.id)).map(({ id }) => `${set.file}｜${exampleName(set.component, id)}：測試頁，沒有規格、實測、測試或工具說到它`))
  const isShown = (name) => sets.flatMap((set) => set.examples.filter((one) => `${set.component}/${one.id}` === name).map((one) => !isProof(set, one)))[0]
  const { answeredBy = {}, limits = [], decides = {} } = JSON.parse(all.find(({ file }) => file === homes)?.text ?? '{}')
  const homeless = Object.entries(answeredBy).filter(([, home]) => !isShown(home)).map(([page, home]) => `${homes}｜${page}：${home} 不是公開的範例，回答不了它的問題`)
  const strangers = [...Object.keys(answeredBy), ...limits].filter((page) => isShown(page) !== false).map((page) => `${homes}｜${page}：沒有這個測試頁`)
  const asked = sets.filter(({ component }) => !isSet(component)).flatMap((set) => doubtful(all, set).map((one) => ({ ...one, file: set.file, page: `${set.component}/${one.id}` })))
  const unexplained = asked.filter(({ page }) => !decides[page]).map(({ file, page, id, others }) => `${file}｜${page}：${others.length > 0 ? `跟 ${others.join('、')} 回答同一個問題` : `${id} 只是試極限`}。加 "proof": true，或在 example-homes.json 的 decides 寫刪掉它讀者會少懂什麼`)
  const needless = Object.keys(decides).filter((page) => !asked.some((one) => one.page === page)).map((page) => `${homes}｜${page}：不用寫理由了`)
  const unlisted = all.filter(({ file }) => /Components\/.*Examples\.swift$/.test(file)).flatMap(({ file, text }) => {
    const component = basename(file, 'Examples.swift')
    const set = sets.find((one) => one.component === component)
    return casesIn(text).flatMap(({ index, ids }) => ids.map((id) => ({ id, index })))
      .filter(({ id }) => !set?.examples.some((one) => one.id === id) && !isRead(component, id) && component !== faultSet)
      .map(({ id, index }) => `${file}:${lineOf(text, index)}｜${id}：不在 ${component}.examples.json，也沒有測試打開它`)
  })
  return { unread, wrong: [...homeless, ...strangers, ...unexplained, ...needless, ...unlisted] }
}

/** A walk through an app of Apple is for what a specification says of its screens, or it proves something itself. */
function walksWithoutReader(all) {
  const [walks, readers] = [true, false].map((isWalk) => all.filter(({ file }) => file.includes('UITests/') === isWalk && !file.endsWith('recordings.json')))
  return walks.flatMap(({ file, text }) => text.split(/^(?=    func )/m).filter((test) => !/XCTAssert|XCTFail/.test(test))
    .flatMap((test) => [...test.matchAll(/\bSystemApp(?:\.start)?\(\s*"([\w-]+)"/g)].map(([, name]) => name))
    .filter((name) => !readers.some((one) => new RegExp(`\\b${name}-[a-z]|system-screens-${name}\\b|[\`"]${name}[\`"]`).test(one.text))).map((name) => `${file}｜${name}`))
}

// 3. Scripts

const isTool = (file) => /^(?:scripts\/ios|packaging\/cli|apps\/template\/src\/ios|\.storybook)\/[\w./-]+\.(?:mjs|ts|tsx|sh|py|ps1|cmd|command)$/.test(file) && !file.includes('/generated/')
/** Storybook opens these by their names. */
const entries = new Set(['main.ts', 'manager.ts', 'preview.ts', 'preview.tsx'])

function unusedScripts(all) {
  const ours = all.filter(({ file }) => !isManaged(file))
  const elsewhere = (file, wanted) => ours.some((one) => one.file !== file && wanted(one.text))
  const tools = ours.filter(({ file }) => isTool(file))
  const lonely = tools.filter(({ file }) => !entries.has(basename(file)) && !elsewhere(file, (text) => text.includes(basename(file)) || (/\.tsx?$/.test(file) && new RegExp(`/${basename(file, extname(file))}(?:\\.js)?['"]`).test(text))))
    .map(({ file }) => `${file}｜沒有人叫它`)
  const { scripts } = JSON.parse(ours.find(({ file }) => file === 'package.json').text)
  const own = Object.keys(scripts).filter((name) => name.startsWith('ios:') && !elsewhere('package.json', (text) => new RegExp(`${name}(?![\\w:-])`).test(text)))
    .map((name) => `package.json｜${name}：沒有流程、文件或工具用這個指令`)
  const options = tools.flatMap(({ file, text }) => [...new Set([...text.matchAll(/(?:includes|startsWith|indexOf)\(\s*['"`](--[a-z][\w-]*)=?['"`]|(?:===|case) ['"`](--[a-z][\w-]*)['"`]/g)].map(([, one, other]) => one ?? other))]
    .filter((option) => text.split(new RegExp(`${option}(?![\\w-])`)).length < 3 && !elsewhere(file, (other) => new RegExp(`${option}(?![\\w-])`).test(other)))
    .map((option) => `${file}｜${option}：沒有人用，檔案開頭也沒有寫`))
  const exports = tools.filter(({ file }) => /\.(?:mjs|ts|tsx)$/.test(file) && !file.endsWith('.stories.tsx')).flatMap(({ file, text }) => [...text.matchAll(/^export (?:async )?(?:const|let|function|class|type|interface) (\w+)/gm)]
    .filter(([, name]) => !elsewhere(file, (other) => new RegExp(`\\b${name}\\b`).test(other)))
    .map(({ index, 1: name }) => `${file}:${lineOf(text, index)}｜export ${name}：只有這個檔案自己用`))
  return [...lonely, ...own, ...options, ...exports]
}

// 4. Trials

const trials = /量完就拿掉|看完就拿掉|試完就拿掉|暫時的[：:。]|\bTemporary:|\bA trial that does not stay\b|\b(?:TODO|FIXME|XXX|HACK)\b/
/** A comment that a compiler could read: it ends like code and has no sentence in it. */
const code = /^\s*(?:\/\/|#)\s*(?:(?:(?:private |public |static )*(?:let|var|func|const|import|return|guard|struct) .*[({=;)\]]|\.[a-z]\w+\([^。，]*\)|[}\])]+[;,)]*)\s*)$/

/** Every line of ours that `is` says something about. */
const linesThat = (is, kinds) => (all) => all.filter(({ file }) => !isManaged(file) && !file.endsWith('/leftovers.mjs') && kinds.test(file) && !file.includes('/generated/'))
  .flatMap(({ file, text }) => text.split('\n').flatMap((line, index) => (is.test(line) ? [`${file}:${index + 1}｜${line.trim().slice(0, 80)}`] : [])))

// All of it

const always = {
  '沒有人用的 Swift': unusedInSwift,
  '範例和它的 JSON 對不上': (all) => pagesIn(all).wrong,
  '沒有人用的工具': unusedScripts,
  '兩個同名的型別，建置不起來': twice,
  '沒有合完的': linesThat(/^(?:<{7}|>{7}) /, /\.(?:swift|mjs|ts|tsx|json|sh|yml|md)$/),
  '寫在註解裡的程式': linesThat(code, /\.(?:swift|mjs|ts|tsx)$/),
}
/** Somebody is working on these, or they wait for a recording. */
const untilRelease = {
  '測試頁，沒有規格、實測、測試或工具說到它': (all) => pagesIn(all).unread,
  '走過 iOS 的 app，沒有一份規格用那些畫面': walksWithoutReader,
  '還沒拿掉的試驗': linesThat(trials, /\.(?:swift|mjs|ts|tsx|json|sh|yml|md)$/),
}
const listsOf = (kinds, all = files()) => Object.fromEntries(Object.entries(kinds).map(([title, find]) => [title, find(all)]))

export const check = ({ isRelease } = {}) => listsOf(isRelease ? { ...always, ...untilRelease } : always)
export const notes = ({ isRelease } = {}) => (isRelease ? {} : listsOf(untilRelease))

export function selftest() {
  const all = files()
  // In pieces, because this file is read as well.
  const [nobody, folder] = ['nobody', 'Catalog/Catalog/Components/Example']
  const broken = {
    '沒有人用的 Swift': [['Sources/AppDesignSystem/Example.swift', 'struct NobodyUsesThis {}\n']],
    '測試頁，沒有規格、實測、測試或工具說到它': [[`${folder}/Example.examples.json`, JSON.stringify({ component: 'Example', examples: [{ id: 'nobody-reads', proof: true }] })]],
    '走過 iOS 的 app，沒有一份規格用那些畫面': [[`${'Catalog'}/CatalogUITests/ExampleWalk.swift`, `    func testWalk() {\n        SystemApp.start("${'walk'}-of-nobody", "Health", self)\n    }\n`]],
    '範例和它的 JSON 對不上': [
      [`${folder}/ExampleExamples.swift`, '        case "nobody-lists": Color.red\n'],
      [homes, JSON.stringify({ answeredBy: { 'Badge/dot': 'Badge/nobody' } })], [homes, JSON.stringify({ limits: ['Badge/tabs'] })],
      [homes, JSON.stringify({ decides: { 'Badge/tabs': 'It answers a question of its own' } })],
      [`${folder}/Example.examples.json`, JSON.stringify({ component: 'Example', examples: [{ id: 'longest' }] })],
      // Two examples of one view without a reason.
      [homes, '{}', 'Catalog/Catalog/Components/Icon/'],
    ],
    '沒有人用的工具': [
      [`scripts/ios/${nobody}.mjs`, ''], ['scripts/ios/kept.mjs', `export const ${nobody}TakesThis = 1\nconst isIt = process.argv.includes('--${nobody}-asks')\n`],
      ['package.json', JSON.stringify({ scripts: { [`ios:${nobody}-runs`]: 'true' } })],
    ],
    '兩個同名的型別，建置不起來': [['Sources/AppDesignSystem/Example.swift', 'private struct Tag {}\n', 'Sources']],
    '沒有合完的': [['Catalog/Example.md', `${'<'.repeat(7)} HEAD\n`]],
    '還沒拿掉的試驗': [['Sources/AppDesignSystem/Example.swift', '// Temporary: until tomorrow\n']],
    '寫在註解裡的程式': [['Sources/AppDesignSystem/Example.swift', '        // .padding(12)\n']],
  }
  for (const [title, cases] of Object.entries(broken)) {
    const find = { ...always, ...untilRelease }[title]
    const before = find(all)
    for (const [file, text, start = file] of cases) {
      const news = find([...all.filter((one) => one.file !== file), { file, text }]).filter((line) => !before.includes(line) && line.startsWith(start))
      assert.ok(news.length > 0, `${title}: ${file} with „${text.trim().slice(0, 60)}“ is not found`)
    }
  }
  return `每一種多出來的東西都找得到（${Object.values(broken).flat().length} 種）`
}
