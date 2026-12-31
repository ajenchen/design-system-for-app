// What is the same stays the same, on every recorded screen. Four rules, and none of them knows a component, a product or a page, so
// they also hold for a screen that nobody has thought of yet. look.mjs asks them, and has the rules that need the picture.
//
//   換了樣子    One recording shows the same page several times. Dark, everything says the same and stands at the same place. In
//               every picture of the same width a row with the same words, and a title whose list was not moved, keeps its height.
//               On an iPad or an iPhone Duo what is pressed is called what it is called on the iPhone at the same step.
//   不在一條線  Things of one kind in the rows of one list stand on one line, at the start or at the end of their rows.
//   疊在一起    Two controls, pictures or tags have no place in common, and nothing that is there while somebody types lies below the keys.
//   出去的路    The way back, 「取消」 and 「關閉」 stand before everything else in their bar: on top where it stands at the side, and in
//               the first half otherwise.
import assert from 'node:assert/strict'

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

export const box = ([x, y, width, height]) => ({ x, y, width, height, right: x + width, bottom: y + height })
export const middle = (one) => one.y + one.height / 2
export const holds = (a, b, room = 1.5) =>
  a.x <= b.x + room && a.y <= b.y + room && a.right >= b.right - room && a.bottom >= b.bottom - room
export const isSame = (a, b) => holds(a, b) && holds(b, a)
export const gapX = (a, b) => Math.max(a.x - b.right, b.x - a.right)
export const gapY = (a, b) => Math.max(a.y - b.bottom, b.y - a.bottom)
/** Whether two things are at one place, or one in the other. */
export const covers = (a, b) => gapX(a, b) < 0 && gapY(a, b) < 0
  && gapX(a, b) * gapY(a, b) > Math.min(a.width * a.height, b.width * b.height) * 0.8
const isNear = (a, b) => Math.abs(a - b) <= slack

export function read({ system, own, rows, screen }) {
  const things = []
  const edges = []
  const visit = (element, inside) => {
    const { type, label = '', value, identifier, frame, children = [] } = element
    const here = { type, label, value, identifier, ...box(frame), ...inside }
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
    if (type === 'ScrollView') next.scroll = here
    children.forEach((one) => visit(one, next))
  }
  if (system) visit(system, {})
  // The words that the keyboard offers are a low list above it, and the button for more of them reaches down to its keys.
  const keyboard = things.find((one) => one.type === 'Keyboard' && one.height > 0)
  const offers = keyboard && things.find((one) => one.type === 'List' && one.height < 60 && Math.abs(one.bottom - keyboard.y) < 60)
  const isOfKeyboard = (one) => keyboard && (one.y >= keyboard.y - 1 || (one.type === 'Button' && one.bottom > keyboard.y + 1) || (one.list && one.list.height < 60))
  const isKey = (one) => one && (one.type === 'Keyboard' || one.identifier === 'dictation' || /^(?:下一個鍵盤|聽寫|更多建議)$/.test(one.label) || isKey(one.up))
  const cells = things.filter((one) => one.type === 'Cell' && !isOfKeyboard(one))
  const ours = (own ?? []).filter((one) => one.frame).map(({ facts, frame }) => ({ type: facts.name, label: facts.label ?? '', facts, ...box(frame) }))
  for (const one of ours) {
    one.isOwn = true
    one.cell = cells.find((cell) => holds(cell, one))
    one.group = ours.find((group) => groups.has(group.type) && group !== one && holds(group, one))
  }
  const groupsOfOurs = ours.filter((one) => groups.has(one.type))
  for (const one of things) one.group ??= groupsOfOurs.find((group) => holds(group, one))
  // iOS does not name what a sheet or a menu covers.
  // It names what somebody has written into a field as its value.
  const isNamed = (one) => one.label && things.some((other) => [other.label, other.value].some((words) => String(words ?? '').includes(one.label)) && covers(one, other))
  const texts = ours.filter((one) => one.type === 'Text' && one.label)
  const isCovered = texts.filter((one) => !isNamed(one)).length > texts.length / 4
  return {
    // iOS puts keys of its own beside the keyboard.
    behind: things.filter((one) => keyboard && one.bottom > (offers ?? keyboard).y + 1 && !isKey(one)), things: things.filter((one) => !isOfKeyboard(one)), edges,
    ours: ours.filter((one) => !isCovered || isNamed(one)),
    // A list in the middle may cut a name that can be read in full elsewhere: 「一列的排法」 in Layout.spec.md.
    mayBeCut: (rows ?? []).filter(({ placement }) => placement === 'centered').flatMap(({ parts }) => parts)
      .filter(({ kind }) => ['name', 'note'].includes(kind)).map(({ frame }) => box(frame)),
    // What is written through these is paler, or not seen at all.
    onTop: [keyboard, offers, ...ours.filter((one) => one.type === 'CommentComposer' && !one.cell)].filter(Boolean),
    cells, screen: box(screen),
  }
}

