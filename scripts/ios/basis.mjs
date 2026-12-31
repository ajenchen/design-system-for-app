#!/usr/bin/env node
// Finds what stands in the library without coming from iOS (governance/overlay.md「誰決定長什麼樣子」):
//
//   1. a rule in a specification without its basis: a row of a table, an item of a list or a paragraph
//   2. a word of the web design system, read from the installed package
//   3. something that was taken out and is there again
//
//   node scripts/ios/basis.mjs [component …]     (all, or only these)
//   node scripts/ios/basis.mjs --quotes          compares the quotations of Apple with its pages (needs the network)
//   node scripts/ios/basis.mjs --selftest        breaks one row of each kind and fails unless it is found
//
// The basis stands in the row or item itself, in the item that it belongs to, or, for a whole table or list, in the sentence
// directly above it. 「同上」 and 「同一頁」 have that of the row above. What only points to another specification has its basis there. How our
// API is called and what a component is made of are no rules: `isNoRule`. The table 「不是 iOS 給的」 has a form of its own, which `ios:not-native` and
// `ios:measured` check, and so have the numbers in 「從 iOS 拿的」.
import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { basename, dirname, join, relative } from 'node:path'
import { allowedByUser, jobHeading, numbersIn } from '../../apps/template/src/ios/not-native.ts'
import { recordings } from './definitions.mjs'
import { readMeasures } from './measures.mjs'
import { root } from './project.mjs'
import { devicesOfProof, hasMeasure, hasScreen, hasTest, proofsIn, systemWords, unseenDevices } from './proofs.mjs'
import { blocksIn, checkQuotes, quotationsIn, stands } from './quotes.mjs'

/** Whether it fails. Nothing was left without a basis on 2026-12-31, and nothing may come back. */
const isRequired = true

// 1. A rule without its basis

const withoutRules = ['參考', '不是 iOS 給的', jobHeading]
/** The sections that also say how our API is called. */
const withCalls = ['怎麼用', '無障礙']
/** The first column of a table that only lists what the API has. */
const api = ['API', '參數']
const apple = /\]\((https:\/\/(?:developer|support|apps)\.apple\.com\/(?:[^()\s]|\([^()\s]*\))+)\)/

const isTable = (line) => line.startsWith('|')
const cellsOf = (line) => line.replace(/^\||\|\s*$/g, '').split(/(?<!\\)\|/).map((cell) => cell.trim())

