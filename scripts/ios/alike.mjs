// What is the same stays the same, on every recorded screen. Two rules, and none of them knows a component, a product or a page, so
// they also hold for a screen that nobody has thought of yet. look.mjs asks them. What one picture shows alone is for the reader.
//
//   換了樣子    One recording shows the same page several times. Dark, everything says the same and stands at the same place, and in
//               every picture of the same width a row with the same words, and a title whose list was not moved, keeps its height.
//   不在一條線  Things of one kind in the rows of one list stand on one line, at the start or at the end of their rows.
import assert from 'node:assert/strict'
import { box, holds } from './boxes.mjs'

/** What is pressed or filled in. */
export const controls = new Set([
  'Button', 'Toggle', 'TextField', 'SecureTextField', 'SearchField', 'SegmentedControl', 'DatePicker', 'Stepper', 'Picker',
  'PopUpButton', 'MenuButton',
])
/** What of ours has a shape of its own. */
export const ownShapes = new Set(['Avatar', 'Tag', 'Photo', 'Card', 'Notice', 'AttachmentThumbnail', 'CommentComposer'])
const bars = new Set(['NavigationBar', 'Toolbar', 'TabBar'])
const overlays = new Set(['Popover', 'Alert', 'Sheet', 'Menu'])
/** Things of one kind that belong together, so they are allowed to touch. */
const groups = new Set(['SegmentedControl', 'Stepper', 'Keyboard', 'DatePicker', 'Gallery', 'PhotoGrid'])
/** Noise of the measures, twice over. */
const slack = 1.6

export const middle = (one) => one.y + one.height / 2
const isSame = (a, b) => holds(a, b) && holds(b, a)
export const gapX = (a, b) => Math.max(a.x - b.right, b.x - a.right)
const gapY = (a, b) => Math.max(a.y - b.bottom, b.y - a.bottom)
/** Whether two things are at one place, or one in the other. */
const covers = (a, b) => gapX(a, b) < 0 && gapY(a, b) < 0 && gapX(a, b) * gapY(a, b) > Math.min(a.width * a.height, b.width * b.height) * 0.8
const isNear = (a, b) => Math.abs(a - b) <= slack

export function read({ system, own, screen }) {
  const things = []
  const edges = []
  const visit = (element, inside) => {
    const { type, label = '', value, identifier, isSelected, frame, children = [] } = element
    const here = { type, label, value, identifier, isSelected, ...box(frame), ...inside }
    if (type !== 'Other') things.push(here)
    // The scroll bar of a list begins where the bar above it ends, whether the edge is seen or not.
    // iOS names it twice.
    if (/^垂直捲軸/.test(label) && !edges.some((other) => isSame(here, other))) {
      edges.push({ ...here, of: inside.scrollers?.at(-1), isAtStart: element.value === '0%', isAtEnd: element.value === '100%' || / 1頁$/.test(label) })
    }
    const next = { ...inside, up: type === 'Other' ? inside.up : here }
    if (type === 'List' || type === 'ScrollView') next.scrollers = [...(inside.scrollers ?? []), here]
    if (type === 'Cell') next.cell = here
    if (type === 'List') next.list = here
    if (bars.has(type)) next.bar = here
    if (overlays.has(type)) next.overlay = here
    if (groups.has(type)) next.group = here
    children.forEach((one) => visit(one, next))
  }
  if (system) visit(system, {})
  const keyboard = things.find((one) => one.type === 'Keyboard' && one.height > 0)
  // The words that it offers are a low list above it, and the button for more of them reaches down to its keys. Passwords stand
  // in a low row that scrolls, once iOS has found them.
  const offers = keyboard && things.find((one) => one.type === 'ScrollView' && one.height < 60 && isNear(one.bottom, keyboard.y))
  const isOfKeyboard = (one) => keyboard && (one.y >= (offers ?? keyboard).y - 1 || (one.type === 'Button' && one.bottom > keyboard.y + 1) || (one.list && one.list.height < 60))
  const cells = things.filter((one) => one.type === 'Cell' && !isOfKeyboard(one))
  const ours = (own ?? []).filter((one) => one.frame).map(({ facts, frame }) => ({ type: facts.name, label: facts.label ?? '', facts, ...box(frame) }))
  for (const one of ours) {
    one.cell = cells.find((cell) => holds(cell, one))
    one.group = ours.find((group) => groups.has(group.type) && group !== one && holds(group, one))
  }
  const groupsOfOurs = ours.filter((one) => groups.has(one.type))
  for (const one of things) one.group ??= groupsOfOurs.find((group) => holds(group, one))
  // iOS does not name what a sheet or a menu covers. It names what somebody has written into a field as its value.
  const isNamed = (one) => one.label && things.some((other) => [other.label, other.value].some((words) => String(words ?? '').includes(one.label)) && covers(one, other))
  const texts = ours.filter((one) => one.type === 'Text' && one.label)
  const isCovered = texts.filter((one) => !isNamed(one)).length > texts.length / 4
  return { things: things.filter((one) => !isOfKeyboard(one)), hasKeyboard: Boolean(keyboard), edges, ours: ours.filter((one) => !isCovered || isNamed(one)), cells, screen: box(screen) }
}

