#!/usr/bin/env node
// Checks that every row stands as 「一列的排法」 in Layout.spec.md says:
//
//   1. in the code nobody but `RowStack` lines up a text with what stands beside it
//   2. no other specification says again where something of a row stands
//   3. in the recordings every group of rows is in the middle, or from the top when one of them needs it, and every part
//      of every row stands where it should
//   4. in the recordings nothing reaches past the content of its row, to neither side, and every line below a name begins
//      where the name begins
//   5. in the code nothing follows what a row says to its list, such as `.listRowBackground`: the list would not see it
//   6. in the code everything beside the button 還原 in the title bar has a place of its own: iOS would put it before that
//      button and on the same glass
//
//   node scripts/ios/rows.mjs [recording …] [--recordings=folder]     (all, or those that begin so. Default: build/recordings)
//   node scripts/ios/rows.mjs --release                           fails for 1 and 3 too, which are only listed otherwise
//   node scripts/ios/rows.mjs --selftest                              moves every part once and fails unless it is found
//
// Something that iOS itself lines up in another way, such as the dots before the lines of a text, has its proof in
// backticks in the comment directly above: a measure, a UI test or a screen of Apple.
import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { basename, join, relative, resolve } from 'node:path'
import { recordings } from './definitions.mjs'
import { readMeasures } from './measures.mjs'
import { definitions, root } from './project.mjs'
import { hasProof } from './proofs.mjs'
import { faultsIn, groupsIn, neverNeeded, recordedRows } from './row-places.mjs'
import { byHand, itemsBesideUndo, notLast, rowsThatTell } from './swift-rules.mjs'

/** Before a release it fails for 1 and 3 too. Until then it lists them. */
const isRelease = process.argv.includes('--release')

// ── The code ──────────────────────────────────────────────────────────────────────────────────────────────────────────

const allowed = ['RowStack.swift', 'RowLayout.swift']
const code = ['Sources', relative(root, definitions), 'packaging/template'].filter((one) => existsSync(join(root, one)))
  .flatMap((folder) => readdirSync(join(root, folder), { recursive: true }).map((file) => join(folder, file)))
  .filter((file) => file.endsWith('.swift')).map((file) => ({ file, text: readFileSync(join(root, file), 'utf8') }))

const checkCode = () => code.filter(({ file }) => !allowed.includes(basename(file)))
  .flatMap(({ file, text }) => byHand(text, hasProof).map(({ index, fault }) => `${file}:${index + 1} ${fault}`))

// ── What a row says to its list ───────────────────────────────────────────────────────────────────────────────────────

const checkWhatIsLast = () => {
  const rows = rowsThatTell(code)
  return code.flatMap(({ file, text }) => notLast(text, rows, hasProof).map(({ index, fault }) => `${file}:${index + 1} ${fault}`))
}

// ── What stands beside 還原 ────────────────────────────────────────────────────────────────────────────────────────────

const checkBesideUndo = (files = code) => itemsBesideUndo(files, hasProof).map(({ file, index, fault }) => `${file}:${index + 1} ${fault}`)

// ── The specifications ──────────────────────────────────────────────────────────────────────────────────────────────────

/** The places that only 「一列的排法」 names. The others write 「見 Layout 規格的「一列的排法」」. */
const place = /名字(?:線|那一行|的?第一行|的頂端)|圖線|(?:圖|圖示|頭像|照片|整列)的(?:正)?中間|(?:跟|對齊|對著?)(?:名字|字|圖|頭像|標題)(?:的頂端|的第一行|切齊)/

/** What follows 「位置：」 says where Apple has it, not where ours stands. */
const placesIn = (text) => text.split('\n').flatMap((line, index) => {
  const found = place.exec(line.replace(/；位置：[^|]*/, ''))
  return found ? [{ index, found: found[0] }] : []
})

function checkSpecifications() {
  const folder = join(root, 'Sources/AppDesignSystem/Components')
  return readdirSync(folder, { recursive: true }).filter((file) => file.endsWith('.spec.md') && basename(file) !== 'Layout.spec.md')
    .flatMap((file) => placesIn(readFileSync(join(folder, file), 'utf8')).map(({ index, found }) =>
      `${relative(root, join(folder, file))}:${index + 1} 又寫了一次「${found}」，改成見 Layout 規格的「一列的排法」`))
}

// ── Does it find what is wrong? ───────────────────────────────────────────────────────────────────────────────────────

const node = (type, x, y, width, height, more = {}) => ({ type, frame: [x, y, width, height], ...more })
const text = (label, x, y, width, height) => node('Text', x, y, width, height, { label })
const image = (identifier, x, y, width, height) => node('Image', x, y, width, height, { identifier })
const arrow = (middle) => image('chevron.forward', 356.7, middle - 6, 7, 12)

/** A row of a list as the test sees it: the content in one element, and beside it what iOS adds while it is edited. */
const cell = (y, height, parts, marks = []) => node('Cell', 16, y, 370, height, {
  children: [node('Other', 16, y, 370, height, { children: [node('Button', 16, y, 370, height, { label: 'Row', children: parts })] }), ...marks],
})
const screen = (cells, more = {}) => ({ id: 'standard', own: [], rows: [], system: node('List', 0, 0, 402, 874, { children: cells }), ...more })

