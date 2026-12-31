#!/usr/bin/env node
// Is each part taken from the place where iOS does the same job? The other checks compare how something looks, so a part
// that is copied exactly, but from a place with another job, is right for them: the row of a file in transfer had the × of a
// photo in the field of Messages and the ! of a message that did not arrive, although the downloads of Safari do this job.
//
// The table 「在 iOS 哪裡做同一件事」 of a specification says it for every example, before anything is taken: what somebody
// does there, where iOS has the same, what comes from there, and where else somebody looked. A component that iOS has needs
// it only for what it takes from an app or a screen. The specification of a product has the same table for its flows, and
// says there in words what comes from the place. What this finds:
//   - a component with something of our own without the table, or an example without a row; a product without either;
//   - a place without its app, or without a link or a recorded screen that shows it;
//   - 「沒有找到」 with fewer than three places that were looked at;
//   - a row of 「從 iOS 拿的」 or 「不是 iOS 給的」 that rests on an app or a screen, and is in no row of the table, or in one
//     whose place is another. 「那裡沒有：…」 in the row says why it is from elsewhere, and 「使用者：…」 that the user decided
//     it, which can only be one of the things that governance/overlay.md names;
//   - a place that does the same job, from which nothing was taken.
//
// Whether the job is really the same is a judgement: the second question of the reader (reading.mjs).
//
//   node scripts/ios/same-job.mjs [component …]
//   node scripts/ios/same-job.mjs --selftest        two faults that really happened, and each rule broken once
import assert from 'node:assert/strict'
import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { basename, dirname, join } from 'node:path'
import { isProof } from '../../apps/template/src/ios/graph.ts'
import { allowedByUser, isFromApple, jobHeading as title, readNotNative } from '../../apps/template/src/ios/not-native.ts'
import { components, products, recordings } from './definitions.mjs'
import { appsAnywhere, appsInBrackets, columns, inCode, nothing, tableIn } from './job-table.mjs'
import { root, specs } from './project.mjs'
import { hasScreen } from './proofs.mjs'

const elsewhere = /那裡沒有：\s*[^\s|]/

// What a text names

