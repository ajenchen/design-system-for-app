#!/usr/bin/env node
// Finds what stands in the library without coming from iOS (governance/overlay.md「誰決定長什麼樣子」):
//
//   1. a rule in a specification without its basis: a row of a table, an item of a list or a paragraph
//   2. an example, or a flow of a product, without the place where iOS does the same job, or a place that nobody can open.
//      Whether the job is really the same is the second question of the reader (reading.mjs)
//   3. something of our own without a basis: a row of 「不是 iOS 給的」, which is also the page 「我們自己做的地方」 of the Storybook, and a line
//      of Swift that chooses what iOS decides (swift-rules.mjs) without a comment that says why
//   4. something of the web design system, or that was taken out, and is there again
//   5. a place where iOS is broken that nobody has looked at in this iOS, that our way does not name, or that nothing would
//      turn red for when Apple has repaired it. Whether it has: `ios:measured` and the UI tests
//
//   node scripts/ios/basis.mjs [component …]     (all, or only these)
//   node scripts/ios/basis.mjs --quotes          compares the quotations of Apple with its pages, and what it writes about iPhone Duo with
//                                                what somebody has read (needs the network)
//   node scripts/ios/basis.mjs --selftest        breaks one row of each kind and fails unless it is found
//
// The basis stands in the row or item itself, in the item that it belongs to, or, for a whole table or list, in the sentence
// directly above it. 「同上」 and 「同一頁」 have that of the row above. What only points to another specification has its basis there. How our
// API is called and what a component is made of are no rules: `isNoRule`. `ios:measured` checks the numbers in 「從 iOS 拿的」.
import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { basename, dirname, join, relative } from 'node:path'
import { exampleName, faultSet, isProof, isRepair } from '../../apps/template/src/ios/graph.ts'
import { allowedByUser, cellsOf, jobHeading, levelIn, numbersIn, readNotNative } from '../../apps/template/src/ios/not-native.ts'
import { codeOf, components, products, recordings } from './definitions.mjs'
import { inCode, nothing, tableIn } from './job-table.mjs'
import { readMeasures } from './measures.mjs'
import { root } from './project.mjs'
import { devicesOfProof, hasMeasure, hasProof, hasScreen, hasTest, proofsIn, unseenDevices } from './proofs.mjs'
import { changedPages, checkQuotes, quotationsIn, stands } from './quotes.mjs'
import { distance, faultsInSwift } from './swift-rules.mjs'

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
  if (unknown) return `沒有 ${unknown.name} 這個${{ 實測: '量法', 測試: '測試', 畫面: ' Apple 的畫面' }[unknown.kind]}`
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

// 2. Where iOS does the same job

/** What the user decided covers only that: „使用者：分類色“ gives no corner. */
const isAbout = (what, item, component, ours = '') => what.endsWith('色') ? /[色紅黃綠藍灰黑白]/.test(item + ours)
  : what.startsWith('標籤') ? component === 'Tag' || item.startsWith('標籤') : !what.startsWith('固定的一排') || item === '到清單的距離'
function decidedForOther({ path, lines }) {
  let section = ''
  return lines.flatMap((text, index) => {
    if (text.startsWith('## ')) section = text.slice(3).trim()
    const what = /使用者：([^；。，）|]+)/.exec(text)?.[1].trim()
    if (!what || !isTable(text) || !['從 iOS 拿的', '不是 iOS 給的'].includes(section)) return []
    const [item, value] = cellsOf(text)
    return isAbout(what, item, basename(path, '.spec.md'), value) ? [] : [{ index, fault: `使用者決定的是${what}，不是「${item}」`, text }]
  })
}