/** Places measured in iOS and in the library, each group as it should be. */
const right = {
  'in the middle': screen([
    cell(16, 40.3, [text('器材', 16, 16, 370, 40.3)]),
    cell(100, 72.3, [node('Other', 36, 115.2, 42, 42, { children: [image('hammer', 47, 126, 20, 20)] }), text('充電電鑽', 94, 115, 68, 20.3), text('木工坊', 94, 139.3, 45, 18), arrow(136.2)]),
    cell(172.3, 52.3, [image('bell', 38, 188.4, 20, 20.3), text('取件通知', 94, 188.3, 68, 20.3), text('3筆', 317, 188.3, 27, 20.3), arrow(198.5)]),
  ], { own: [{ facts: { name: 'Avatar', label: 'hammer' }, frame: [36, 115.2, 42, 42] }] }),
  'from the top': screen([
    cell(100, 114.3, [image('', 36, 115, 42, 42), text('林以澄', 94, 115, 51, 20.3), text('9:12', 314.7, 117, 29.3, 18), text('望遠鏡可以多借兩天嗎？', 94, 139.3, 160, 18), text('星期六的雲很多。', 94, 161.3, 239, 38), arrow(125.2)]),
    cell(214.3, 72.3, [image('', 36, 229.3, 42, 42), text('許家禾', 94, 229.3, 51, 20.3), text('昨天', 314, 231.3, 30, 18), arrow(239.5)]),
  ]),
  'while it is edited': screen([
    cell(100, 114.3, [image('', 80, 115, 42, 42), text('認識春天的星座', 138, 115, 118, 20.3), text('活動中心', 138, 139.3, 60, 18), text('穿暖一點就好。', 138, 161.3, 175, 38)], [
      node('Other', 35, 123.2, 25.7, 25.7, { children: [image('circle', 35, 123.2, 25.7, 25.7)] }),
      node('Button', 340.5, 114, 27, 44, { children: [image('line.horizontal.3', 340.5, 128.5, 27, 15)] }),
    ]),
    cell(214.3, 72.3, [image('', 80, 229.3, 42, 42), text('木工入門', 138, 229.3, 68, 20.3)], [
      node('Other', 35, 237.5, 25.7, 25.7, { children: [image('checkmark.circle.fill', 35, 237.5, 25.7, 25.7)] }),
      node('Button', 340.5, 228.3, 27, 44, { children: [image('line.horizontal.3', 340.5, 242.8, 27, 15)] }),
    ]),
  ]),
  'something to touch': screen([
    cell(100, 72.3, [text('歸還提醒', 36, 115, 68, 20.3), text('前一天早上', 36, 139.3, 75, 18), node('Toggle', 303, 122.2, 63, 28)]),
    cell(172.3, 72.3, [text('補光燈', 36, 187.3, 51, 20.3), text('攝影棚', 36, 211.7, 45, 18), node('Button', 308, 191.4, 58, 34.3, { label: '借用' })]),
  ]),
  // Rows that iOS does not put in a list for the test, such as those of a table.
  'without a list': { id: 'standard', own: [], system: node('Table', 0, 0, 402, 874, { children: [
    cell(100, 52.3, [text('還露營燈', 36, 116, 68, 20.3), arrow(126.2)]),
    cell(152.3, 52.3, [text('還補光燈', 36, 168.3, 68, 20.3), arrow(178.5)]),
  ] }) },
  // The dot stands in the middle of the 26 before the picture, and the line below begins at the name.
  'what is not read': screen([
    cell(156.3, 75, [node('Other', 23.5, 188.3, 11, 11, { label: '未讀' }), image('', 42, 171.3, 45, 45), text('林以澄', 103, 171.3, 50.7, 20.3), text('9:12', 336.7, 173.3, 29.3, 18), text('望遠鏡可以多借兩天嗎？', 103, 195.7, 160.3, 18)]),
    node('Other', 103, 230.3, 263, 1),
  ], { rows: [{ frame: [42, 171.3, 324, 45], placement: 'fromTop', reason: 'row', parts: [] }] }),
  'what is not read, in a narrow column': { id: 'standard', own: [], rows: [], system: node('List', 0, 0, 340, 1180, { children: [
    node('Cell', 16, 301, 308, 75, { children: [node('Other', 16, 301, 308, 75, { children: [node('Button', 16, 301, 308, 75, { label: 'Row', children: [
      node('Other', 23.5, 333, 11, 11, { label: '未讀' }), image('', 42, 316, 45, 45), text('許家禾', 103, 316, 50.7, 20.5), text('昨天', 286, 318, 30, 18), text('我把鑰匙放在櫃台。', 103, 340.5, 135, 18),
    ] })] })] }),
  ] }) },
  // On a phone on its side the cell reaches below the camera, and its content does not.
  'what is not read, on a phone on its side': { id: 'standard', own: [], rows: [], system: node('List', 0, 0, 874, 402, { children: [
    node('Cell', 0, 226.3, 874, 75, { children: [node('Other', 62, 226.3, 750, 75, { children: [node('Button', 0, 226.3, 874, 75, { label: 'Row', children: [
      node('Other', 69.5, 258.3, 11, 11, { label: '未讀' }), image('', 88, 241.3, 45, 45), text('許家禾', 149, 242.7, 50.7, 20.3), text('我把鑰匙放在櫃台。', 149, 267, 135, 18),
    ] })] })] }),
  ] }) },
  // While rows are chosen the content begins behind the circle.
  'what is not read, beside a circle': { id: 'standard', own: [], rows: [], system: node('List', 0, 0, 340, 1180, { children: [
    node('Cell', 16, 301, 308, 75, { children: [
      node('Other', 52, 301, 272, 75, { children: [node('Button', 16, 301, 308, 75, { label: 'Row', children: [
        node('Other', 59.5, 333, 11, 11, { label: '未讀' }), image('', 78, 316, 45, 45), text('許家禾', 139, 317.3, 50.7, 20.5), text('我把鑰匙放在櫃台。', 139, 341.8, 135, 18),
      ] })] }),
      node('Other', 25, 325.5, 26, 26, { children: [image('circle', 25, 325.5, 26, 26)] }),
    ] }),
  ] }) },
  'without a picture': screen([
    cell(100, 116.3, [text('還露營燈', 36, 115, 68, 20.3), node('Text', 313, 114.2, 53, 22, { label: '候補', children: [text('候補', 317, 116.2, 45, 18)] }), text('東館櫃台', 36, 139.3, 60, 18)]),
  ]),
  'a face at the end': screen([
    cell(100, 72.3, [image('', 36, 115, 45, 45), text('畫面上說明還要等幾秒', 97, 115, 187, 20.3), image('', 312.7, 113.1, 24, 24), text('進行中 · 明天', 97, 139.3, 90, 18), arrow(125.2)]),
  ], { rows: [{ frame: [36, 115, 300.7, 45], placement: 'fromTop', reason: 'row', parts: [
    { kind: 'picture', frame: [36, 115, 45, 45] }, { kind: 'name', frame: [97, 115, 187, 20.3] }, { kind: 'supplement', frame: [312.7, 113.1, 24, 24] },
    { kind: 'note', frame: [97, 139.3, 90, 18] },
  ] }] }),
  // After the phone was opened the library says how the row stands, and not where its parts are.
  'a face without a word about it': screen([
    cell(188, 114.7, [image('', 28, 199, 45, 45), text('驗證碼第二次寄送沒有收到', 89, 199, 116, 42.3), node('Text', 221.3, 197, 58.7, 24.3, { label: '進行中', children: [text('進行中', 225.3, 199, 50.7, 20.3)] }), image('', 288, 197.3, 24, 24), text('MEM-128', 89, 245.3, 66.3, 18)]),
  ], { rows: [{ frame: [28, 199, 284, 64.3], placement: 'fromTop', reason: 'row', parts: [] }] }),
  'the largest text': screen([
    cell(100, 320, [text('三腳架', 36, 115, 185, 62.7), text('攝影棚', 36, 182, 170, 58.3), arrow(146.4)]),
    cell(420, 158, [image('', 36, 435, 64, 64), text('投影機', 116, 435.6, 185, 62.7), text('圖書室', 116, 502.3, 170, 58.3)]),
  ], { id: 'largest', rows: [
    { frame: [36, 115, 308, 200], placement: 'stacked', reason: 'size', parts: [] },
    { frame: [36, 435, 330, 126], placement: 'stacked', reason: 'size', parts: [] },
  ] }),
  // Only the chosen row of a `Picker` has a mark. iOS keeps the room for it in all of them, and the words below run into it.
  'a choice without the mark': screen([
    cell(199.3, 214, [text('專題', 119.7, 214.3, 100.3, 63.3), text('要做好幾週的目標', 119.7, 281.7, 231.3, 116.7)]),
  ], { id: 'largest', rows: [{ frame: [36, 214.3, 262.8, 184], placement: 'stacked', reason: 'size', parts: [
    { kind: 'name', frame: [119.7, 214.3, 100.3, 63.3] }, { kind: 'note', frame: [119.7, 281.7, 231.3, 116.7] },
  ] }] }),
  // A reply begins further in than the comment above it.
  'a reply': screen([
    cell(100, 107.3, [image('', 97, 113, 24, 24), text('周以恩', 137, 115, 51, 20.3), text('昨天 上午9:20', 280, 117, 86, 18), text('在攝影棚的櫃子裡，最下面一層。', 137, 139.3, 229, 38)]),
  ], { rows: [{ frame: [97, 115, 269, 62.3], placement: 'fromTop', reason: 'row', parts: [
    { kind: 'name', frame: [137, 115, 51, 20.3] }, { kind: 'note', frame: [137, 139.3, 229, 38] },
  ] }] }),
  // The page behind a sheet has rows of its own at the same place.
  'on a sheet': screen([
    cell(100, 72.3, [image('', 36, 113.7, 45, 45), text('許家禾', 97, 115, 51, 20.3), text('攝影棚', 97, 139.3, 45, 18)]),
  ], { rows: [{ id: 'behind', frame: [16, 105, 348, 45], placement: 'fromTop', reason: 'row', parts: [
    { kind: 'picture', frame: [16, 105, 45, 45] }, { kind: 'name', frame: [77, 105, 205.7, 20.3] }, { kind: 'note', frame: [77, 129.3, 66, 18] },
  ] }, { id: 'sheet', frame: [36, 113.7, 330, 45], placement: 'centered', parts: [
    { kind: 'picture', frame: [36, 113.7, 45, 45] }, { kind: 'name', frame: [97, 115, 51, 20.3] }, { kind: 'note', frame: [97, 139.3, 45, 18] },
  ] }] }),
  // What did not load stands alone below rows from the top.
  'the end did not load': screen([
    cell(100, 92.3, [image('', 36, 115, 45, 45), text('驗證碼沒有收到', 97, 115, 118, 20.3), text('MEM-128', 97, 139.3, 66.3, 18), text('後天', 97, 161.3, 30, 18), arrow(125.2)]),
    cell(192.3, 52.3, [image('exclamationmark.triangle', 38, 208.4, 20, 20.3), text('無法載入', 76, 208.3, 68, 20.3), node('Button', 298, 208.3, 68, 20.3, { label: '再試一次' })]),
  ], { rows: [{ frame: [36, 208.3, 330, 20.3], placement: 'centered', reason: 'row', parts: [{ kind: 'content', frame: [76, 208.3, 68, 20.3] }] }] }),
  // In a narrow column it takes more than half of the width.
  'the largest text above a tag': screen([
    cell(100, 170, [text('三腳架', 36, 115, 185, 62.7), node('Text', 36, 182, 208.5, 67.5, { label: '等待上線', children: [text('等待上線', 40, 184, 200.5, 63.5)] })]),
  ], { id: 'largest', rows: [{ frame: [36, 115, 330, 134.5], placement: 'stacked', reason: 'size', parts: [
    { kind: 'name', frame: [36, 115, 185, 62.7] }, { kind: 'tag', frame: [36, 182, 208.5, 67.5] },
  ] }] }),
  // A number, and below it a line of two texts.
  'three lines': screen([
    cell(100, 98.7, [image('', 36, 115, 45, 45), text('驗證碼沒有收到', 97, 115, 118, 20.3), text('MEM-128', 97, 139.3, 66.3, 18), text('2人', 97, 159.7, 25, 18), text('後天', 130, 159.7, 30, 18)]),
  ], { rows: [{ frame: [36, 115, 330, 62.7], placement: 'fromTop', reason: 'row', parts: [
    { kind: 'picture', frame: [36, 115, 45, 45] }, { kind: 'name', frame: [97, 115, 118, 20.3] }, { kind: 'note', frame: [97, 139.3, 66.3, 38.4] },
  ] }] }),
  'a field with what is wrong below it': screen([
    cell(203.3, 72.7, [text('電子郵件', 36, 219.4, 67.7, 20.3), node('TextField', 111.7, 218.3, 254.3, 22, { label: '電子郵件' }), text('電子郵件少了@。', 36, 245.2, 269.7, 15.7)]),
    cell(276, 52.3, [text('場次', 36, 292, 34, 20.3), text('週六上午', 298, 292, 68, 20.3)]),
  ], { own: [{ facts: { name: 'FieldError' }, frame: [36, 245.2, 269.7, 15.7] }] }),
  // The × stands where the picture was, and is wider than it.
  'a comment that is changed': screen([
    cell(151, 96.7, [image('', 36, 166, 45, 45), text('林以澄', 97, 166, 50.7, 20.3), text('今天 上午8:34', 242, 168, 97.7, 18), text('星期五我先去開門，還需要帶什麼嗎？', 97, 190.3, 253, 42.3)]),
    cell(247.7, 77.3, [node('Button', 74.3, 262.7, 46, 46, { identifier: 'xmark', label: '取消編輯' }), text('許家禾', 137, 262.7, 50.7, 20.3), text('今天 上午8:42', 212.3, 264.7, 97.3, 18),
      node('Button', 318.3, 262.3, 47, 47, { identifier: 'checkmark', label: '傳送編輯項目' }), node('TextField', 137, 287, 172.7, 23, { label: '留言' })]),
  ], { rows: [{ frame: [97, 262.7, 269, 47.3], placement: 'fromTop', reason: 'row', parts: [
    { kind: 'picture', frame: [97, 262.7, 24, 46] }, { kind: 'name', frame: [137, 262.7, 50.7, 20.3] }, { kind: 'supplement', frame: [212.3, 264.7, 97.3, 18] },
    { kind: 'control', frame: [317.7, 262.2, 48.3, 47] }, { kind: 'note', frame: [137, 287, 172.7, 23] },
  ] }] }),
  'outside of a list': { id: 'standard', own: [], system: node('Window', 0, 0, 402, 874), rows: [{
    frame: [36, 600, 330, 63], placement: 'fromTop', reason: 'row', parts: [
      { kind: 'picture', frame: [36, 600, 22, 20.3] }, { kind: 'name', frame: [76, 600, 200, 20.3] }, { kind: 'note', frame: [76, 624.3, 260, 38] },
    ],
  }] },
  // The tree has only the menu, so where its rows stand is known from the library alone.
  'behind a menu': { id: 'standard', own: [], system: node('Window', 0, 0, 402, 874), rows: [{
    frame: [36, 166, 330, 45], placement: 'fromTop', reason: 'row', parts: [
      { kind: 'picture', frame: [36, 166, 45, 45] }, { kind: 'name', frame: [97, 166, 50.7, 20.3] }, { kind: 'supplement', frame: [241.7, 168, 98, 18] },
      { kind: 'control', frame: [347.7, 166, 18.3, 20.3] }, { kind: 'note', frame: [97, 190.3, 232, 20.3] },
    ],
  }] },
  'outside of a list and short': { id: 'standard', own: [], system: node('Window', 0, 0, 402, 874), rows: [{
    frame: [36, 600, 330, 42.3], placement: 'centered', reason: 'row', parts: [
      { kind: 'picture', frame: [36, 611, 22, 20.3] }, { kind: 'name', frame: [76, 600, 96, 20.3] }, { kind: 'note', frame: [76, 624.3, 205, 18] },
    ],
  }] },
}