// ── The rules

const sides = ['x', 'y', 'right', 'bottom']
const isOnScreen = (one, screen) => one.width > 1 && one.height > 1 && gapX(one, screen) < -1 && gapY(one, screen) < -1
/** What somebody sees or presses, in the order in which it is read out. Scroll bars and the words that a keyboard offers come and go. */
const shown = ({ things, screen }) => things.filter((one) => isOnScreen(one, screen) && !/捲軸/.test(one.label) && !['Window', 'Application'].includes(one.type)
  && !([one, one.list].some((list) => list?.type === 'List' && list.height < 60)))
const nameOf = (one) => String(one.label || one.identifier || '')
/** The words with their numbers left out: how many there are can be another moment. */
const words = (text) => text.replace(/\d+/g, '#')
const isInBar = ({ bar, cell }) => ['NavigationBar', 'Toolbar'].includes(bar?.type) && !cell
const isBack = ({ identifier, label, x, width }) => identifier === 'BackButton' || (x <= 24 && width >= 40 && width <= 48 && !['取消', '關閉', '完成'].includes(label))
const kind = '換了樣子'

/** The first thing that a dark page says otherwise or has elsewhere. What follows is only moved by it. */
function inTheDark(light, dark) {
  const [a, b] = [shown(light), shown(dark)]
  const says = (one) => one && [one.type, nameOf(one), one.value ?? ''].join(' ')
  const index = b.concat(a.slice(b.length)).findIndex((_, at) => says(a[at]) !== says(b[at]) || sides.some((side) => !isNear(a[at][side], b[at][side])))
  if (index < 0) return []
  const [one, other] = [b[index] ?? { type: '沒有' }, a[index] ?? { type: '沒有' }]
  return [{ kind, a: one, b: { ...other, label: `${nameOf(other)} ${other.value ?? ''}，淺色時` }, by: Math.max(0, ...sides.map((side) => Math.abs(one[side] - other[side])).filter(Number.isFinite)) }]
}

/**
 * What is pressed, or waited for, has another name than on the iPhone at the same step, or is not there. iOS makes a button of the
 * search field, puts the others away while somebody searches, and behind 「⋯」 where it has no room, but never the way out. Which rows are
 * seen beside each other is another matter.
 */
function onAnotherDevice(page, phone, known) {
  const named = (of) => shown(of).filter((one) => (controls.has(one.type) && one.type !== 'SearchField' || one.type === 'ProgressView') && one.label && !(one.cell && one.width > one.cell.width - 44) && !(isInBar(one) && isBack(one)) && !/側邊欄$|^搜尋$/.test(one.label))
  const [here, there] = [named(page), named(phone)]
  const isLike = (one) => (other) => other.type === one.type && words(other.label) === words(one.label)
  const news = here.filter((one) => !there.some(isLike(one)) && !known.has(`${one.type} ${words(one.label)}`))
  const gone = there.filter((one) => !page.things.some(isLike(one)))
  const say = (one, other) => ({ kind, a: one, b: { ...other, label: `${other.label ?? '返回'}，iPhone 上` }, by: 0 })
  const isAlike = (one, other) => one.type === other.type && isInBar(one) === isInBar(other) && !one.cell === !other.cell && !one.bar === !other.bar
  if (news.length === 1 && gone.length === 1 && isAlike(news[0], gone[0])) return [say(news[0], gone[0])]
  if ([page, phone].some(({ things }) => things.some(({ label }) => label === '清除文字'))) return []
  const hasOverflow = page.things.some(({ identifier }) => identifier === 'BottomOverflowBarButtonItem')
  const isLost = page.screen.width < 600 && shown(phone).some((one) => isInBar(one) && isBack(one)) && !shown(page).some((one) => isInBar(one) && isBack(one))
  return [...gone.filter((one) => isInBar(one) && (!hasOverflow || ['取消', '完成', '關閉'].includes(one.label))), ...(isLost ? [{ type: 'Button' }] : [])].map((one) => say({ type: '沒有' }, one))
}