/** The names of the pages of Apple that the specification lists, as a row can use them. */
function pagesIn(lines) {
  const start = lines.findIndex((line) => line === '## 參考')
  if (start < 0) return []
  const end = lines.findIndex((line, index) => index > start && line.startsWith('## '))
  return lines.slice(start, end < 0 ? undefined : end)
    .flatMap((line) => [...line.matchAll(/\[([^\]]+)\]\(https:\/\/(?:developer|support|apps)\.apple\.com\//g)].map(([, name]) => name))
}

const escaped = (text) => text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')
/** 「見 Layout」 or 「Layout：「…」」. `Layout` alone is an ordinary word, or a type. */
const names = (text, page) =>
  new RegExp(`(?:見|照|依|依據|Apple 的|Apple：|規範：|（)[ 「]*${escaped(page)}(?!\\w)|(?<![\\w\`])${escaped(page)}」?(?:：| ?說)`).test(text)

/** 「見 Layout 規格的「左右邊距」」 or `Layout.spec.md`. */
const pointer = '(?:見 ?|照 ?)?(?:`(\\w+)\\.spec\\.md`|`?([A-Z]\\w+)`? ?規格)(?: ?的? ?「([^」]+)」)?'
const isPointer = new RegExp(`^${pointer}(?: ?[、和或] ?${pointer})*。?$`)
const pointsWith = new RegExp(`^[^，；→]*(?:→ ?(?:見 ?)?|見 ?|：)${pointer}(?: ?[、和或] ?${pointer})*$`)

/** The name of a component alone points to its specification: 「→ `SelectionList`」. */
const withFiles = (text) => text.replace(/((?:→|見|\||、|或|和) ?)`?([A-Z]\w+)`?(?= ?(?:。|\||、|或|和|$))/g, (all, before, name) =>
  specifications.has(name) ? `${before}\`${name}.spec.md\`` : all)

/** Whether it says nothing itself. In 「從 iOS 拿的」 the columns before the value only name what it is. */
function onlyPoints(line, section) {
  const text = withFiles(line)
  if (!isTable(text)) return text.replace(/^\s*(?:[-*]|\d+\.) /, '').split('。').filter((one) => one.trim()).every((one) => pointsWith.test(one.trim()))
  const cells = cellsOf(text).slice(section === '從 iOS 拿的' ? -1 : 1).filter((cell) => cell && cell !== '—')
  return cells.length > 0 && cells.every((cell) => isPointer.test(cell))
}

/** What is wrong with the place that it points to: it has to exist, and to be checked itself. */
function wrongPlace(text) {
  for (const [, file, name = file, heading] of withFiles(text).matchAll(new RegExp(pointer, 'g'))) {
    const lines = specifications.get(name)
    if (!lines) return `沒有 ${name} 這份規格`
    if (!heading) continue
    const at = lines.findIndex((line) => /^#{2,} /.test(line) && line.replace(/^#+ /, '').trim() === heading)
    if (at < 0) return `沒有 ${name} 規格的「${heading}」這一段`
    const section = lines.slice(0, at + 1).findLast((line) => line.startsWith('## ')).slice(3).trim()
    if (section === '參考') return `${name} 規格的「${heading}」不在檢查裡`
  }
}

/** What is wrong with the basis of a rule, and nothing when it has one. */
function doubt(text, pages) {
  const proofs = [...text.matchAll(/(實測|測試|(?<!的)畫面)：\s*`?([\w.-]+`?(?:、`?[\w.-]+`?)*)/g)]
    .flatMap(([, kind, list]) => list.replaceAll('`', '').split('、').map((name) => ({ kind, name })))
  const unknown = proofs.find(({ kind, name }) => !{ 實測: hasMeasure, 測試: hasTest, 畫面: hasScreen }[kind](name))
  if (unknown) return `沒有 ${unknown.name} 這個${{ 實測: '量法', 測試: ' UI 測試', 畫面: ' Apple 的畫面' }[unknown.kind]}`
  const own = /使用者：([^；。，|（]+)/.exec(text)?.[1].trim()
  if (own && !allowedByUser.some((one) => own.startsWith(one))) return `使用者沒有說過「${own}」可以客製化`
  if (own || proofs.length > 0) return
  if (text.includes('從 iOS 推導')) return '從 iOS 推導，沒有實測、測試或畫面'
  if (apple.test(text) || pages.some((page) => names(text, page))) return
  if ([...text.matchAll(/`([a-z][\w-]*)`/g)].some(([, name]) => hasScreen(name))) return
  if (/(?:跟|和|照) ?(?:iOS|系統)[^，。；|]{0,12}(?:一樣|相同)/.test(text)) return '只說跟 iOS 一樣，沒寫是哪一個'
  if (/模擬器量不到：/.test(text)) return '只說模擬器量不到'
  if (new RegExp(pointer).test(text)) return '寫了規則，卻只指到別的規格'
  return '沒有依據'
}

/** What is wrong when it speaks of a device and was looked at on others. */
function wrongDevice(text, context) {
  const proofs = proofsIn(`${text} ${context}`)
  const unseen = proofs.length > 0 ? unseenDevices(text.replace(/`[^`]*`|\[[^\]]*\]\([^)]*\)|「[^」]*」/g, ''), proofs.flatMap(devicesOfProof)) : []
  return unseen.length > 0 && `說的是 ${unseen.join('、')}，${[...new Set(proofs.map(({ what }) => what))].join('、')} 不是在那裡拿的`
}

/** The section before the first title: what the component is. */
const introduction = '開頭'

/** Every rule of a specification: the line, what it says, and what stands above it and holds for it as well. */
function* rulesIn(lines) {
  let section = introduction
  let isCode = false
  let paragraph
  /** The text of the paragraph directly above. */
  let above = ''
  /** The items around the present one, the outermost first. */
  let around = []
  let table
  /** The sentence directly above the present list. */
  let list
  let item
  for (const [index, line] of lines.entries()) {
    if (/^\s*```/.test(line)) isCode = !isCode
    const isItem = !isCode && /^\s*(?:[-*]|\d+\.) /.test(line)
    const goesOn = item && !isCode && /^\s+\S/.test(line) && !isItem
    if (item && !goesOn) {
      yield item
      item = undefined
    }
    if (paragraph && (isCode || !isParagraph(line))) {
      yield paragraph
      paragraph = undefined
    }
    if (isCode || line.startsWith('```')) continue
    if (!isTable(line)) table = undefined
    if (line.startsWith('## ')) section = line.slice(3).trim()
    if (line.startsWith('#')) [above, around, list] = ['', []]
    // 「不用錄「…」：…」 is read by states.mjs.
    if (withoutRules.includes(section) || !line.trim() || line.startsWith('#') || line.startsWith('不用錄「')) continue
    if (goesOn) {
      item.text += ` ${line.trim()}`
    } else if (isItem) {
      const depth = line.search(/\S/)
      around = around.filter((one) => one.depth < depth)
      list ??= lastSentence(above)
      item = { index, section, text: line.trim(), context: [list, ...around.map(({ rule }) => rule.text)].join(' ').trim() }
      around.push({ depth, rule: item })
      above = ''
    } else if (isTable(line)) {
      if (!table) table = { titles: cellsOf(line), above: lastSentence(above), rows: -1 }
      else if (++table.rows > 0 && !api.includes(table.titles[0])) yield { index, section, text: line, context: table.above }
      above = ''
      list = undefined
    } else {
      if (paragraph) paragraph.text += ` ${line}`
      else paragraph = { index, section, text: line, context: '', isText: true }
      above = paragraph.text
      around = []
      list = undefined
    }
  }
  if (item ?? paragraph) yield item ?? paragraph
}
const lastSentence = (text) => text.trim().split(/(?<=。)(?![」）])/).at(-1)
const isParagraph = (line = '') => line.trim() !== '' && !/^(?:[#|]|\s*[-*] |\s*\d+\. |```)/.test(line)

function rulesWithoutBasis({ path, lines }) {
  const pages = pagesIn(lines)
  let before = ''
  return [...rulesIn(lines)].flatMap((rule) => {
    const { index, section, text, context } = rule
    const goesOn = /同上|同一頁/.test(text)
    const around = goesOn ? `${before} ${context}` : context
    before = goesOn ? `${text} ${around}` : `${text} ${context}`
    const wrong = doubt(text, pages) ?? wrongDevice(text, around)
    if (!wrong || (around && !namesNothing(wrong) && !doubt(around, pages))) return []
    if (section === '從 iOS 拿的' && numbersIn(cellsOf(text).at(-1)).length > 0) return []
    if (onlyPoints(text, section)) {
      const place = wrongPlace(text)
      return place ? [{ index, fault: place, text }] : []
    }
    if (!namesNothing(wrong) && isNoRule(rule, basename(path, '.spec.md'))) return []
    return [{ index, fault: wrong, text }]
  })
}
/** A name that does not exist stays wrong, whatever stands above. */
const namesNothing = (wrong) => /^(?:沒有 |使用者沒有說過|說的是 )/.test(wrong)

/** What makes a sentence a rule for whoever builds a screen. */
const demand = /(?<![重主次需必])要(?![不素點])|(?<!要)不要|只(?!剩)|一定|最多|至少|先(?!前)|不可以|不能|不[寫放加改]|應該|必須|才|→|就用|改用/
/** That something is as in iOS or in an app of Apple. */
const likeTheirs = /[跟和][^，。]*(?:一樣|相同|同一種)|照(?:它|「)/
/** The same in what a component is: when to use it and where to put it. */
const placed = /不要|一定|只在|時用|裡用|後用|就用|用在|放在/
const withoutCode = (text) => text.replace(/`[^`]*`/g, '').replace(/「[^」]*」/g, '「」')
/**
 * Lines that somebody has read and that only say how our API is called, although the words below do not show it. A line that
 * changes is judged again. A line about how something looks, behaves, is worded or when to use it does not belong here.
 */
const read = JSON.parse(readFileSync(join(root, 'scripts/ios/basis-read.json'), 'utf8'))

/** How our API is called, what a component is made of, or the line that leads to a table or an example. */
function isNoRule({ section, text, isText }, component) {
  if (!isText && !withCalls.includes(section)) return false
  if (read[component]?.includes(text) || /^!\[[^\]]*\]\([^)]*\)$/.test(text)) return true
  const words = withoutCode(text)
  if (/^[^。]*：\**$/.test(words) && !likeTheirs.test(words) && !(section === introduction ? placed : demand).test(words)) return true
  if (section === introduction) return /層級：|：$/.test(words) && !(placed.test(words) || likeTheirs.test(words))
  if (demand.test(words) || likeTheirs.test(words)) return false
  const parts = isTable(text) ? [text] : text.split(/(?<=。)/)
  // 「它」 and 「元件」 go on about what the sentence before has named.
  return parts.every((part, index) => isOurAPI(part, component) || (index > 0 && !part.includes('`') && /^(?:它|元件|選了|包含)/.test(part.trim())))
}

function callsIn({ path, lines }) {
  const [pages, component] = [pagesIn(lines), basename(path, '.spec.md')]
  return [...rulesIn(lines)].filter((rule) => doubt(rule.text, pages) && isNoRule(rule, component)).map(({ text }) => ({ component, text }))
}

/** The names of our public API: the types, and for each component its cases, parameters and modifiers. */
const ours = { types: new Set(), members: new Map() }
function readAPI(files) {
  for (const { path, lines } of files.filter(({ path }) => /^Sources\/.*(?<!\+Generated)\.swift$/.test(path))) {
    const members = ours.members.get(owner(path)) ?? ours.members.set(owner(path), new Set()).get(owner(path))
    for (const { text } of declarationsIn(lines)) {
      for (const [, name] of text.matchAll(/\b(?:struct|enum|class|protocol|typealias)\s+(\w+)/g)) ours.types.add(name)
      for (const [, name] of text.matchAll(/\b(?:func|var|let|case)\s+(\w+)/g)) members.add(name)
      for (const [, name] of text.matchAll(/(?:\(|,\s*|^\s+)(?:@\w+\s+)?(\w+)(?:\s+\w+)?:\s/g)) members.add(name)
      if (/\bcase\b/.test(text)) for (const [, name] of text.matchAll(/,\s*(\w+)/g)) members.add(name)
    }
  }
}
/** Whether a piece of code in it is ours: `ItemRow(…)`, `.touchTarget()`, or a parameter of this component. */
const isOurAPI = (text, component) => [...text.matchAll(/`([^`]+)`/g)].some(([, code]) => {
  const [, dot, name] = /^(\.?)(\w+)/.exec(code) ?? []
  return [...code.matchAll(/\b[A-Z]\w+/g)].some(([type]) => ours.types.has(type)) || ours.members.get(component)?.has(name)
    || (dot && [...ours.members].some(([place, members]) => place.startsWith('Sources/') && members.has(name)))
})

// 2. The words of the web design system

const ds = join(root, 'node_modules/@qijenchen/design-system/src')
const inDS = (path) => readFileSync(join(ds, path), 'utf8')
const all = (text, pattern) => [...new Set([...text.matchAll(pattern)].map(([, found]) => found))]
/** Whoever changes the design system hears it here, instead of a check that finds nothing. */
function needed(what, list) {
  if (list.length === 0) throw new Error(`The design system no longer says its ${what} where scripts/ios/basis.mjs looks.`)
  return list
}

/** SwiftUI has these names too: https://developer.apple.com/documentation/swiftui/viewbuilder, .../controlsize */
const inSwiftUI = ['content', 'control']
const [places] = needed('places of a row', all(inDS('patterns/element-anatomy/item-anatomy.spec.md'), /^(\[\w+\??\](?: \[\w+\??\]){2,})$/gm))
const slots = all(places, /\[(\w+)/g).filter((name) => !inSwiftUI.includes(name))
const operators = inDS('components/DataTable/filter-operators.ts')
const codes = needed('operators', all(operators, /\b(?:spec|option)\('(\w+)'/g))
const words = needed('words', all(operators, /^ {2}(?:operator|relativeDate)\w+: '([^']+)'/gm)).filter((word) => !systemWords.has(word))
const tokens = needed('tokens', [...new Set(readdirSync(join(ds, 'tokens'), { recursive: true }).filter((file) => file.endsWith('.css'))
  .flatMap((file) => all(inDS(join('tokens', file)), /^\s*--([a-z][\w-]*):/gm)))])
const generated = 'Colors/ColorToken+Generated.swift'
const camel = (name) => name.replace(/-(\w)/g, (_, letter) => letter.toUpperCase())
/** The names of tokens in the way Swift writes them. One word alone is an ordinary word. */
const properties = new Set(tokens.filter((name) => name.includes('-')).map(camel))
/** The approved colours: what the generated file has from the design system. */
const colours = new Set(all(readFileSync(join(root, 'Sources/AppDesignSystem', generated), 'utf8'), /static let (\w+)/g))

const code = `(?:${codes.filter((one) => one.includes('_')).join('|')})`
const short = `(?:${codes.filter((one) => !one.includes('_')).join('|')})`
const slot = `(?:${slots.join('|')})`
const css = new RegExp(`--(?:${tokens.map(escaped).sort((a, b) => b.length - a.length).join('|')})(?![\\w-])`, 'g')

/** The public declarations of a Swift file, with the parameters on the lines below. */
function* declarationsIn(lines) {
  let open = ''
  let depth = 0
  for (const [index, line] of lines.entries()) {
    const text = line.replace(/\/\/.*$/, '')
    if (depth === 0 && /^\S.*\{\s*$/.test(text)) open = /^(?:@.* )?public (extension|enum|protocol)\b/.exec(text)?.[1] ?? ''
    if (/^\}/.test(text)) open = ''
    const isMember = open && /^ {4}(?!private|fileprivate|internal|\})\S/.test(text) && /\b(?:func|var|let|init|case|subscript|struct|enum|class)\b/.test(text)
    if (depth > 0 || isMember || /^\s*(?:@\S+(?:\([^)]*\))? )*public\b/.test(text)) {
      yield { index, text }
      depth = Math.max(0, depth + (text.match(/\(/g)?.length ?? 0) - (text.match(/\)/g)?.length ?? 0))
    }
  }
}

/** A specification without what it says not to use: the column 「不用」 or 「不要」 of a table. */
function withoutAdvice({ path, lines }) {
  if (!isSpec({ path })) return { path, lines }
  let titles
  return { path, lines: lines.map((line) => {
    if (!isTable(line)) titles = undefined
    else titles ??= cellsOf(line)
    if (!titles?.some((title) => advice.includes(title))) return line
    return `|${cellsOf(line).map((cell, column) => advice.includes(titles[column]) ? '' : ` ${cell} `).join('|')}|`
  }) }
}
const advice = ['不用', '不要']

function wordsOfTheWeb(file) {
  const { path, lines } = withoutAdvice(file)
  if (path.endsWith(generated)) return []
  const faults = []
  const find = (index, text, pattern, what) => {
    for (const [found] of text.matchAll(new RegExp(pattern, 'g'))) faults.push({ index, fault: `網頁版 DS 的${what}：${found}`, text: lines[index] })
  }
  if (path.endsWith('.swift')) {
    for (const { index, text } of declarationsIn(lines)) {
      find(index, text.replace(/"[^"]*"/g, '""'), `\\b${slot}(?=\\s*\\w*:)|(?<=\\b(?:func|var|let) )${slot}\\b`, '位置名稱')
      for (const [name] of text.matchAll(/(?<=\b(?:func|var|let|case) )\w+/g)) {
        if (properties.has(name) && !colours.has(name)) faults.push({ index, fault: `網頁版 DS 的 token：${name}`, text })
      }
    }
    for (const [index, line] of lines.entries()) {
      find(index, line, `\\b${code}\\b|"${short}"`, '比較代號')
      find(index, line, `"(?:${words.join('|')})"`, '字')
      find(index, line, css, ' token')
    }
  } else if (path.endsWith('.xcstrings')) {
    for (const [index, line] of lines.entries()) {
      find(index, line, `(?<=^\\s*(?:"value" : )?)"(?:${words.join('|')})"`, '字')
    }
  } else {
    for (const [index, line] of lines.entries()) {
      find(index, line, `(?<![.\\w])${slot}(?!\\w)`, '位置名稱')
      find(index, line, `\\b${code}\\b|\`${short}\``, '比較代號')
      find(index, line, `「(?:${words.filter((word) => word.length > 1).join('|')})」`, '字')
      find(index, line, css, ' token')
    }
  }
  return faults
}