/** Right too, but iOS places a part of them, so moving it is no fault. */
const rightAsInIOS = {
  // The tree says of the button that its words begin before its symbol, so only a picture shows where they do.
  'a button below rows with a symbol': screen([
    cell(100, 52.3, [image('ladybug', 42, 116, 24, 20.3), text('補上自動測試', 82, 116, 101.3, 20.3)]),
    cell(152.3, 52.3, [image('ladybug', 42, 168.3, 24, 20.3), text('兩封之間至少隔 60 秒', 82, 168.3, 170, 20.3)]),
    cell(204.7, 52.3, [text('新增子任務', 36, 220.7, 330, 20.3), image('plus', 45.3, 222, 17.7, 17.7)]),
  ]),
  'a head whose name is scrolled away': screen([
    cell(-38.3, 120.3, [image('ladybug', 44.7, -15.7, 68.7, 72.7), text('MEM-128 · 會員app', 154, 21.7, 139, 18), node('Button', 154, 47.7, 125.3, 34.3, { label: '標示為已完成' })]),
  ]),
  'a row that keeps its size beside the largest text': { id: 'largest', own: [], system: node('Window', 0, 0, 402, 874), rows: [{
    frame: [32, 218.1, 338, 45], placement: 'centered', parts: [
      { kind: 'picture', frame: [32, 218.1, 45, 45] }, { kind: 'name', frame: [93, 219.5, 118, 20.3] }, { kind: 'note', frame: [93, 243.8, 138.3, 18] },
    ],
  }] },
  'two columns that are no row': screen([
    cell(100, 130, [text('小禾 上午8:51', 94, 115, 99.3, 20.3), text('幫忙的人', 94, 139.3, 67.7, 20.3), text('加入阿澄', 169.7, 139.3, 67.7, 20.3), text('移除木木', 169.7, 161.7, 67.7, 20.3)]),
  ]),
  'a tip': screen([
    cell(151, 168.7, [node('Other', 16, 151, 370, 168.7, { identifier: 'TipView', children: [
      image('bell.fill', 40, 173, 34, 38), text('到期前收到提醒', 88, 168.9, 118, 20.3), node('Button', 345.7, 165.3, 26, 26, { label: '關閉' }), text('器材到期的前一天通知你，不用自己記日期。', 88, 193.2, 253.3, 38),
    ] })]),
  ]),
  'the largest text beside a switch of iOS': screen([
    cell(100, 156, [text('歸還提醒', 36, 115, 200, 62.7), text('前一天早上', 36, 182, 240, 58.3), node('Toggle', 303, 164, 63, 28)]),
  ], { id: 'largest', rows: [{ frame: [36, 115, 261, 126], placement: 'stacked', reason: 'size', parts: [
    { kind: 'name', frame: [36, 115, 200, 62.7] }, { kind: 'note', frame: [36, 182, 240, 58.3] },
  ] }] }),
  'the largest text above stars': screen([
    cell(100, 144, [text('器材狀況', 36, 115, 200, 62.7), ...[0, 1, 2, 3, 4].map((star) => node('Button', 36 + star * 69, 174, 54, 59, { label: `${star + 1}顆星` }))]),
  ], { id: 'largest', rows: [{ frame: [36, 115, 330, 114], placement: 'stacked', reason: 'size', parts: [
    { kind: 'content', frame: [36, 115, 200, 62.7] }, { kind: 'control', frame: [36, 178, 330, 51] },
  ] }] }),
}