/** iOS lets the tabs at the side of an iPhone Duo touch, and the sidebar of an iPad lies above the bar of the next column. */
function onEachOther(page) {
  const all = [...shown(page).filter((one) => controls.has(one.type)), ...page.ours.filter((one) => ownShapes.has(one.type) && isOnScreen(one, page.screen))].filter((one) => !one.cell && !one.group)
  const isIn = (one, other) => one && (one === other || isIn(one.up, other))
  // What is ours is not in the tree of iOS. It scrolls below the bars.
  const isPart = (a, b) => (a.isOwn || b.isOwn ? holds(a, b) || holds(b, a) || a.bar || b.bar : isIn(a, b) || isIn(b, a))
  const mayMeet = (a, b) => isPart(a, b) || a.overlay !== b.overlay || (a.label && a.label === b.label) || (a.bar !== b.bar && a.bar?.type === b.bar?.type)
    || (a.width === b.width && a.height === b.height && (a.x === b.x || a.y === b.y))
  const lies = (a, b) => gapX(a, b) < -2 && gapY(a, b) < -2
  // What stands in a bar of iOS stays below the keyboard, and so does what scrolls. The rest is there to be used while somebody types.
  const keys = page.onTop.filter(({ isOwn }) => !isOwn)
  return [
    ...all.flatMap((a, index) => all.slice(index + 1).filter((b) => lies(a, b) && !mayMeet(a, b)).map((b) => [a, b])),
    ...page.behind.filter((one) => controls.has(one.type) && !one.bar && !one.scrollers).flatMap((one) => keys.filter((other) => lies(one, other)).slice(0, 1).map((other) => [one, other])),
  ].map(([a, b]) => ({ kind: '疊在一起', a, b, by: Math.max(gapX(a, b), gapY(a, b)) }))
}

function wayOut(page, isMirrored) {
  const all = shown(page).filter((one) => one.type === 'Button' && isInBar(one))
  return all.filter((one) => one.identifier === 'BackButton' || ['取消', '關閉', '返回'].includes(one.label)).flatMap((one) => {
    const above = all.find((other) => other.bar === one.bar && isNear(other.x, one.x) && isNear(other.width, one.width) && other.y < one.y - 1)
    // The cross that puts something away may stand at either end, as in a search.
    const isLate = !isMirrored && one.bar.type === 'NavigationBar' && one.label !== '關閉' && one.x - one.bar.x > one.bar.width / 2
    return above || isLate ? [{ kind: '出去的路', a: one, b: above ?? one.bar, by: above ? one.y - above.y : one.x - one.bar.x }] : []
  })
}

/**
 * In three or more rows of a list the arrow or the control at their end, or the picture that begins those with such an end: one stands on
 * no line with another, while the others do.
 */