// ── The rules

const sides = ['x', 'y', 'right', 'bottom']
const isOnScreen = (one, screen) => one.width > 1 && one.height > 1 && gapX(one, screen) < -1 && gapY(one, screen) < -1
/** What somebody sees or presses, in the order in which it is read out. Scroll bars and the words that a keyboard offers come and go. */
const shown = ({ things, screen }) => things.filter((one) => isOnScreen(one, screen) && !/捲軸/.test(one.label) && !['Window', 'Application'].includes(one.type)
  && !([one, one.list].some((list) => list?.type === 'List' && list.height < 60)))
/** The only thing in a button with a name: iOS reads the button, and now and then it makes one of both. */
const isSymbolOf = (one, all) => one.type === 'Image' && one.up?.type === 'Button' && one.up.label && !all.some((other) => other !== one && other.up === one.up)
const nameOf = (one) => String(one.label || one.identifier || '')
const kind = '換了樣子'

/** The page on which iOS shows a picture or a file. What is in it comes into the tree later than onto the screen. */
const isViewer = ({ things }) => things.some(({ identifier }) => identifier?.startsWith('QLOverlay'))

/** The first thing that a dark page says otherwise or has elsewhere. What follows is only moved by it. */
function inTheDark(light, dark) {
  const [a, b] = [shown(light), shown(dark)].map((all) => all.filter((one) => !isSymbolOf(one, all)))
  // What a button with a name holds is not read out, and iOS gives the symbol in it a name only now and then.
  const isInButton = ({ up }) => up && ((up.type === 'Button' && up.label) || isInButton(up))
  const says = (one) => one && [one.type, isInButton(one) ? '' : nameOf(one), one.value ?? '']
  // A symbol in a text has no name yet right after the app was opened: 「 草稿」, and then 「編輯 草稿」.
  const sameWords = (one, other) => one === other || [[one, other], [other, one]].some(([short, long]) => /^ ./.test(short) && long.endsWith(short))
  const isSaid = (one, other) => one && other && says(one).every((words, at) => sameWords(String(words), String(says(other)[at])))
  const index = b.concat(a.slice(b.length)).findIndex((_, at) => !isSaid(a[at], b[at]) || sides.some((side) => !isNear(a[at][side], b[at][side])))
  // What still loads in one picture has come in the other: that is the moment and not the appearance. It begins with the row that turns.
  const rowOf = (one) => (one?.type === 'Cell' ? one : one?.cell)
  const isLate = (all) => Boolean(rowOf(all[index])) && all.some(({ type, cell }) => type === 'ProgressView' && cell === rowOf(all[index]))
  if (index < 0 || isLate(a) !== isLate(b)) return []
  const [one, other] = [b[index] ?? { type: '沒有' }, a[index] ?? { type: '沒有' }]
  return [{ kind, a: one, b: { ...other, label: `${nameOf(other)} ${other.value ?? ''}，淺色時` }, by: Math.max(0, ...sides.map((side) => Math.abs(one[side] - other[side])).filter(Number.isFinite)) }]
}

/**
 * In three or more rows of a list the arrow or the control at their end, or the picture that begins those with such an end: one stands on
 * no line with another, while the others do. A photo and a symbol are two kinds: the photo fills its place, the symbol stands in a tile.
 */