const found = (one, drawnAt) => groupsIn(one).flatMap((rows) => faultsIn(rows, drawnAt)).map(({ row, fault }) => ({ y: Math.round(row.box.y * 10) / 10, fault }))
const all = (one) => [one, ...(one.children ?? []).flatMap(all)]
const move = (one, by) => all(one).forEach((each) => { each.frame = [each.frame[0], each.frame[1] + by, ...each.frame.slice(2)] })

const mirror = (one) => all(one).forEach((each) => { each.frame = [402 - each.frame[0] - each.frame[2], ...each.frame.slice(1)] })

/** Moves every part of every row down once: exactly this row has to be red. */
function breakPlaces(problems) {
  let count = 0
  for (const [name, one] of Object.entries(rightAsInIOS)) {
    for (const { fault } of found(one)) problems.push(`${name} is right, but: ${fault}`)
  }
  for (const [name, one] of Object.entries(right)) {
    for (const { fault } of found(one)) problems.push(`${name} is right, but: ${fault}`)
    // The parts of a row: what stands in its content, and what iOS put beside it.
    const partsOf = ({ children: [content, ...marks] }) => [...(content.children[0].children ?? []), ...marks]
    const cells = all(one.system).filter(({ type }) => type === 'Cell')
    const places = [
      ...cells.flatMap((row, index) => partsOf(row).map((_, part) => (copy) => {
        const target = all(copy.system).filter(({ type }) => type === 'Cell')[index]
        const moved = partsOf(target)[part]
        const isAvatar = copy.own.find(({ frame }) => String(frame) === String(moved.frame))
        move(moved, 4)
        if (isAvatar) isAvatar.frame = moved.frame
        return { y: row.frame[1], what: moved.label || moved.identifier || moved.type, isText: ['Text', 'TextField'].includes(moved.type) }
      })),
      ...(cells.length > 0 ? [] : one.rows[0].parts.map((_, part) => (copy) => {
        const { frame, kind } = copy.rows[0].parts[part]
        frame[1] += 4
        return { y: one.rows[0].frame[1], what: kind, isText: kind !== 'picture' }
      })),
    ]
    for (const change of places) {
      const copy = structuredClone(one)
      const { y, what, isText } = change(copy)
      const faults = found(copy)
      const isElsewhere = faults.some((fault) => fault.y !== y)
      // Of several texts below each other one can be a little lower without anything beside it being wrong.
      if (isElsewhere || (faults.length === 0 && !isText)) problems.push(`${name}: ${what} at ${y} is 4 lower, found ${JSON.stringify(faults)}`)
      count += faults.length > 0 ? 1 : 0
    }
  }
  return count
}