const appName = new RegExp(`「(${appsInBrackets.join('|')})」|(${appsAnywhere.join('|')})`, 'g')
const withoutLinks = (text) => text.replace(/\[((?:[^\]]|\](?!\())*)\]\((?:[^()]|\([^)]*\))*\)/g, '$1')
/** A picture in the App Store shows another app. */
const appsIn = (text) => [...withoutLinks(text).replace(/App Store 的(?:第\d+張)?圖/g, '').matchAll(appName)].map(([, one, other]) => one ?? other)
/** Screens of Apple's apps, and our recordings of what iOS draws alone. */
const isScreen = (name) => /^[a-z][a-z0-9]*(-[\w]+)+$/.test(name) && (hasScreen(name) || recordings.some((one) => one.name === name))
const screensIn = (text) => inCode(text).filter(isScreen).map((name) => name.replace(/^system-screens-/, ''))
const pagesIn = (text) => [...text.matchAll(/\]\((https:\/\/(?!developer\.apple\.com)[^)#?]+)/g)].map(([, address]) => address.replace(/\/$/, ''))
const typesIn = (text) => inCode(text).filter((code) => /^[@.]?[A-Za-z]\w*(?:[.(].*)?$/.test(code) && !isScreen(code)).map((code) => /[@.]?\w+/.exec(code)[0].replace(/^[@.]/, ''))
const namesIn = (text) => ({ apps: [...new Set(appsIn(text))], fine: [...new Set([...screensIn(text), ...pagesIn(text)])], types: [...new Set(typesIn(text))] })
/** 「搜尋欄裡的條件」, 「五個 app 的第一頁」: a place without a name. The words of the table and of the row have to be the same. */
const firstWords = (text) => /^[^：；，。（]*/.exec(withoutLinks(text))[0].trim()

const isShared = (some, others) => some.some((one) => others.includes(one))
function isFrom(source, place) {
  const [here, there] = [namesIn(source), namesIn(place)]
  if (isShared(here.apps, there.apps) || isShared(here.fine, there.fine)) return true
  if (here.apps.length > 0) return false
  return isShared(here.types, there.types) || withoutLinks(source).split(/[：；，。（]/).some((words) => words.trim().length > 3 && place.includes(words.trim()))
}

/** What the user decided about an item: `undefined` for nothing, or why the word does not cover it. */
function decidedByUser(component, item, text) {
  const [, what] = /使用者：([^；。，）|]+)/.exec(text) ?? []
  if (!what) return undefined
  if (!allowedByUser.includes(what)) return `使用者沒有決定過「${what}」，只有${allowedByUser.join('、')}`
  const isAboutIt = what.endsWith('色') ? item.includes('色')
    : what.startsWith('標籤') ? component === 'Tag' || item.startsWith('標籤')
      : !what.startsWith('固定的一排') || item === '到清單的距離'
  return isAboutIt ? '' : `使用者決定的是${what}，不是「${item}」`
}

// What a specification says

/**
 * What of a component comes from somewhere in iOS: `needsRow` when that is an app or a screen and no rule or API of Apple.
 * `said` is everything that a basis says, also where Apple's app does it otherwise and why.
 */
function partsOf({ name, taken, decisions }) {
  let before = ''
  const parts = taken.map(({ item, source }) => {
    const full = /^同一/.test(source) ? `${before}；${source}` : source
    before = full
    const { apps, fine, types } = namesIn(full)
    const isOfSystem = types.length > 0 || /developer\.apple\.com|iOS 自己的字|^系統/.test(full)
    const decided = decidedByUser(name, item, source)
    return { item, source: full, said: full, needsRow: apps.length + fine.length > 0 || !isOfSystem, isElsewhere: elsewhere.test(source) || decided === '', decided }
  })
  return parts.concat(decisions.map(({ item, basis, source, why, proofs }) => {
    const places = proofs.filter(({ kind, what }) => kind === '位置' && !/^跟.+?不一樣/.test(what)).map(({ what }) => what)
    const text = [...basis === '從 iOS 推導' ? [source.replace(/^[^：]*：/, '')] : [], ...places].join('；')
    return {
      item, source: text, said: [source, ...proofs.map(({ what }) => what)].join('；'),
      needsRow: appsIn(text).length + inCode(text).filter(hasScreen).length > 0, isElsewhere: basis === '使用者' || elsewhere.test(`${source} ${why}`),
    }
  }))
}

const isNamed = ({ source }) => namesIn(source).apps.length + namesIn(source).fine.length > 0

/** What a product takes stands in its table alone. */
const partsInRows = (rows) => rows.flatMap(({ parts }) => parts.map((item) => ({
  item, source: item, said: item, needsRow: appsIn(item).length > 0, isTaken: appsIn(item).length === 0, isElsewhere: elsewhere.test(item),
})))

/** `examples` need a row. `proofs` need none, but what somebody does there may still be said of them. */
function judge({ name, level, text, taken, decisions }, { examples, proofs = [] }) {
  const { fault, rows } = tableIn(text)
  const isNative = level === '原生'
  const parts = level === undefined ? partsInRows(rows ?? [])
    : partsOf({ name, taken, decisions }).map((part) => ({ ...part, needsRow: part.needsRow && (!isNative || isNamed(part)) }))
  if (fault) return { faults: isNative && !parts.some(({ needsRow }) => needsRow) ? [] : [fault] }
  const faults = []
  const known = new Map(parts.map((part) => [part.item, part]))
  for (const { item, decided } of parts) if (decided) faults.push(`「${item}」：${decided}`)
  const isShown = new Set(rows.flatMap((row) => row.examples))
  for (const id of isNative ? [] : examples.filter((one) => !isShown.has(one))) faults.push(`範例 ${id}：沒有一列說它在做什麼`)
  for (const id of isShown) if (!examples.includes(id) && !proofs.includes(id)) faults.push(`沒有 ${id} 這個範例`)

  for (const [index, row] of rows.entries()) {
    const isFound = !row.place.startsWith(nothing)
    const where = `第 ${index + 1} 列（${row.examples.join('、')}）`
    const report = (what) => faults.push(`${where}：${what}`)
    if (row.examples.length === 0) report('沒寫是哪個範例')
    if (row.job.length < 4) report('沒寫這裡的人在做什麼')
    if (isFound) {
      const { apps, fine, types } = namesIn(row.place)
      if (apps.length + fine.length + types.length === 0) report('沒寫是 iOS 的哪個 app 或哪個畫面')
      else if (fine.length === 0 && !isFromApple(row.place)) report(`${firstWords(row.place)}：沒有連結，也沒有錄影的名稱`)
    } else if (row.looked.split('、').filter((one) => one.trim().length > 1).length < 3) report('沒有找到，就要寫至少三個找過的地方')
    const strange = new Map()
    let isTaken = false
    for (const item of row.parts) {
      const part = known.get(item)
      if (!part && typesIn(item).length === 0) report(`「從 iOS 拿的」和「不是 iOS 給的」都沒有「${item}」這一列`)
      if (!part || part.isTaken || part.isElsewhere || isFrom(part.said, row.place)) isTaken = true
      else if (part.needsRow && isFound) {
        const from = namesIn(part.source).apps.map((app) => `「${app}」`).join('、') || firstWords(part.source) || '沒寫的地方'
        strange.set(from, [...strange.get(from) ?? [], item])
      }
    }
    if (isFound && !isTaken && strange.size === 0) report(`${firstWords(row.place)}做同一件事，卻沒有從那裡拿任何東西`)
    for (const [from, items] of strange) report(`做同一件事的是${firstWords(row.place)}，這些卻是從${from}拿的：${items.join('；')}`)
  }
  const listed = new Set(rows.flatMap((row) => row.parts))
  const loose = parts.filter(({ item, needsRow, isElsewhere }) => needsRow && !isElsewhere && !listed.has(item)).map(({ item }) => item)
  if (loose.length > 0) faults.push(`沒有一列說是為了做哪件事拿的：${loose.join('；')}`)
  return { faults }
}

// The components of the library

const files = () => readdirSync(specs, { recursive: true }).filter((file) => file.endsWith('.spec.md'))
  .map((file) => ({ name: basename(file, '.spec.md'), text: readFileSync(join(specs, file), 'utf8') }))
const examplesOf = (name) => {
  const set = components.find(({ component }) => component === name)
  const { proofs = [], examples = [] } = Object.groupBy(set?.examples ?? [], (one) => isProof(set, one) ? 'proofs' : 'examples')
  return { examples: examples.map(({ id }) => id), proofs: proofs.map(({ id }) => id) }
}
/** The folders of the products, each with its specification and its flows. */
function productFolders() {
  const folders = Map.groupBy(products, ({ file }) => dirname(file))
  return [...folders].map(([folder, flows]) => {
    const path = join(folder, `${basename(folder)}.spec.md`)
    return { name: basename(folder), examples: flows.map(({ name }) => name), text: existsSync(path) ? readFileSync(path, 'utf8') : '' }
  })
}

function judgeAll(wanted) {
  const all = files()
  const textOf = (name) => all.find((one) => one.name === name).text
  return [
    ...readNotNative(all, components).map((one) => ({ name: one.name, ...judge({ ...one, text: textOf(one.name) }, examplesOf(one.name)) })),
    ...productFolders().map(({ name, text, examples }) => ({ name, ...judge({ text }, { examples }) })),
  ].filter(({ name }) => wanted.length === 0 || wanted.includes(name))
}

function run(wanted) {
  const all = judgeAll(wanted)
  const isWrong = all.filter(({ faults }) => faults.length > 0)
  for (const { name, faults } of isWrong) console.log(`\n${name}\n${faults.map((fault) => `  ${fault}`).join('\n')}`)
  const count = isWrong.reduce((sum, { faults }) => sum + faults.length, 0)
  console.log(`\n${count === 0 ? '每一樣東西都是從做同一件事的地方拿的' : `${count} 個不對的地方`}。`)
  if (count > 0) process.exitCode = 1
}

// The proof that it finds what it is there for

/** Attachment at 1238180 and ChangeHistory before f72ba49, with the table that names the right place. */
const cases = {
  transfer: {
    examples: ['uploading', 'photos'],
    rows: {
      uploading: ['`uploading`', '看一個檔案傳了多少，不要了就停', 'Safari 的「下載項目」（`system-screens-downloads`）', '叉叉；紅色驚嘆號和問的方式', '「檔案」、「訊息」'],
      photos: ['`photos`', '送出前拿掉一張照片', '「訊息」的輸入欄（`conversation-photo`）', '照片上的叉叉', '—'],
    },
    taken: [
      ['叉叉', '「訊息」輸入欄裡的照片（`conversation-photo`）：灰色的圓，裡面一個叉叉', '18'],
      ['紅色驚嘆號和問的方式', '[「訊息」沒有送達](https://support.apple.com/zh-tw/118433)「點一下 紅色驚嘆號，然後點一下「再試一次」」', '20'],
      ['照片上的叉叉', '「訊息」輸入欄裡的照片（`conversation-photo`）', '18'],
      ['按得到的範圍', '[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)', '44×44'],
    ],
    repaired: { 叉叉: 'Safari 的「下載項目」（`system-screens-downloads`）', 紅色驚嘆號和問的方式: 'Safari 的「下載項目」（`system-screens-downloads`）' },
  },
  history: {
    examples: ['days'],
    rows: {
      days: ['`days`', '看誰在什麼時候改了什麼', '[Pages 的「活動」](https://support.apple.com/zh-tw/guide/pages-iphone/tan985ba6c07/ios)', '一天一段，最新的在最上面；字', '「備忘錄」的活動'],
    },
    taken: [
      ['一天一段，最新的在最上面', '「家庭」的動作記錄（[使用手冊](https://support.apple.com/zh-tw/105011)）', '標題寫日期'],
      ['字', '「家庭」的動作記錄', '`body`'],
    ],
    repaired: {
      '一天一段，最新的在最上面': '[Pages 的「活動」](https://support.apple.com/zh-tw/guide/pages-iphone/tan985ba6c07/ios)的圖',
      字: '[Pages 的「活動」](https://support.apple.com/zh-tw/guide/pages-iphone/tan985ba6c07/ios)的圖',
    },
  },
}
function specOf({ rows, taken }) {
  const table = (titles, lines) => [titles, titles.map(() => '---'), ...lines].map((cells) => `| ${cells.join(' | ')} |`).join('\n')
  return `# X\n層級：**自製**\n\n## ${title}\n\n${table(columns, Object.values(rows))}\n\n## 從 iOS 拿的\n\n${
    table(['東西', 'iOS 的來源', '值'], taken)}\n\n## 不是 iOS 給的\n\n全部是 iOS 給的。\n`
}
function check(one) {
  const text = specOf(one)
  return judge({ ...readNotNative([{ name: 'X', text }], components)[0], text }, one)
}
const repaired = (one) => ({ ...one, taken: one.taken.map(([item, source, value]) => [item, one.repaired[item] ?? source, value]) })
const withRow = (one, id, change) => ({ ...one, rows: { ...one.rows, [id]: one.rows[id].map((cell, index) => change[index] ?? cell) } })

function selftest() {
  const { transfer, history } = cases
  const says = (one, pattern) => {
    const { faults } = check(one)
    assert(faults.length === 1 && pattern.test(faults[0]), `${pattern} is not the only thing it says: ${faults.join(' / ') || 'nothing'}`)
  }
  says(transfer, /做同一件事的是Safari 的「下載項目」，這些卻是從「訊息」拿的：叉叉；紅色驚嘆號和問的方式/)
  says(history, /做同一件事的是.*Pages.*這些卻是從「家庭」拿的：一天一段，最新的在最上面；字/)
  const right = repaired(transfer)
  for (const one of [right, repaired(history)]) assert.deepEqual(check(one).faults, [])

  says({ ...right, examples: [...right.examples, 'preview'] }, /範例 preview：沒有一列/)
  says({ ...right, examples: ['uploading'] }, /沒有 photos 這個範例/)
  assert.deepEqual(check({ ...right, examples: ['uploading'], proofs: ['photos', 'longest'] }).faults, [])
  says(withRow(right, 'photos', { 2: '「訊息」的輸入欄' }), /沒有連結，也沒有錄影/)
  says(withRow(right, 'photos', { 2: nothing, 4: '「檔案」、「郵件」' }), /至少三個找過的地方/)
  assert.deepEqual(check(withRow(right, 'photos', { 2: nothing, 4: '「檔案」、「郵件」、備忘錄' })).faults, [])
  says(withRow(right, 'photos', { 3: '照片上的叉叉；圓角' }), /都沒有「圓角」這一列/)
  says(withRow({ ...right, taken: right.taken.filter(([item]) => item !== '照片上的叉叉') }, 'photos', { 3: '—' }), /卻沒有從那裡拿任何東西/)
  says(withRow(right, 'uploading', { 3: '叉叉' }), /沒有一列說是為了做哪件事拿的：紅色驚嘆號和問的方式/)
  const [[item, source, value], ...others] = transfer.taken
  says({ ...right, taken: [[item, source, value], ...right.taken.slice(1)] }, /「訊息」拿的：叉叉/)
  assert.deepEqual(check({ ...right, taken: [[item, `${source}；那裡沒有：Safari 只有字，沒有叉叉`, value], ...right.taken.slice(1)] }).faults, [])
  assert.equal(others.length, 3)

  const decided = (words, name = '圓角') => ({ ...right, taken: [...right.taken, [name, `「訊息」；${words}`, '4']] })
  const unproved = [decided('使用者：圓角'), decided('使用者：分類色')].map((one) => check(one).faults)
  assert(/使用者沒有決定過「圓角」/.test(unproved[0][0]) && /使用者決定的是分類色，不是「圓角」/.test(unproved[1][0]), 'The user is named for something they did not decide')
  assert(/使用者決定的是標籤的樣子和位置，不是「圓角」/.test(check(decided('使用者：標籤的樣子和位置')).faults[0]), 'What the user decided about the tag covers something else')
  assert(/不是「圓角」/.test(check(decided('使用者：固定的一排離卡片的距離')).faults[0]), 'What the user decided about the row above a list covers something else')
  says(decided('大小'), /沒有一列說是為了做哪件事拿的：圓角/)
  assert.deepEqual(check(decided('使用者：分類色', '字的顏色')).faults, [])

  // A component of iOS answers only for what it takes from an app, and a product for every flow, in words.
  const native = (one) => judge({ ...readNotNative([{ name: 'X', text: specOf(one) }], components)[0], text: specOf(one), level: '原生' }, one).faults
  assert.deepEqual(native({ ...right, examples: [...right.examples, 'preview'] }), [])
  assert(/「訊息」拿的：叉叉/.test(native(transfer)[0]))
  const withoutTable = (one) => ({ ...readNotNative([{ name: 'X', text: specOf(one) }], components)[0], text: specOf(one).replace(title, '參考'), level: '原生' })
  assert(/^沒有「/.test(judge(withoutTable(right), right).faults[0]))
  assert.deepEqual(judge(withoutTable({ ...right, taken: right.taken.slice(-1) }), right).faults, [])
  const product = (taken, examples = ['uploading']) => judge({ text: specOf({ rows: { a: [...right.rows.uploading.slice(0, 3), taken, '—'] }, taken: [] }) }, { examples }).faults
  assert.deepEqual(product('一條進度，下面寫傳了多少'), [])
  assert(/這些卻是從「訊息」拿的/.test(product('「訊息」的叉叉')[0]))
  assert(/範例 photos：沒有一列/.test(product('一條進度', ['uploading', 'photos'])[0]))

  console.log('It finds what was taken from a place with another job and what nobody looked for')
}

if (process.argv.includes('--selftest')) selftest()
else run(process.argv.slice(2).filter((one) => !one.startsWith('--')))