function outOfLine(page) {
  const isEnd = ({ type, identifier }) => type !== 'Image' || /^chevron/.test(identifier)
  const all = shown(page).filter((one) => one.cell?.list && ['Image', 'Toggle', 'Switch', 'Slider', 'Stepper'].includes(one.type))
  const innermost = all.filter((one) => !all.some(({ up }) => up === one))
  const kindOf = (one) => {
    if (isEnd(one)) return `${one.type} ${one.identifier}`
    const own = innermost.filter(({ cell }) => cell === one.cell).toSorted((a, b) => a.x - b.x)
    return own[0] === one && isEnd(own.at(-1)) ? `before ${own.at(-1).type} ${one.identifier ? 'symbol' : 'photo'}` : `alone ${innermost.indexOf(one)}`
  }
  const lines = ({ x, width, right, cell }) => [x - cell.x, right - cell.x, x + width / 2 - cell.x]
  const isInLine = (one, other) => lines(one).some((at, index) => isNear(at, lines(other)[index]))
  const kinds = Map.groupBy(innermost, (one) => `${page.things.indexOf(one.cell.list)} ${kindOf(one)}`)
  return [...kinds.values()].flatMap((same) => {
    const [lone, ...more] = same.filter((one) => !same.some((other) => other !== one && isInLine(one, other)))
    if (same.length < 3 || !lone || more.length > 0) return []
    const other = same.find((one) => one !== lone)
    return [{ kind: '不在一條線', a: lone, b: other, by: lone.x - other.x }]
  })
}

/** What a row says: two rows with the same words are the same row. */
const saysOf = (cell, things) => things.filter((one) => one.cell === cell && one.label && !/捲軸/.test(one.label)).map(({ type, label, value }) => `${type} ${label} ${value ?? ''}`).join('/')

/** The title of a page whose list stands at its start, and a row with the same words, where the screen, the list and the letters are as wide. */
function resized(pages) {
  const seen = new Map()
  const found = []
  for (const { state, page } of pages.filter((one) => !/^(?:largest|accessibility)/.test(one.state))) {
    const { things, cells, edges, screen } = page
    const isAtStart = (bar) => !page.hasKeyboard && edges.some(({ of, isAtStart: is }) => is && of && Math.abs(of.x - bar.x) + Math.abs(of.width - bar.width) < 2)
    // iOS writes the title smaller above a second line.
    const titles = things.filter(({ type, bar, label }) => type === 'Text' && label?.trim() && bar?.type === 'NavigationBar' && isAtStart(bar))
      .map((one) => [[one.bar.x, one.bar.width, one.label, things.filter(({ type, bar }) => type === 'Text' && bar === one.bar).length], one])
    const rows = cells.filter(({ list }) => list).map((one) => [[one.list.x, one.list.width, one.x, one.width, saysOf(one, things)], one]).filter(([key]) => key.at(-1))
    const all = [...titles, ...rows].map(([key, one]) => [[screen.width, one.type, ...key].join('|'), one])
    for (const [key, one] of all) {
      if (all.filter(([other]) => other === key).length > 1) continue
      const first = seen.get(key)
      if (!first) seen.set(key, { ...one, state })
      else if (!isNear(first.height, one.height)) found.push({ kind, state, a: one, b: { ...first, label: `${first.state} 裡` }, by: one.height - first.height })
    }
  }
  return found
}

/**
 * @param pages Every picture of a recording: `{ state, page }`, the page as `read` gives it.
 * @param base The picture that is taken in the dark too.
 */
export function unlike({ pages, base = 'standard' }) {
  const light = pages.find(({ state }) => state === base)?.page
  return [...resized(pages), ...pages.flatMap(({ state, page }) =>
    [...(state === 'dark' && light && !isViewer(light) ? inTheDark(light, page) : []), ...outOfLine(page)].map((one) => ({ state, ...one })))]
}