/** Stars whose places for a finger reach out of the row: right while the last star itself does not, or by what people cannot see. */
function breakInk(problems) {
  const stars = structuredClone(rightAsInIOS['the largest text above stars'])
  stars.rows[0].parts[1].frame = [36, 178, 335.7, 51]
  const faults = [0, 1, 5].map((past) => found(stars, (box) => ({ ...box, right: 366 + past })).length)
  if (String(faults) !== '0,0,1') problems.push(`A control drawn 0, 1 and 5 past its row: found ${faults} faults`)
  if (found(stars).length !== 1) problems.push('A control past its row was not found without a picture')
  const words = [77, 83, 90].map((x) => found(rightAsInIOS['a button below rows with a symbol'], (box) => ({ ...box, x })).length)
  if (String(words) !== '1,0,1') problems.push(`The words of a button 6 before, below and 7 behind those of the rows: found ${words} faults`)
  return 4
}

/** Whole rows that are wrong. */
function breakGroups(problems) {
  const cases = [
    ['a row in the middle in a group from the top', 'from the top', ({ system }) => { system.children[1] = structuredClone(right['in the middle'].system.children[1]); move(system.children[1], 114.3) }, 214.3, '在正中間，這一組要靠上'],
    ['a row from the top without a reason', 'in the middle', ({ system }) => { system.children[1] = structuredClone(right['from the top'].system.children[1]); move(system.children[1], -114.3) }, 100, '靠上，但是這一組沒有一列需要'],
    ['an arrow on another line', 'from the top', ({ system }) => { system.children[0].children[0].children[0].children.at(-1).frame = [356.7, 151.2, 7, 12] }, 100, '這一組靠上（字比圖高）：箭頭太低 32'],
    ['a text under the arrow', 'in the middle', ({ system }) => { system.children[1].children[0].children[0].children[1].frame = [94, 115, 264, 20.3] }, 100, '「充電電鑽」碰到「arrow」'],
    ['a text past the edge of the list', 'from the top', ({ system }) => { system.children[0].children[0].children[0].children.at(-2).frame = [94, 161.3, 300, 38] }, 100, '「星期六的雲很多。」超出這一列 8'],
    ['a symbol with its words 6 later', 'a button below rows with a symbol', ({ system }) => { all(system.children[1]).at(-1).frame[0] = 88 }, 152.3, '字沒有對齊同一組的其他列，太後面 6'],
    ['a choice that is too wide', 'a choice without the mark', ({ rows }) => { rows[0].parts[1].frame[2] = 266 }, 199.3, '「note」超出這一列 19.7'],
    ['a reply as wide as if it had an arrow', 'a reply', ({ rows }) => { rows[0].parts[1].frame = [137, 139.3, 270, 38] }, 100, '「note」超出這一列 41'],
    ['a line in the middle of another', 'three lines', ({ system }) => { system.children[0].children[0].children[0].children[2].frame[0] = 113.4 }, 100, '「MEM-128」沒有對齊名字的開頭，太後面 16.4'],
    ['a line before the name', 'three lines', ({ system }) => { system.children[0].children[0].children[0].children[2].frame[0] = 90 }, 100, '「MEM-128」沒有對齊名字的開頭，太前面 7'],
    ['a line before the name of a notice', 'outside of a list', ({ rows }) => { rows[0].parts[2].frame[0] = 70 }, 600, '「text」沒有對齊名字的開頭，太前面 6'],
    ['the same from right to left', 'a reply', (one) => { const { system, rows } = one; one.id = 'mirrored'; mirror(system); mirror(rows[0]); rows[0].parts.forEach(mirror); rows[0].parts[1].frame[0] -= 41 }, 100, '「note」超出這一列 41'],
    ['a line before its row', 'outside of a list', ({ rows }) => { rows[0].parts[2].frame[0] = 30 }, 600, '「note」超出這一列 6', '「text」沒有對齊名字的開頭，太前面 46'],
    ['a dot at the picture', 'what is not read', ({ system }) => { system.children[0].children[0].children[0].children[0].frame[0] = 29.5 }, 156.3, '未讀的點離圖 1.5，不是 7.5'],
    ['a line that begins behind the name', 'what is not read', ({ system }) => { system.children.at(-1).frame[0] = 123 }, 156.3, '分隔線沒有對齊名字的開頭，太後面 20'],
    ['a dot outside of its row', 'what is not read, in a narrow column', ({ system }) => { system.children[0].children[0].children[0].children[0].frame[0] = 6.5 }, 301, '未讀的點離圖 24.5，不是 7.5', '未讀的點超出這一列 9.5'],
    ['a dot on the circle', 'what is not read, beside a circle', ({ system }) => { system.children[0].children[0].children[0].children[0].frame[0] = 42.5 }, 301, '未讀的點離圖 24.5，不是 7.5', '未讀的點超出這一列 9.5'],
    ['a dot below the camera', 'what is not read, on a phone on its side', ({ system }) => { system.children[0].children[0].children[0].children[0].frame[0] = 38.5 }, 226.3, '未讀的點離圖 38.5，不是 7.5', '未讀的點超出這一列 23.5'],
    ['a small button on the line of the name alone', 'behind a menu', ({ rows }) => { rows[0].parts.splice(2, 1); rows[0].parts.at(-1).frame[3] = 42.3 }, 166, '這一組靠上（字比圖高）：「button」太高 12.3'],
    ['a row in the middle of a list from the top', 'in the middle', (one) => { one.rows = [{ frame: [94, 188, 250, 21], placement: 'fromTop', reason: 'list', parts: [] }] }, 100, '在正中間，這一組要靠上（「取件通知」寫了 .rows(.fromTop)）'],
    ['a row that says the other thing', 'from the top', (one) => { one.rows = [{ frame: [36, 229, 308, 43], placement: 'centered', parts: [] }] }, 214.3, '寫成置中'],
  ]
  const told = { frame: [94, 188, 250, 21], placement: 'fromTop', reason: 'list', parts: [] }
  const groups = ['in the middle', 'from the top'].map((name) => groupsIn({ ...right[name], rows: [told, { ...told, frame: [94, 229, 250, 21] }] }).at(-1))
  const never = [[groups[0]], [groups[0], groups[1]]].map((some) => neverNeeded(some.map((rows) => ({ page: 'page', place: 'here', rows }))).length)
  if (String(never) !== '1,0') problems.push(`A list from the top that nothing needs, and one that something needs: ${never}`)
  for (const [what, name, change, y, ...wanted] of cases) {
    const copy = structuredClone({ ...rightAsInIOS, ...right }[name])
    change(copy)
    const faults = found(copy)
    const isFound = faults.length === wanted.length && wanted.every((fault) => faults.some((one) => one.y === y && one.fault.startsWith(fault)))
    if (!isFound) problems.push(`${what}: wanted ${wanted} at ${y}, found ${JSON.stringify(faults)}`)
  }
  return cases.length + 1
}