const setOf = (path) => components.find(({ component }) => component === basename(path, '.spec.md'))
const flowsOf = (path) => products.filter(({ file }) => basename(dirname(file)) === basename(path, '.spec.md')).map(({ name }) => name)
/** The table has a row for everything that we show, and every row a place that somebody can open. A component of iOS needs none. */
function jobsWithoutPlace({ path, lines }) {
  const [text, set] = [lines.join('\n'), setOf(path)]
  const examples = set ? set.examples.filter((one) => !isProof(set, one)).map(({ id }) => id) : flowsOf(path)
  const at = (words) => Math.max(0, lines.findIndex((line) => line.includes(words)))
  const isNative = levelIn(text) === '原生'
  if (isNative && !text.includes(`\n## ${jobHeading}\n`)) return []
  const { fault, rows = [] } = tableIn(text)
  const say = (index, what) => ({ index, fault: what, text: lines[index] })
  if (fault) return [say(at(`## ${jobHeading}`), fault)]
  const shown = rows.flatMap((row) => row.examples)
  const canOpen = (place) => /\]\(https:/.test(place) || inCode(place).some((name) => hasScreen(name) || recordings.some((one) => one.name === name))
  return [
    ...(isNative ? [] : examples.filter((id) => !shown.includes(id))).map((id) => say(at(`## ${jobHeading}`), `範例 ${id}：沒有一列說它在做什麼`)),
    ...shown.filter((id) => !examples.includes(id) && !set?.examples.some((one) => one.id === id)).map((id) => say(at(`\`${id}\``), `沒有 ${id} 這個範例`)),
    ...rows.flatMap(({ place, looked }) => {
      if (place.startsWith(nothing)) return looked.split('、').filter((one) => one.trim().length > 1).length < 3 ? [say(at(`| ${place} |`), '沒有找到，就要寫至少三個找過的地方')] : []
      return canOpen(place) ? [] : [say(at(`| ${place} |`), '做同一件事的地方沒有連結，也沒有錄影的名稱')]
    }),
  ]
}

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

// 3. What is ours

const ownTables = ({ path, lines }) => {
  const [{ problems, placeless, unfounded }] = readNotNative([{ name: basename(path, '.spec.md'), text: lines.join('\n') }], components)
  const place = (what) => Math.max(0, lines.findIndex((line) => line.startsWith(`| ${what.split('：')[0]} |`)))
  return [...problems, ...unfounded, ...placeless.map((item) => `${item}：沒寫 iOS 放在哪裡`)].map((fault) => ({ index: place(fault), fault, text: lines[place(fault)] }))
}