// 3. What may not come back

const gone = [
  [/(?<![\d.])99\+/, '99+'], [/(?<![\d.\w-])9\+(?!\d)/, '9+'], [/(?<=[「"`\s（])\+(?:N|\\\([^)]*\))(?=[」"`\s）])/, '+N'],
  [/顯示更多/], [/小標籤/], [/從 DS 繼承/], [/[跟和] ?DS ?一樣/], [/照 ?DS/],
  [/(?:[wW]idth|minimum|maximum|min|ideal|max)\w*: ?(?:160|360|440)\b|寬[^|。；\d]{0,6}(?:160|360|440)(?!\d)/, '寬度 160、360、440'],
  [/\bToast\b/], [/\bFieldRow\b/], [/\bPeopleLabel\b/], [/\bTokenField\b/], [/\bAvatarGroup\b/],
  [/(?:復原|還原)[^|。；]{0,16}(?<!\d)4 ?秒|(?<!\d)4 ?秒[^|。；]{0,16}(?:復原|還原)/, '復原 4 秒'],
]
const isBack = (file) => withoutAdvice(file).lines.flatMap((text, index) => gone.flatMap(([pattern, name]) => {
  const [found] = pattern.exec(text) ?? []
  return found === undefined ? [] : [{ index, fault: `不能回來的：${name ?? found}`, text }]
}))

// The files

const isSpec = ({ path }) => path.endsWith('.spec.md')
const isOurs = ({ path }) => path.startsWith('Sources/')
const checks = [
  {
    title: '沒有依據的規則', find: rulesWithoutBasis, isFor: isSpec,
    help: '同一列、同一項或表格正上方那一句寫：Apple 那一頁的連結、「實測：」、「測試：」、系統 app 的畫面名稱，或「使用者：」和他決定過的那一樣。沒有就拿掉。',
  },
  {
    title: '網頁版設計系統的字', find: wordsOfTheWeb, isFor: isOurs,
    help: '換成 iOS 的字和名稱。iOS 剛好也用同一個字：加進 SystemWordTests，在 iOS 找到了就不算。',
  },
  {
    // The UI tests tap the words that iOS has.
    title: '拿掉了又出現的', find: isBack, isFor: ({ path }) => !path.startsWith('Catalog/CatalogUITests/'),
    help: '再拿掉一次。',
  },
]
const specifications = new Map()
const owner = (path) => /\/(?:Components|Products)\/([^/]+)\//.exec(path)?.[1] ??
  (path.endsWith('.xcstrings') ? basename(path, '.xcstrings') : relative('.', dirname(path)))
const faultsIn = (files, some = checks) => some.flatMap(({ title, find, isFor }) =>
  files.filter(isFor).flatMap((file) => find(file).map((one) => ({ ...one, title, path: file.path, component: owner(file.path) }))))
const place = ({ path, index }) => `${path}:${index + 1}`

function readFiles() {
  const folders = ['Sources', 'Catalog', 'packaging/template', 'apps/template/src/ios', 'docs', 'governance']
  const files = folders.flatMap((folder) => readdirSync(join(root, folder), { recursive: true }).map((file) => join(folder, file)))
    .filter((path) => /\.(?:swift|xcstrings|spec\.md|examples\.json|flow\.json|tsx?)$|^docs\/ios-|^governance\/overlay\.md$/.test(path))
    .filter((path) => !path.includes('/generated/') && existsSync(join(root, path)))
    .map((path) => ({ path, lines: readFileSync(join(root, path), 'utf8').split('\n') }))
  for (const { path, lines } of files.filter(isSpec)) specifications.set(basename(path, '.spec.md'), lines)
  readAPI(files)
  return files
}

function report(files, wanted) {
  const unknown = wanted.filter((name) => !files.some(({ path }) => owner(path) === name))
  if (unknown.length > 0) throw new Error(`No component or product is called ${unknown.join(', ')}.`)
  const faults = faultsIn(files).filter(({ component }) => wanted.length === 0 || wanted.includes(component))
  const count = (list, key) => {
    const numbers = new Map()
    for (const one of list) numbers.set(one[key], (numbers.get(one[key]) ?? 0) + 1)
    return [...numbers].sort((a, b) => b[1] - a[1]).map(([name, number]) => `${name} ${number}`).join('、')
  }
  for (const { title, help } of checks) {
    const some = faults.filter((one) => one.title === title)
    if (some.length === 0) continue
    console.log(`\n${title}：${some.length} 處\n${help}\n${count(some, 'component')}\n`)
    for (const one of some) console.log(`  ${place(one)}｜${one.fault}｜${one.text.trim().slice(0, 100)}`)
  }
  console.log(`\n一共 ${faults.length} 處${faults.length > 0 ? `：${count(faults, 'component')}` : ''}`)
  const lines = specs(files, wanted).flatMap((file) => callsIn(file))
  const isRead = lines.filter(({ component, text }) => read[component]?.includes(text))
  console.log(`不算規則：${lines.length} 處只說元件怎麼呼叫、由什麼組成，其中 ${isRead.length} 處是讀過才知道的（scripts/ios/basis-read.json）。`)
  const old = Object.entries(read).flatMap(([component, texts]) => texts.filter((text) =>
    (wanted.length === 0 || wanted.includes(component)) && !isRead.some((one) => one.component === component && one.text === text)))
  if (old.length > 0) console.log(`basis-read.json 有 ${old.length} 行已經不在規格裡，或已經有依據，拿掉：\n${old.map((text) => `  ${text.slice(0, 100)}`).join('\n')}`)
  if (isRequired && faults.length > 0) process.exitCode = 1
}
const specs = (files, wanted) => files.filter(isSpec).filter(({ path }) => wanted.length === 0 || wanted.includes(owner(path)))

// The proof that it finds them

/** Every line that is right, and the same line broken. Each has to give exactly its own fault, on its own line. */
function selftest() {
  const files = readFiles()
  specifications.set('Known', ['# Known', '## 規則', '## 參考'])
  ours.types.add('Example')
  ours.members.set('Example', new Set(['title']))
  read.Example = ['- 先寫 `title`，再寫別的。']
  const spec = 'Sources/AppDesignSystem/Components/Example/Example.spec.md'
  const swift = 'Sources/AppDesignSystem/Components/Example/Example.swift'
  const link = '[Lists](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)'
  const known = { measure: readMeasures()[0].id, test: 'testWordsOfItemRow', screen: 'calendar-new', walk: 'system-screens-history', example: recordings[0].name }
  const table = (row, above = '') => [spec, `# Example\n\n## 規則\n\n${above}\n\n| 項目 | 規則 |\n|---|---|\n${row}\n\n## 參考\n\n- ${link}`]
  const isRight = [
    ['a link', table(`| 名稱 | 一行，${link} |`)],
    ['a page of 參考', table('| 名稱 | 一行，見 Lists |')],
    ['a measure', table(`| 名稱 | 離邊 16，實測：${known.measure} |`)],
    ['a test', table(`| 名稱 | 點了打開，測試：${known.test} |`)],
    ['a screen', table(`| 名稱 | 跟「行事曆」一樣（\`${known.screen}\`） |`)],
    ['all of an app', table('| 名稱 | 跟「行事曆」一樣（`system-screens-calendar`） |')],
    ['seen on the device', table('| 左右 | iPad 上寬 326（`system-screens-welcome`） |')],
    ['approved', table('| 顏色 | 藍色，使用者：主色 |')],
    ['a sentence above', table('| 名稱 | 一行 |', `全部照 ${link}：`)],
    ['the row above', table(`| 名稱 | 一行，${link} |\n| 說明 | 同上 |`)],
    ['the item around', [spec, `## 規則\n\n- 名稱照 ${link}：\n  - 一行`]],
    ['a sentence above a list', [spec, `## 規則\n\n全部照 ${link}：\n\n- 一行\n- 兩行`]],
    ['an item that only points', [spec, '## 何時不用\n\n- 選照片 → 見 `Known.spec.md`。登入 → `Known.spec.md`。']],
    ['the name of a component', [spec, '## 何時不用\n\n- 選很多個 → `Known`。\n\n| 情況 | 用 |\n|---|---|\n| 選一個 | `Known` 或 Known |']],
    ['a row that only points', table('| 左右 | 見 Known 規格「規則」 |')],
    ['how to call it', [spec, '## 怎麼用\n\n| 名稱 | `Example(title: "…")` |\n|---|---|\n| 名稱 | `title`：第一行 |\n\n- `Example` 是一列。它有名稱。']],
    ['what it is', [spec, '# Example\n\n一列。層級：**原生**，直接用系統的 `List`。\n\n## 怎麼用\n\n兩種寫法：\n\n![兩種](a.svg)']],
    ['what it is, before its parts', [spec, '# Example\n\n有名稱的一列。兩個元件：\n']],
    ['a line that was read', [spec, '## 怎麼用\n\n- 先寫 `title`，再寫別的。']],
    ['the page of the item above', [spec, `## 無障礙\n\n- 要有名稱，${link}。\n- 說明要讀（同一頁）。`]],
    ['the API', [spec, '## 規則\n\n| 參數 | 是什麼 |\n|---|---|\n| `title` | 名稱 |']],
    ['a word not to use', [spec, '## 參考\n\n| 用 | 不用 |\n|---|---|\n| 顯示較多 | 顯示更多 |']],
    ['a private name', [swift, 'struct Row {\n    let prefix: String\n}']],
    ['a word of iOS', [swift, '    Text("未設定")']],
    ['an approved colour', [`Sources/AppDesignSystem/${generated}`, `    static let ${[...properties].find((name) => colours.has(name))}`]],
  ]
  const isWrong = [
    ['nothing', table('| 名稱 | 一行 |'), 9, '沒有依據'],
    ['only a reason', [spec, '## 規則\n\n| 項目 | 規則 | 理由 |\n|---|---|---|\n| 名稱 | 一行 | 清楚 |'], 5, '沒有依據'],
    ['an item', [spec, '## 何時用\n\n- 只有一件事時\n  用這個'], 3, '沒有依據'],
    ['a type with the name of a page', table('| 名稱 | 放在 Lists 裡 |'), 9, '沒有依據'],
    ['another page', table('| 名稱 | [一行](https://example.com/apple.com/) |'), 9, '沒有依據'],
    ['a measure', table('| 名稱 | 離邊 16，實測：example-nothing |'), 9, '沒有 example-nothing 這個量法'],
    ['one of two measures', table(`| 名稱 | 離邊 16，實測：${known.measure}、example-nothing |`), 9, '沒有 example-nothing 這個量法'],
    ['a test', table('| 名稱 | 點了打開，測試：testNothing |'), 9, '沒有 testNothing 這個 UI 測試'],
    ['a wrong name under a link', table('| 名稱 | 測試：testNothing |', `照 ${link}：`), 9, '沒有 testNothing 這個 UI 測試'],
    ['a screen', table('| 名稱 | 看 `calendar-nothing` |'), 9, '沒有依據'],
    ['a screen of ours', table(`| 名稱 | 看 \`${known.example}\` |`), 9, '沒有依據'],
    ['seen on another device', table(`| 名稱 | iPad 上只有一行（\`${known.walk}\`） |`), 9, `說的是 iPad，${known.walk} 不是在那裡拿的`],
    ['not approved', table('| 名稱 | 粗體，使用者：字重 |'), 9, '使用者沒有說過「字重」可以客製化'],
    ['derived', table(`| 名稱 | 從 iOS 推導：照 ${link} |`), 9, '從 iOS 推導，沒有實測、測試或畫面'],
    ['as iOS', table('| 名稱 | 跟 iOS 一樣 |'), 9, '只說跟 iOS 一樣，沒寫是哪一個'],
    ['a sentence about one case above', table('| 名稱 | 一行 |', `例外只有一個：${link}。別的都一樣：`), 9, '沒有依據'],
    ['the item after the list', [spec, `## 規則\n\n全部照 ${link}：\n\n- 一行\n\n還有：\n\n- 兩行`], 9, '沒有依據'],
    ['a rule that points', table('| 名稱 | 一行，見 `Known.spec.md` |'), 9, '寫了規則，卻只指到別的規格'],
    ['an item with a rule that points', [spec, '## 何時不用\n\n- 換區域用分頁，見 Known 規格。'], 3, '寫了規則，卻只指到別的規格'],
    ['a component without a specification', [spec, '## 何時不用\n\n- 選很多個 → `Nothing`。'], 3, '沒有依據'],
    ['a specification that is not there', table('| 名稱 | 見 `Nothing.spec.md` |'), 9, '沒有 Nothing 這份規格'],
    ['a section that is not there', table('| 名稱 | 見 Known 規格「沒有的」 |'), 9, '沒有 Known 規格的「沒有的」這一段'],
    ['a section without a check', table('| 名稱 | 見 Known 規格「參考」 |'), 9, 'Known 規格的「參考」不在檢查裡'],
    ['a rule in how to use it', [spec, '## 怎麼用\n\n- `title` 最多兩行。'], 3, '沒有依據'],
    ['that it is as in Mail', [spec, '## 怎麼用\n\n- `title` 放第一行，跟「郵件」的一樣。'], 3, '沒有依據'],
    ['a rule without our API', [spec, '## 無障礙\n\n- 圖示不另外讀。'], 3, '沒有依據'],
    ['a rule in a paragraph', [spec, '## 規則\n\n名稱放在\n第一行。'], 3, '沒有依據'],
    ['a rule in what it is', [spec, '# Example\n\n一列，跟「郵件」的一樣。層級：**原生**。'], 3, '沒有依據'],
    ['a rule before the examples', [spec, '## 怎麼用\n\n字級由 iOS 給。別的用：'], 3, '沒有依據'],
    ['a line that has changed since', [spec, '## 怎麼用\n\n- 先寫 `title`，再寫三個。'], 3, '沒有依據'],
    ['a place of a row', [swift, 'public struct Example {\n    public init(\n        prefix: String\n    ) {}\n}'], 3, '網頁版 DS 的位置名稱：prefix'],
    ['a code', [swift, 'enum Kind: String {\n    case set = "is_set"\n}'], 2, '網頁版 DS 的比較代號：is_set'],
    ['a word', [swift, '    word("已指派", in: "Example")'], 1, '網頁版 DS 的字："已指派"'],
    ['a word to translate', ['Sources/AppDesignSystem/Resources/Example.xcstrings', '{\n    "已指派" : {'], 2, '網頁版 DS 的字："已指派"'],
    ['a word in a specification', [spec, '## 參考\n\n- 寫「已指派」'], 3, '網頁版 DS 的字：「已指派」'],
    ['the name of a token', [swift, 'public extension Color {\n    static let layoutSpaceTight = 1\n}'], 2, '網頁版 DS 的 token：layoutSpaceTight'],
    ['a token', [spec, '## 參考\n\n- 跟 `--layout-space-tight` 一樣'], 3, '網頁版 DS 的 token：--layout-space-tight'],
    ...Object.entries({
      '99+': '超過寫「99+」', '9+': '超過寫「9+」', '+N': '還有幾位寫 `+N`', 顯示更多: '按「顯示更多」', 小標籤: '小標籤用 caption', '從 DS 繼承': '從 DS 繼承',
      '跟 DS 一樣': '跟 DS 一樣', '照 DS': '順序照 DS', Toast: '用 `Toast`', FieldRow: '用 `FieldRow`', PeopleLabel: '用 `PeopleLabel`',
      TokenField: '用 `TokenField`', AvatarGroup: '用 `AvatarGroup`', '復原 4 秒': '「復原」留 4 秒',
    }).map(([name, text]) => [name, [spec, `## 參考\n\n${text}`], 3, `不能回來的：${name}`]),
    ...['最寬 440', 'maxWidth: 360', '.frame(width: 160)'].map((text) => [text, [spec, `## 參考\n\n${text}`], 3, '不能回來的：寬度']),
  ]
  const look = ([path, text]) => faultsIn([{ path, lines: text.split('\n') }])
  const problems = []
  for (const [what, file] of isRight) {
    for (const one of look(file)) problems.push(`${what} is right, but: line ${one.index + 1} ${one.fault}`)
  }
  for (const [what, file, line, fault] of isWrong) {
    const found = look(file)
    const isIt = found.length === 1 && found[0].index === line - 1 && found[0].fault.startsWith(fault)
    if (!isIt) problems.push(`${what}: wanted line ${line} ${fault}, found ${found.map((one) => `line ${one.index + 1} ${one.fault}`).join(', ') || 'nothing'}`)
  }
  problems.push(...breakRealRows(files), ...breakQuotations())
  for (const problem of problems) console.log(problem)
  console.log(`${isRight.length} right, ${isWrong.length} broken: ${problems.length === 0 ? 'all as they should be' : `${problems.length} problems`}`)
  if (problems.length > 0) process.exitCode = 1
}

/** A quotation can only differ in signs, spaces and capitals. */
function breakQuotations() {
  const page = 'Don’t cover a list.\nUse a sheet, a menu, or a 44x44 pt button. 選擇「今天」或「昨天」。點一下 \uE000關閉\uE001 離開。'
  const right = ['Use a sheet, a menu', 'don\'t cover a list', 'Use a sheet ⋯ button', 'a 44×44 pt button', '選擇今天', '點一下關閉離開', '點一下離開']
  const wrong = ['Use a sheet, the menu', 'cover list', 'over a list', 'button ⋯ Use a sheet', '選擇明天']
  const url = 'https://developer.apple.com/design/human-interface-guidelines/lists-and-tables'
  const line = `- 「照片」：[Use a menu here](${url})，「更多」。[Lists](${url})「Use a sheet」。Lists：「Use a menu」，不寫「好」。使用者拿「訊息」來比：「Why not a menu here?」「Or a sheet there?」。[Lists](${url})「How it looks here」。`
  const found = [...quotationsIn([line, '', '## How it looks here', '', '## 參考', '', `- [Lists](${url})`])].map((one) => `${one.words} ${one.url === url}`)
  return [
    ...right.filter((one) => !stands(one, page)).map((one) => `「${one}」 stands in the page, but was not found`),
    ...wrong.filter((one) => stands(one, page)).map((one) => `「${one}」 does not stand in the page, but was found`),
    ...found.join() === 'Use a menu here true,Use a sheet true,Use a menu true' ? [] : [`The quotations of a line: ${found.join()}`],
  ]
}

/** The same with the real specifications: the first row that has only this basis, without it. */
function breakRealRows(files) {
  const bases = { link: apple, 實測: /實測：[^；。|]+/, 測試: /測試：[^；。|]+/, 使用者: /使用者：[^；。|]+/ }
  return Object.entries(bases).flatMap(([name, basis]) => {
    for (const { path, lines } of files.filter(isSpec)) {
      const faulty = (some) => rulesWithoutBasis({ path, lines: some }).map(({ index }) => index)
      const before = faulty(lines)
      for (const { index } of rulesIn(lines)) {
        if (before.includes(index) || !basis.test(lines[index])) continue
        const after = faulty(lines.with(index, lines[index].replaceAll(new RegExp(basis, 'g'), '')))
        const more = after.filter((one) => !before.includes(one))
        if (more.length !== 1 || more[0] !== index) continue
        console.log(`Red without its ${name}: ${path}:${index + 1}`)
        return []
      }
    }
    return name === 'link' ? ['No real row turned red without its link'] : []
  })
}

const wanted = process.argv.slice(2).filter((one) => !one.startsWith('--'))
if (process.argv.includes('--selftest')) selftest()
else if (process.argv.includes('--quotes')) await checkQuotes(specs(readFiles(), wanted))
else report(readFiles(), wanted)