function breakCode(problems) {
  const known = readMeasures()[0].id
  const isRight = [
    'HStack { Text("名稱"); Image(systemName: "star") }',
    'VStack(alignment: .leading) { Text("名稱") }',
    '// HStack(alignment: .top)\nText("HStack(alignment: .top)")',
    `// As the dots of iOS: \`${known}\`.\nHStack(alignment: .top) { Text("名稱") }`,
    'List {\n    HStack { Button("好") {} }\n}',
    'Text("名稱").alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }',
    'struct Hill {\n    var body: some View { Ellipse().offset(y: 3) }\n}',
    `// As the welcome of iOS: \`${known}\`.\nHStack(alignment: .top) {\n    Image(systemName: "star")\n        .padding(.top, 2)\n    Text("名稱")\n}`,
    'List {\n    ItemRow("名稱") { Avatar(person) }\n}\nHStack { Text("名稱") }',
  ]
  const isWrong = [
    ['HStack(alignment: .top) { Text("名稱") }', 1],
    ['let layout = AnyLayout(HStackLayout(alignment: .center))', 1],
    ['Text("名稱")\n    .alignmentGuide(VerticalAlignment.center) { $0[.top] }', 2],
    ['Text("名稱").baselineOffset(2)', 1],
    ['GridRow(alignment: .top) { Text("名稱") }', 1],
    ['HStack {\n    Image(systemName: "star")\n        .padding(.top, 2)\n    Text("名稱")\n}', 3],
    ['Text("名稱")\n    .offset(y: 3)', 2],
    ['// As the dots of iOS: `nothing-like-this`.\nHStack(alignment: .top) { Text("名稱") }', 2],
    ['List {\n    Section("器材") {\n        HStack {\n            Text("名稱")\n            Spacer()\n        }\n    }\n}', 3],
    ['let layout = isLarge ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())\nreturn List {\n    layout {\n        Text("名稱")\n    }\n}', 3],
    ['Form {\n    ForEach(rows) { row in\n        HStack { ItemRow(row.name); Button("好") {} }\n    }\n}', 3],
  ]
  for (const one of isRight) for (const { index, fault } of byHand(one, hasProof)) problems.push(`Right, but line ${index + 1} ${fault}:\n${one}`)
  for (const [one, line] of isWrong) {
    const faults = byHand(one, hasProof)
    if (faults.length !== 1 || faults[0].index !== line - 1) problems.push(`Wanted line ${line}, found ${JSON.stringify(faults)}:\n${one}`)
  }
  return isWrong.length
}