function outOfLine(page) {
  const isEnd = ({ type, identifier }) => type !== 'Image' || /^chevron/.test(identifier)
  const all = shown(page).filter((one) => one.cell?.list && ['Image', 'Toggle', 'Switch', 'Slider', 'Stepper'].includes(one.type))
  const innermost = all.filter((one) => !all.some(({ up }) => up === one))
  const kindOf = (one) => {
    if (isEnd(one)) return `${one.type} ${one.identifier}`
    const own = innermost.filter(({ cell }) => cell === one.cell).toSorted((a, b) => a.x - b.x)
    return own[0] === one && isEnd(own.at(-1)) ? `before ${own.at(-1).type}` : `alone ${innermost.indexOf(one)}`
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
    const { things, cells, edges, screen, onTop } = page
    const isAtStart = (bar) => !onTop.some(({ type }) => type === 'Keyboard') && edges.some(({ of, isAtStart: is }) => is && of && Math.abs(of.x - bar.x) + Math.abs(of.width - bar.width) < 2)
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
 * @param pages Every picture of one recording: `{ state, page }`, the page as `read` gives it.
 * @param base The picture that is taken in the dark too.
 * @param phone The pictures of the same steps on the iPhone, when this is another device.
 */
export function unlike({ pages, base = 'standard', phone = [] }) {
  const of = (list, wanted) => list.find(({ state }) => state === wanted)?.page
  const known = new Set(phone.flatMap(({ page }) => page.things.map((one) => `${one.type} ${words(one.label)}`)))
  return [...resized(pages), ...pages.flatMap(({ state, page }) => [
    ...(state === 'dark' && of(pages, base) ? inTheDark(of(pages, base), page) : []),
    ...(of(phone, state) ? onAnotherDevice(page, of(phone, state), known) : []),
    ...onEachOther(page), ...wayOut(page, state === 'mirrored'), ...outOfLine(page),
  ].map((one) => ({ state, ...one })))]
}

export function selftest() {
  const node = (type, label, frame, ...children) => ({ type, label, frame, children })
  const bar = (x, ...more) => node('NavigationBar', '', [0, 62, 402, 54], node('Button', '取消', [x, 66, 36, 36]), ...more)
  const list = (heights, x, moved = '0%') => node('List', '', [0, 0, 402, 874], { ...node('Other', '垂直捲軸, 2頁', [390, 116, 12, 700]), value: moved }, ...heights.map((height, index) => (
    node('Cell', '', [16, 130 + index * 60, 370, height], node('Text', `場地 ${index}`, [36, 140 + index * 60, 80, 20]), node('Switch', '', [index === 1 ? x : 303, 140 + index * 60, 63, 28]))
  )))
  const page = (...children) => ({ page: read({ screen: [0, 0, 402, 874], system: node('Application', '', [0, 0, 402, 874], ...children) }) })
  const kinds = (given) => unlike({ phone: [], ...given }).map((one) => one.kind)
  const [rows, save] = [list([52, 52, 52], 303), node('Button', '儲存', [346, 66, 36, 36])]
  const [light, typing] = [{ state: 'standard', ...page(bar(20, save), rows) }, [node('Keyboard', '', [0, 585, 402, 231])]]
  const wrong = {
    '深色少了一顆': [{ pages: [light, { state: 'dark', ...page(bar(20), rows) }] }, kind],
    '深色站在別的地方': [{ pages: [light, { state: 'dark', ...page(bar(24, save), rows) }] }, kind],
    '同一列換了高度': [{ pages: [light, { state: 'after', ...page(bar(20, save), list([52, 52, 80], 303)) }] }, kind],
    'iPad 上叫別的': [{ pages: [{ state: 'standard', ...page(bar(20, node('Button', 'checkmark', [346, 66, 36, 36])), rows) }], phone: [light] }, kind],
    'iPad 上沒有': [{ pages: [{ state: 'standard', ...page(bar(20), rows) }], phone: [light] }, kind],
    '一個開關不在一條線': [{ pages: [{ state: 'standard', ...page(bar(20), list([52, 52, 52], 280)) }] }, '不在一條線'],
    '兩顆疊在一起': [{ pages: [{ state: 'standard', ...page(bar(20), node('Button', '借用', [100, 700, 80, 44]), node('TextField', '', [150, 700, 200, 40])) }] }, '疊在一起'],
    '鍵盤蓋住': [{ pages: [{ state: 'typing', ...page(bar(20), node('Button', '傳送', [342, 600, 38, 28]), ...typing) }] }, '疊在一起'],
    '取消在後面': [{ pages: [{ state: 'standard', ...page(bar(346)) }] }, '出去的路'],
    '旁邊的返回不在最上面': [{ pages: [{ state: 'standard', ...page(node('Toolbar', '', [0, 0, 402, 874], node('Button', '分享', [350, 80, 38, 38]), { ...node('Button', '', [350, 140, 38, 38]), identifier: 'BackButton' })) }] }, '出去的路'],
  }
  const right = {
    '深色一樣': { pages: [light, { ...light, state: 'dark' }] },
    '捲過，標題變小': { pages: [light, { state: 'scrolled', ...page(bar(20, save), list([52, 52, 52], 303, '30%')) }] },
    '收進「⋯」': { pages: [{ state: 'standard', ...page(bar(20, { ...node('Button', '更多', [346, 66, 36, 36]), identifier: 'BottomOverflowBarButtonItem' }), rows) }], phone: [light, { state: 'other', ...page(node('Button', '更多', [346, 66, 36, 36])) }] },
    '鍵盤自己的鍵': { pages: [{ state: 'typing', ...page(bar(20), node('Button', '下一個鍵盤', [20, 800, 60, 60]), ...typing) }] },
  }
  for (const [name, [given, says]] of Object.entries(wrong)) assert.deepEqual(kinds(given), [says], name)
  for (const [name, given] of Object.entries(right)) assert.deepEqual(kinds(given), [], name)
}