export function selftest() {
  const node = (type, label, frame, ...children) => ({ type, label, frame, children })
  const bar = (x, ...more) => node('NavigationBar', '', [0, 62, 402, 54], node('Button', '取消', [x, 66, 36, 36]), ...more)
  const list = (heights, x, moved = '0%') => node('List', '', [0, 0, 402, 874], { ...node('Other', '垂直捲軸, 2頁', [390, 116, 12, 700]), value: moved }, ...heights.map((height, index) => (
    node('Cell', '', [16, 130 + index * 60, 370, height], node('Text', `場地 ${index}`, [36, 140 + index * 60, 80, 20]), node('Switch', '', [index === 1 ? x : 303, 140 + index * 60, 63, 28]))
  )))
  const pictures = (...all) => node('List', '', [0, 0, 402, 874], ...all.map(([x, size, identifier], index) => (
    node('Cell', '', [16, 130 + index * 60, 370, 52], { ...node('Image', '', [x, 140 + index * 60, size, size]), identifier },
      { ...node('Image', '', [357, 150 + index * 60, 7, 12]), identifier: 'chevron.forward' })
  )))
  const more = ([y, height, held]) => node('List', '', [0, 0, 402, 874], node('Cell', '', [16, y, 370, height], held))
  const page = (...children) => ({ page: read({ screen: [0, 0, 402, 874], system: node('Application', '', [0, 0, 402, 874], ...children) }) })
  const named = (words) => node('Button', '留言選項', [335, 159, 44, 44], node('Text', words, [335, 159, 44, 44]))
  const kinds = (given) => unlike(given).map((one) => one.kind)
  const [rows, save] = [list([52, 52, 52], 303), node('Button', '儲存', [346, 66, 36, 36])]
  const light = { state: 'standard', ...page(bar(20, save), rows) }
  const sends = (...symbol) => page(bar(20), node('Button', '傳送', [330, 812, 38, 28], ...symbol))
  const close = { ...node('Button', '關閉', [20, 66, 36, 36]), identifier: 'QLOverlayDoneButtonAccessibilityIdentifier' }
  const keyboard = node('Keyboard', '', [0, 590, 402, 226])
  const wrong = {
    '深色少了一顆': [{ pages: [light, { state: 'dark', ...page(bar(20), rows) }] }, kind],
    '深色的字換了': [{ pages: [{ state: 'standard', ...page(node('Text', '草稿', [300, 220, 60, 24])) }, { state: 'dark', ...page(node('Text', '編輯 草稿', [300, 220, 60, 24])) }] }, kind],
    '深色站在別的地方': [{ pages: [light, { state: 'dark', ...page(bar(24, save), rows) }] }, kind],
    '同一列換了高度': [{ pages: [light, { state: 'after', ...page(bar(20, save), list([52, 52, 80], 303)) }] }, kind],
    '一個開關不在一條線': [{ pages: [{ state: 'standard', ...page(bar(20), list([52, 52, 52], 280)) }] }, '不在一條線'],
    '一個符號不在一條線': [{ pages: [{ state: 'standard', ...page(bar(20), pictures([45, 28, 'fan'], [45, 28, 'leaf'], [51, 28, 'drill'])) }] }, '不在一條線'],
  }
  const right = {
    '照片跟小方塊裡的符號': { pages: [{ state: 'standard', ...page(bar(20), pictures([42, 45, ''], [45, 28, 'fan'], [45, 28, 'leaf'])) }] },
    '按鈕和它的符號併成一個': { pages: [{ state: 'standard', ...sends(node('Image', '向上', [330, 812, 38, 28])) }, { state: 'dark', ...sends() }] },
    '深色一樣': { pages: [light, { ...light, state: 'dark' }] },
    '深色時下一頁已經載入': { pages: [{ state: 'standard', ...page(more([354, 52, node('ProgressView', '正在載入項目', [36, 370, 20, 20])])) }, { state: 'dark', ...page(more([354, 86, node('Text', '場地 9', [36, 370, 80, 20])])) }] },
    '按鈕裡的符號沒有名字': { pages: [{ state: 'standard', ...page(bar(20), named('更多')) }, { state: 'dark', ...page(bar(20), named('')) }] },
    '符號剛打開時還沒有名字': { pages: [{ state: 'standard', ...page(node('Text', ' 草稿', [300, 220, 60, 24])) }, { state: 'dark', ...page(node('Text', '編輯 草稿', [300, 220, 60, 24])) }] },
    '鍵盤上面多了密碼': { pages: [{ state: 'standard', ...page(keyboard) }, { state: 'dark', ...page(keyboard, node('ScrollView', '', [0, 546, 402, 44]), node('Button', '密碼', [140, 546, 120, 44])) }] },
    'iOS 看圖片的那一頁，圖片還沒進來': { pages: [{ state: 'standard', ...page(close) }, { state: 'dark', ...page(close, node('Image', '', [0, 286, 402, 301])) }] },
    '捲過，標題變小': { pages: [light, { state: 'scrolled', ...page(bar(20, save), list([52, 52, 52], 303, '30%')) }] },
  }
  for (const [name, [given, says]] of Object.entries(wrong)) assert.deepEqual(kinds(given), [says], name)
  for (const [name, given] of Object.entries(right)) assert.deepEqual(kinds(given), [], name)
}