function breakWhatIsLast(problems) {
  const row = 'struct Head: View {\n    var body: some View { Text("名稱").listRowBackground(Color.clear) }\n    func small() -> Self { self }\n}'
  const page = 'struct Page: View {\n    var body: some View { List { Text("名稱").listRowBackground(Color.clear) } }\n}'
  const rows = rowsThatTell([{ text: row }, { text: page }])
  if (String(rows.map(({ name }) => name)) !== 'Head') problems.push(`Rows that tell the list something: ${JSON.stringify(rows)}`)
  const known = readMeasures()[0].id
  const isRight = [
    'Text("名稱")\n    .toolbar(removing: .title)\n    // Without a card.\n    .listRowInsets(EdgeInsets())\n    .listRowBackground(Color.clear)',
    'Text("名稱").alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }.padding()',
    'List {\n    Head()\n    Text("名稱")\n}\n.toolbar { }',
    'Head { Text("名稱") } actions: { Button("好") {} }.small()',
    'Page().navigationTitle("名稱")',
    `Head()\n    // It is still seen: \`${known}\`.\n    .focused($isWriting)`,
  ]
  const isWrong = [
    ['Text("名稱")\n    .listRowBackground(Color.clear)\n    .toolbar(removing: .title)', 3],
    ['Text("名稱").listRowInsets(.horizontal, 0).listRowBackground(isGrey ? Color(.systemGray4) : nil).padding()', 1],
    ['Text("名稱").listRowSeparator(.hidden)\n    // It says what it is.\n    .spec("Row")', 3],
    ['Head {\n    Text("名稱")\n} actions: {\n    Button("好") {}\n}\n.focused($isWriting)', 6],
  ]
  for (const one of isRight) for (const { index, fault } of notLast(one, rows, hasProof)) problems.push(`Right, but line ${index + 1} ${fault}:\n${one}`)
  for (const [one, line] of isWrong) {
    const faults = notLast(one, rows, hasProof)
    if (faults.length !== 1 || faults[0].index !== line - 1) problems.push(`Wanted line ${line}, found ${JSON.stringify(faults)}:\n${one}`)
  }
  return isWrong.length
}