/** A sentence of Apple, a page of its apps, a screen or a fault that shows it, or what the user allowed, in the comment above or at the end of the line. */
function hasReason(lines, index) {
  let at = index
  while (/^\s*\/\//.test(lines[at - 1] ?? '')) at -= 1
  const comment = [...lines.slice(at, index), /\s\/\/ .*$/.exec(lines[index])?.[0] ?? ''].join(' ')
  return hasProof(lines, index) || (comment.match(/\b[a-z]+(?:-[a-z]+)+\b/g) ?? []).some((name) => hasScreen(name) || /^iosfaults-/.test(name) && recordings.some((one) => one.name === name))
    || allowedByUser.some((one) => new RegExp(`使用者：${one}\\s*$`).test(comment.trimEnd()))
    || /https:\/\/(?:developer|support|apps)\.apple\.com\//.test(comment) || /[“"「][A-Za-z][^”"」]{15,}[”"」]/.test(comment)
}
/** Of a file with examples only what stands on a page as their code. */
const shown = components.flatMap((set) => set.examples.filter((one) => !isProof(set, one) && set.component !== faultSet)
  .map((one) => codeOf(`${set.component.toLowerCase()}-${one.id}`))).join('\n')
/** Each time that it is recorded the page would differ. */
const realDay = /\bDate\.now\b|(?<![\w.])Date\(\)/
function ownSwift({ path, lines }) {
  const isExample = path.startsWith('Catalog/Catalog/Components/')
  const ofLines = [
    [path.startsWith('Sources/AppDesignSystem/Co') && distance, '距離要有名字，或是不寫數字'], [path.startsWith('Catalog/') && realDay, '範例的日子是錄影的那一天：用 SampleData.today'],
  ].flatMap(([pattern, fault]) => (pattern ? lines.flatMap((line, index) => (pattern.test(line) ? [{ index, fault }] : [])) : []))
  return [...ofLines, ...faultsInSwift([{ file: path, text: lines.join('\n'), ...(isExample && { isShown: (block) => shown.includes(block) }) }], hasReason)]
    .map((one) => ({ ...one, text: lines[one.index] }))
}
/** Pages of iOS alone, the recorder, and the one place that lines up a row for all the others. */
const isTrial = /^Catalog\/Catalog\/Components\/(?:IOSFaults|IOSLayout)\/|^Catalog\/CatalogUITests|^Sources\/SpecRecorder|\/(?:ScrolledPages|Layers|RowStack|RowLayout)\.swift$/

// 4. What may not come back

const gone = [
  [/(?<![\w-])--[a-z]+(?:-[a-z\d]+)+/, 'token'],
  [/(?<![\d.])99\+/, '99+'], [/(?<![\d.\w-])9\+(?!\d)/, '9+'], [/(?<=[「"`\s（])\+(?:N|\\\([^)]*\))(?=[」"`\s）])/, '+N'],
  [/顯示更多/], [/小標籤/], [/從 DS 繼承/], [/[跟和] ?DS ?一樣/], [/照 ?DS/],
  [/(?:[wW]idth|minimum|maximum|min|ideal|max)\w*: ?(?:160|360|440)\b|寬[^|。；\d]{0,6}(?:160|360|440)(?!\d)/, '寬度 160、360、440'],
  [/\bToast\b/], [/\bFieldRow\b/], [/\bPeopleLabel\b/], [/\bTokenField\b/], [/\bAvatarGroup\b/],
  [/(?:復原|還原)[^|。；]{0,16}(?<!\d)4 ?秒|(?<!\d)4 ?秒[^|。；]{0,16}(?:復原|還原)/, '復原 4 秒'],
]
const isBack = (file) => withoutAdvice(file).lines.flatMap((text, index) => gone.flatMap(([pattern, name]) => {
  // The tools have options in the same form.
  const [found] = name === 'token' && !/^(?:Sources|Catalog)\//.test(file.path) ? [] : pattern.exec(text) ?? []
  return found === undefined ? [] : [{ index, fault: `不能回來的：${name ?? found}`, text }]
}))

const fromApp = ({ lines }) => lines.flatMap((text, index) => (/\bapp\.(?:coordinate\(|swipe[A-Z]|frame\b|windows\b)/.test(text) ? [{ index, fault: '從 app 算', text }] : []))

// 5. Where iOS is broken

const iOS = readFileSync(join(root, 'scripts/ios/ios-version'), 'utf8').trim()
const nameOfFault = /iosfaults-[a-z0-9]+(?:-[a-z0-9]+)*/g
const faultNames = new Set(components.filter(({ component }) => component === faultSet).flatMap((set) => set.examples.map(({ id }) => exampleName(faultSet, id))))
const isFaultSet = ({ path }) => basename(path) === `${faultSet}.examples.json`
/** A line of the definition of each fault, with what is wrong with that fault. */
const ofFaults = (wrong) => ({ lines }) => {
  const set = JSON.parse(lines.join('\n'))
  const at = (id) => Math.max(0, lines.findIndex((line) => line.trim().startsWith(`"id": "${id}"`)))
  return wrong(set).map(({ id, fault }) => ({ index: at(id), fault, text: lines[at(id)] }))
}
const faultsOf = ({ examples }) => examples.filter((one) => !isRepair(one))
const seenElsewhere = ofFaults((set) => faultsOf(set).filter(({ seen }) => seen !== iOS).map(({ id, title, seen }) => ({ id, fault: `「${title}」是在 iOS ${seen} 看的，現在是 ${iOS}` })))
/** Each component that does it another way names the fault, in its specification or beside the Swift. */
const unnamed = ofFaults((set) => faultsOf(set).flatMap(({ id, usedBy, still }) => [
  ...usedBy.filter((name) => !named.get(name)?.has(exampleName(faultSet, id))).map((name) => ({ id, fault: `${name} 的規格和程式都沒有寫 ${exampleName(faultSet, id)}` })),
  ...(still?.what || hasTest(still ?? '') ? [] : [{ id, fault: still ? `沒有 ${still} 這個測試` : '沒有 still：iOS 修好了，也沒有東西會紅' }]),
]))
/**
 * What the user decided is about faults that are there. What a specification says instead stands in the row with the fault.
 * He keeps our way where it fits what Apple writes, so its sentence stands there too. Whether Apple says it: `--quotes`.
 */
const quotesApple = ({ apple }) => /\]\(https:[^「」]+\)「/.test(apple)
const wrongDecisions = ofFaults(({ examples, decided = [] }) => decided.flatMap(({ for: ids, words, date, spec }) => ids.flatMap((id) => {
  const fault = examples.find((one) => one.id === id)
  if (!fault) return [{ id, fault: `使用者決定的是 ${id}，沒有這一個` }]
  if (words && !quotesApple(fault)) return [{ id, fault: '使用者說符合 iOS 定義才保留，沒有寫 Apple 的原句（apple）' }]
  const isSaid = spec ? specifications.get(spec)?.some((line) => line.includes(exampleName(faultSet, id)) && /使用者 \d{4}-\d\d-\d\d：「/.test(line)) : words && date
  return isSaid ? [] : [{ id, fault: spec ? `${spec} 規格那一列沒有使用者的話和日期` : '沒有使用者的話或日期' }]
})))
/** Only the user decides that we leave the way of iOS: governance/overlay.md. What Apple writes is no decision. */
const undecided = ofFaults((set) => faultsOf(set).filter((fault) => !set.decided?.some(({ for: ids }) => ids.includes(fault.id)))
  .map(({ id }) => ({ id, fault: '沒有使用者的決定（decided）：要不要改由使用者決定' })))
const named = new Map()
const goneFaults = ({ lines }) => lines.flatMap((text, index) => (text.match(nameOfFault) ?? []).filter((name) => !faultNames.has(name)).map((name) => ({ index, fault: `沒有 ${name} 這一頁`, text })))

// The files

const isSpec = ({ path }) => path.endsWith('.spec.md')
const ofOurs = (file) => (isSpec(file) ? ownTables(file) : ownSwift(file))
const checks = [
  {
    title: '沒有依據的規則', find: (file) => [...rulesWithoutBasis(file), ...decidedForOther(file)], isFor: isSpec,
    help: '同一列、同一項或表格正上方那一句寫：Apple 那一頁的連結、「實測：」、「測試：」、系統 app 的畫面名稱，或「使用者：」和他決定過的那一樣。沒有就拿掉。',
  },
  {
    title: '沒有說 iOS 哪裡做同一件事的', find: jobsWithoutPlace, isFor: (file) => isSpec(file) && Boolean(setOf(file.path) || flowsOf(file.path).length),
    help: '「在 iOS 哪裡做同一件事」那張表，每個範例和流程一列，寫是哪個 app 的哪個畫面，加上連結或錄影的名稱。真的沒有就寫「沒有找到」和找過的三個地方。',
  },
  {
    title: '我們自己的，沒有依據', find: ofOurs,
    isFor: (file) => isSpec(file) ? /\/Components\//.test(file.path) : file.path.endsWith('.swift') && !isTrial.test(file.path),
    help: '改用 iOS 或元件庫的。真的要這樣：表格寫 docs/ios-component.md「依據怎麼寫」的一種；程式在上面的註解寫 Apple 的一句話或網址、iosfaults-…、iOS 自己這樣做的畫面，或「使用者：」和他決定過的。',
  },
  {
    // The UI tests tap the words that iOS has.
    title: '拿掉了又出現的', find: isBack, isFor: ({ path }) => !path.startsWith('Catalog/CatalogUITests/') && !path.endsWith('+Generated.swift'),
    help: '再拿掉一次。',
  },
  {
    // `ExampleTests.swift` does so only on an iPhone, and a change in it records every example again.
    title: '測試從 app 算的', find: fromApp, isFor: ({ path }) => /^Catalog\/CatalogUITests\/(?!ExampleTests)/.test(path),
    help: '寫 `app.window`。打開的 iPhone Duo 上，app 自己的 frame 還是直的：手指到別的地方，測試什麼都沒碰到也會過。',
  },
  {
    title: 'iOS 換了，壞掉的地方還沒有再看過的', find: seenElsewhere, isFor: isFaultSet,
    help: `打開 Storybook「iOS 壞掉的地方」的那一個，看「iOS 本來的樣子」在 iOS ${iOS} 上還壞不壞。還是壞的：seen 改成 ${iOS}。好了：拿掉我們的做法、這一頁和規格那一列。`,
  },
  {
    title: '我們跟 iOS 不一樣，卻沒有說是 iOS 哪裡壞掉的', find: (file) => [...unnamed(file), ...wrongDecisions(file), ...undecided(file)], isFor: isFaultSet,
    help: '用了別的做法的元件，規格那一列或程式旁邊寫 iosfaults-…；沒有用，就從 usedBy 拿掉。still 怎麼寫：apps/template/src/ios/graph.ts 的 `Fault`。',
  },
  {
    title: '寫著 iOS 壞掉，已經沒有那一頁的', find: goneFaults, isFor: ({ path }) => path.startsWith('Sources/'),
    help: 'iOS 修好了才會沒有那一頁：我們的做法也拿掉。只是改了名字，就改過來。',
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
  for (const { path, lines } of files.filter(({ path }) => path.startsWith('Sources/'))) {
    for (const name of lines.join('\n').match(nameOfFault) ?? []) named.set(owner(path), (named.get(owner(path)) ?? new Set()).add(name))
  }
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
const isWanted = (wanted) => ({ path }) => wanted.length === 0 || wanted.includes(owner(path))
const specs = (files, wanted) => files.filter(isSpec).filter(isWanted(wanted))
/** What Apple writes about each fault, on the lines where it stands. */
const sentencesOf = ({ lines, ...file }) => ({
  ...file, lines: lines.map((line) => /^\s*"apple": /.test(line) ? JSON.parse(`{${line.trim().replace(/,$/, '')}}`).apple : ''),
})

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
  const uiTest = 'Catalog/CatalogUITests/RowsTests.swift'
  const link = '[Lists](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)'
  const known = { measure: readMeasures()[0].id, test: 'testWordsOfItemRow', screen: 'calendar-new', walk: 'system-screens-history', example: recordings[0].name }
  const page = (code) => `struct Page: View { var body: some View { ${code} } }`
  const day = 'struct Day: View { let isChosen: Bool; var body: some View { Text("一").bold(isChosen) } }'
  const table = (row, above = '') => [spec, `# Example\n\n## 規則\n\n${above}\n\n| 項目 | 規則 |\n|---|---|\n${row}\n\n## 參考\n\n- ${link}`]
  const isRight = [
    ['number keys that go when somebody scrolls', [swift, 'struct Page: View { var body: some View { Form { NumberFieldRow("名額", value: $seats) }.scrollDismissesKeyboard(.immediately) } }']],
    ['a row with number keys, whose page is elsewhere', [swift, 'struct Row: View { var body: some View { NumberFieldRow("名額", value: $seats) } }']],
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
    ...['HStack { Text("名稱") }', `// As the dots of iOS: \`${known.measure}\`.\nHStack(alignment: .top) { Text("名稱") }`, '// 使用者：狀態色\nNotice().listRowBackground(Color.yellow)', 'Button("借") {}\n    .buttonStyle(.glassProminent)',
      'struct Hill {\n    var body: some View { Ellipse().offset(y: 3) }\n}', '// The HIG: "Use a small size where the space is tight and limited."\nBadge().controlSize(.small)', 'Text("可借").foregroundStyle(dark ? .white : .black)'].map((code) => [code, [swift, code]]),
    ...['List {}.columnMargins().safeAreaBar(edge: .bottom) { field }', 'ScrollView {}.safeAreaBar(edge: .bottom) { field }', 'List {}.toolbar { ToolbarItem(placement: .bottomBar) { Text("剛剛更新") } }',
      'List {}.searchable(text: $query).toolbar { DefaultToolbarItem(kind: .search, placement: .bottomBar)\nToolbarItem(placement: .bottomBar) { plus } }', 'Button("借用", systemImage: "plus") {}', 'Button { borrow() } label: { Image(systemName: "plus") }.accessibilityLabel("借用")',
      'Button { borrow() } label: { HStack { Image(systemName: "plus"); Text("借用") } }', 'Button("鏡頭") {}.accessibilityAddTraits(isOn ? .isSelected : [])\nImage(systemName: isOn ? "checkmark.circle.fill" : "circle")', 'image.resizable().scaledToFill().accessibilityIgnoresInvertColors()\nImage(systemName: "drop").resizable().scaledToFit()',
      'List { Button("地點", systemImage: "mappin") {}.popoverTip(tip) }.toolbar { Button {} label: { Image(systemName: "mappin") }.accessibilityLabel("地點").popoverTip(tip) }'].map((code) => [code, [swift, page(code)]]),
    ['a button says that what is in it is chosen', [swift, `${day}\n${page('Button {} label: { HStack { Day(isChosen: isOn) } }.accessibilityAddTraits(isOn ? .isSelected : [])')}`]],
    ['a finger that counts from the window', [uiTest, 'app.window.swipeUp()\nlet edge = app.window.frame.width']],
    ['a word not to use', [spec, '## 參考\n\n| 用 | 不用 |\n|---|---|\n| 顯示較多 | 顯示更多 |']],
  ]
  const isWrong = [
    ['nothing', table('| 名稱 | 一行 |'), 9, '沒有依據'],
    ['only a reason', [spec, '## 規則\n\n| 項目 | 規則 | 理由 |\n|---|---|---|\n| 名稱 | 一行 | 清楚 |'], 5, '沒有依據'],
    ['an item', [spec, '## 何時用\n\n- 只有一件事時\n  用這個'], 3, '沒有依據'],
    ['a type with the name of a page', table('| 名稱 | 放在 Lists 裡 |'), 9, '沒有依據'],
    ['another page', table('| 名稱 | [一行](https://example.com/apple.com/) |'), 9, '沒有依據'],
    ['a measure', table('| 名稱 | 離邊 16，實測：example-nothing |'), 9, '沒有 example-nothing 這個量法'],
    ['one of two measures', table(`| 名稱 | 離邊 16，實測：${known.measure}、example-nothing |`), 9, '沒有 example-nothing 這個量法'],
    ['a test', table('| 名稱 | 點了打開，測試：testNothing |'), 9, '沒有 testNothing 這個測試'],
    ['a wrong name under a link', table('| 名稱 | 測試：testNothing |', `照 ${link}：`), 9, '沒有 testNothing 這個測試'],
    ['a screen', table('| 名稱 | 看 `calendar-nothing` |'), 9, '沒有依據'],
    ['a screen of ours', table(`| 名稱 | 看 \`${known.example}\` |`), 9, '沒有依據'],
    ['seen on another device', table(`| 名稱 | iPad 上只有一行（\`${known.walk}\`） |`), 9, `說的是 iPad，${known.walk} 不是在那裡拿的`],
    ['not approved', table('| 名稱 | 粗體，使用者：字重 |'), 9, '使用者沒有說過「字重」可以客製化'],
    ['decided for something else', [spec, '## 不是 iOS 給的\n\n| 圓角 | 4 | 沒有 | 清楚 | 使用者：分類色 |'], 3, '使用者決定的是分類色，不是「圓角」'],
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
    ['a token', [spec, '## 參考\n\n- 跟 `--layout-space-tight` 一樣'], 3, '不能回來的：token'],
    ['99+', [spec, '## 參考\n\n超過寫「99+」'], 3, '不能回來的：99+'],
    ['a width of the web', [spec, '## 參考\n\nmaxWidth: 360'], 3, '不能回來的：寬度'],
    ...[
      ['Text("可借").frame(height: 60)', '高度'], ['Text("可借").font(.system(size: 13))', '大小寫死了'], ['HStack(alignment: .top) { Text("提醒") }', '自己對齊'], ['Card()\n    .background(Color(.systemGray6))', '底色'],
      ['Notice().listRowBackground(Color.yellow)', '底色'], ['List {}.listStyle(.plain)', '清單的樣子'], ['Text("可借").foregroundStyle(.black)', '顏色寫死了'], ['Image(systemName: "chevron.right")', '從右到左'], ['Image(systemName: "arrowshape.turn.up.left")', '從右到左'],
      ['// It looks better.\nBadge().controlSize(.small)', '控制項'], ['if UIDevice.current.userInterfaceIdiom == .pad {}', '照裝置'], ['VStack(spacing: 12) {}', '距離要有名字'],
      ['struct Page: View { var body: some View { Form { NumberFieldRow("名額", value: $seats) } } }', '數字鍵盤沒有收起來的鍵'],
      [page('List {}.safeAreaBar(edge: .bottom) { field }'), '卡片會太靠邊'], [page('Form {}.safeAreaBar(edge: .bottom) { field }'), '卡片會太靠邊'], [page('List {}.toolbar { ToolbarItem(placement: .bottomBar) { plus } }'), '底部單獨一顆'],
      [page('List {}.searchable(text: $query).toolbar { ToolbarSpacer(.flexible, placement: .bottomBar); ToolbarItem(placement: .bottomBar) { plus } }'), '底部有按鈕時，iPhone 的搜尋'],
      ...['Button { borrow() } label: { Image(systemName: "plus") }', 'Button(action: borrow) { ZStack { Circle(); Image(systemName: "plus") } }.padding()', 'Button("", systemImage: "plus") {}', 'Menu { Button("借用") {} } label: { Image(systemName: "plus") }'].map((code) => [page(code), '只有圖的按鈕']),
      ...['image.resizable().scaledToFill()', 'Image("poster").resizable()'].map((code) => [page(code), '反轉顏色時']),
      ...['Button("地點", systemImage: "mappin") {}.popoverTip(tip)', 'Button {} label: { Label { Text("地點") } icon: { Image(systemName: "mappin").popoverTip(tip) } }'].map((code) => [page(`List {}.toolbar { ToolbarItem { ${code} } }`), '標題列上這樣寫，提示不會出現']),
      ...['.swipeActions { Button("移除", role: .destructive) {} }', '.swipeActions(edge: .leading) { QueueButton() }', '.onDelete { remove($0) }'].map((code) => [page(`List { row${code} }`), '只有滑得到']),
      [page('Button { } label: { Label("鏡頭", systemImage: isOn ? "checkmark.circle.fill" : "circle") }'), '看得到有沒有選'], ['struct Row: View { let isChosen: Bool; var body: some View { Text("鏡頭").bold(isChosen) } }', '看得到有沒有選'],
      [`${page('Button {} label: { Day(isChosen: isOn) }; Button("鏡頭") {}.accessibilityAddTraits(isOn ? .isSelected : [])')}\n${day}`, '看得到有沒有選'],
    ].map(([code, fault]) => [code, [swift, code], code.split('\n').length, fault]),
    ...['news.app.swipeUp()', 'app.coordinate(withNormalizedOffset: .zero).tap()', 'let edge = app.frame.width'].map((code) => [code, [uiTest, code], 1, '從 app 算']),
  ]
  // The examples of a specification have no table of their own.
  const look = ([path, text]) => faultsIn([{ path, lines: text.split('\n') }], checks.filter(({ find }) => path === swift || find !== ofOurs))
  const problems = []
  for (const [what, file] of isRight) {
    for (const one of look(file)) problems.push(`${what} is right, but: line ${one.index + 1} ${one.fault}`)
  }
  for (const [what, file, line, fault] of isWrong) {
    const found = look(file)
    const isIt = found.length === 1 && found[0].index === line - 1 && found[0].fault.startsWith(fault)
    if (!isIt) problems.push(`${what}: wanted line ${line} ${fault}, found ${found.map((one) => `line ${one.index + 1} ${one.fault}`).join(', ') || 'nothing'}`)
  }
  problems.push(...breakRealRows(files), ...breakJobs(files), ...breakOwn(files), ...breakFaults(files), ...breakQuotations())
  for (const problem of problems) console.log(problem)
  console.log(`${isRight.length} right, ${isWrong.length} broken: ${problems.length === 0 ? 'all as they should be' : `${problems.length} problems`}`)
  if (problems.length > 0) process.exitCode = 1
}

/** The table of Tag without a row, without a link, and with too few places that were looked at. */
function breakJobs(files) {
  const { path, lines } = files.find((file) => isSpec(file) && owner(file.path) === 'Tag')
  const count = (change) => jobsWithoutPlace({ path, lines: change(lines.join('\n')).split('\n') }).length
  const place = tableIn(lines.join('\n')).rows[0].place
  const cases = [[(text) => text, 0], [(text) => text.replace(/\| `neutral` \|.*\n/, ''), 1], [(text) => text.replace(place, 'App Store Connect 的版本清單'), 1],
    [(text) => text.replace(/\| `neutral` \|.*\n/, `| \`neutral\` | 看狀態 | ${nothing} | — | 「訊息」、「檔案」 |\n`), 1], [(text) => text.replace(`## ${jobHeading}`, '## 別的'), 1]]
  return cases.flatMap(([change, wanted], index) => (count(change) === wanted ? [] : [`The table of the jobs, ${index}: ${count(change)} instead of ${wanted}`]))
}

/** The table of what is ours, with a reason that counts for nothing, without its place, and gone. */
function breakOwn(files) {
  const { path, lines } = files.find((file) => isSpec(file) && owner(file.path) === 'Tag')
  const count = (change) => ownTables({ path, lines: change(lines.join('\n')).split('\n') }).length
  const cases = [[(text) => text, 0], [(text) => text.replace('| 使用者：分類色 |', '| 比較好看 |'), 1], [(text) => text.replace('使用者：分類色 |', '使用者：字重 |'), 1], [(text) => text.replace('## 不是 iOS 給的', '## 別的'), 1]]
  return cases.flatMap(([change, wanted], index) => (count(change) === wanted ? [] : [`The table of what is ours, ${index}: ${count(change)} instead of ${wanted}`]))
}

/** The first fault, after another iOS has come, without the name in its specification, without anything that turns red, decided without the words, and not decided. */
function breakFaults(files) {
  const { path, lines } = files.find(isFaultSet)
  const wrong = (change) => {
    const set = JSON.parse(lines.join('\n'))
    change(set.examples.find(({ seen }) => seen), set)
    return faultsIn([{ path, lines: JSON.stringify(set, undefined, 2).split('\n') }])
  }
  const undo = (one, set) => { for (const each of set.decided) each.for = each.for.filter((id) => id !== one.id) }
  const cases = [[() => {}, 0], [undo, 1], [(one) => { one.seen = '27.2' }, 1], [(one) => { one.usedBy.push('Tag') }, 1], [(one) => { delete one.still }, 1], [(one) => { one.still = 'testNothing' }, 1],
    [(_, set) => { set.decided.push({ for: ['nothing'], words: '好', date: '2027-01-02' }) }, 1], [(one, set) => { set.decided.push({ for: [one.id], words: '好' }) }, 1], [(one, set) => { set.decided.push({ for: [one.id], spec: 'Tag' }) }, 1], [(one) => { one.apple = 'Apple 有寫' }, 1]]
  const line = '| 名稱 | iosfaults-nothing、iosfaults-field-name |'
  return [
    ...cases.flatMap(([change, wanted], index) => (wrong(change).length === wanted ? [] : [`The places where iOS is broken, ${index}: ${wrong(change).length} instead of ${wanted}`])),
    ...goneFaults({ lines: [line] }).length === 1 ? [] : ['A fault that is gone was not found in a specification'],
  ]
}

/** A quotation can only differ in signs, spaces and capitals. */
function breakQuotations() {
  const page = 'Don’t cover a list.\nUse a sheet, a menu, or a 44x44 pt button. 選擇「今天」或「昨天」。點一下 \uE000關閉\uE001 離開。'
  const right = ['Use a sheet, a menu', 'don\'t cover a list', 'Use a sheet ⋯ button', 'a 44×44 pt button', '選擇今天', '點一下關閉離開', '點一下離開']
  const wrong = ['Use a sheet, the menu', 'cover list', 'over a list', 'button ⋯ Use a sheet', '選擇明天']
  const url = 'https://developer.apple.com/design/human-interface-guidelines/lists-and-tables'
  const line = `- 「照片」：[Use a menu here](${url})，「更多」。[Lists](${url})「Use a sheet」。Lists：「Use a menu」，不寫「好」。使用者拿「訊息」來比：「Why not a menu here?」「Or a sheet there?」。[Lists](${url})「How it looks here」。A screen（\`gone-link\`）：「This link is gone」「Ask for another one」。It says「No server or network」at its end（\`news-end\`）。「Every sentence is looked at」。`
  const found = [...quotationsIn([line, '', '## How it looks here', '', '## 參考', '', `- [Lists](${url})`])].map((one) => `${one.words} ${one.url === url}`)
  const lines = [...'abcdefghijkl'].map((one) => `${one} is a rule that has more than six words.`)
  const changes = (...some) => changedPages(() => some.join('\n'), { page: [['290685098e', lines[0], 'look']] }).length
  return [
    ...changes(...lines) === 11 && changes(...lines.slice(1)) === 12 && changes() === 1 ? [] : [`The paragraphs of a page: ${changes(...lines)}, ${changes(...lines.slice(1))}, ${changes()}`],
    ...right.filter((one) => !stands(one, page)).map((one) => `「${one}」 stands in the page, but was not found`),
    ...wrong.filter((one) => stands(one, page)).map((one) => `「${one}」 does not stand in the page, but was found`),
    ...found.join() === 'Use a menu here true,Use a sheet true,Use a menu true,Every sentence is looked at true' ? [] : [`The quotations of a line: ${found.join()}`],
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
else if (process.argv.includes('--quotes')) {
  const files = readFiles()
  await checkQuotes([...specs(files, wanted), ...files.filter(isFaultSet).filter(isWanted(wanted)).map(sentencesOf)])
}
else report(readFiles(), wanted)