function breakBesideUndo(problems) {
  const isRight = [
    'List {}\n    .undoButton($undos)',
    'List {}\n    .undoButton($undos) {\n        ToolbarItem(placement: .topBarTrailing) { ShareLink(item: link) }\n        ToolbarItem(placement: .confirmationAction) { Button("好") {} }\n    }',
    'NavigationStack { List {}.toolbar { ToolbarItem { ShareLink(item: link) } } }\n    .sheet(isPresented: $isShown) { List {}.undoButton($undos) }',
    'List {}.toolbar(removing: .search).undoButton($undos) { bar }\n}\nvar bar: some ToolbarContent {\n    ToolbarItem(id: "share", placement: .topBarTrailing) { share }',
  ]
  const isWrong = [
    ['List {}\n    .undoButton($undos) {\n        ToolbarItem { ShareLink(item: link) }\n    }', 4],
    ['List {}\n    .undoButton($undos) {\n        ToolbarItem(placement: .automatic) { ShareLink(item: link) }\n    }', 4],
    ['List {}\n    .undoButton($undos) { if isEditing { end } else { bar } }\n}\nvar bar: some ToolbarContent {\n    ToolbarItemGroup { share }', 6],
    ['List {}\n    .undoButton($undos) { End() }\n}\nstruct End: ToolbarContent {\n    var body: some ToolbarContent {\n        ToolbarItem { share }\n    }', 7],
    ['List {}\n    .toolbar { ToolbarItem(placement: .topBarTrailing) { share } }\n    .undoButton($undos)', 3],
    ['List {}\n    .undoButton($undos)\n    .toolbar { share }', 4],
  ]
  const page = (inner) => [{ file: 'Page.swift', text: `var page: some View {\n${inner}\n}` }]
  for (const one of isRight) for (const fault of checkBesideUndo(page(one))) problems.push(`Right, but ${fault}:\n${one}`)
  for (const [one, line] of isWrong) {
    const faults = checkBesideUndo(page(one))
    if (faults.length !== 1 || !faults[0].startsWith(`Page.swift:${line} `)) problems.push(`Wanted line ${line}, found ${JSON.stringify(faults)}:\n${one}`)
  }
  return isWrong.length
}

function breakSpecifications(problems) {
  const isRight = ['| 一則留言的排法 | 一定靠上，見 Layout 規格的「一列的排法」 |', '| 大小 | 頭像 45 |', '| 圖示 | 放在名稱前面 |', '轉圈在正中間',
    '| 使用者：一列的排法；位置：跟「訊息」一樣，時間在名字那一行的右邊（`people-messages`） |']
  const isWrong = ['頭像對齊名字的頂端', '時間在名字那一行的右邊', '| 箭頭 | 站名字線 |', '圓圈對圖的中間', '圖示放在整列的正中間', '叉叉對名字的第一行',
    '| 時間在名字那一行 | 使用者：一列的排法；位置：跟「訊息」一樣 |']
  for (const one of isRight) if (placesIn(one).length > 0) problems.push(`Right in a specification, but found: ${one}`)
  for (const one of isWrong) if (placesIn(one).length !== 1) problems.push(`Not found in a specification: ${one}`)
  return isWrong.length
}

function selftest() {
  const problems = []
  const count = breakPlaces(problems) + breakGroups(problems) + breakInk(problems) + breakCode(problems) + breakWhatIsLast(problems) + breakBesideUndo(problems) + breakSpecifications(problems)
  for (const problem of problems) console.log(problem)
  console.log(`${Object.keys(right).length} screens as they should be, ${count} broken: ${problems.length === 0 ? 'each found in its row' : `${problems.length} problems`}`)
  if (problems.length > 0) process.exitCode = 1
}

// ──────────────────────────────────────────────────────────────────────────────────────────────────────────────────────

function report(options) {
  const wanted = options.filter((one) => !one.startsWith('--'))
  const folder = options.find((one) => one.startsWith('--recordings='))?.slice('--recordings='.length)
  const print = (title, lines) => console.log([`\n${title}：${lines.length} 處`, ...lines.map((line) => `  ${line}`)].join('\n'))
  const aligned = checkCode()
  const last = checkWhatIsLast()
  const undo = checkBesideUndo()
  const { faults: found, unreadable, rows, screens } = recordedRows(recordings, resolve(folder ?? join(root, 'build/recordings')), wanted)
  const [outside, faults] = [true, false].map((isOutside) => found.filter((one) => one.includes('超出這一列') === isOutside))
  const specifications = checkSpecifications()
  print('程式裡自己對齊的', aligned)
  print('對清單說的話不在最後', last)
  print('在「還原」旁邊沒有寫位置的', undo)
  print('別的規格又寫了一次站在哪裡', specifications)
  print(`錄影裡站錯的（看了 ${screens} 個畫面、${rows} 列）`, faults)
  print('錄影裡超出一列的', outside)
  if (unreadable.length > 0) print('讀不懂的錄影，沒有檢查', unreadable)
  if (last.length + undo.length + specifications.length + outside.length > 0) process.exitCode = 1
  if (isRelease && aligned.length + faults.length + unreadable.length > 0) process.exitCode = 1
}

const options = process.argv.slice(2)
if (options.includes('--selftest')) selftest()
else report(options)
