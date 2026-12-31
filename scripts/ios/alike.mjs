// What is the same stays the same, on every recorded screen. Five rules, and none of them knows a component, a product or a page, so
// they also hold for a screen that nobody has thought of yet. look.mjs asks them, and has the rules that need the picture.
//
//   換了樣子    One recording shows the same page several times. Dark, everything says the same and stands at the same place. In
//               every picture of the same width a row with the same words, and a title whose list was not moved, keeps its height.
//               On an iPad or an iPhone Duo what is pressed is called what it is called on the iPhone at the same step. With larger text every
//               word outside of a bar is larger, and who only turns or folds the device finds what was written.
//   說的不一樣  What a page says of itself in two places agrees: the title and the row that is chosen beside it, how many are chosen, for
//               what was searched, how far something is, whether it is loading or empty, by what it is sorted, whose button it is.
//   不在一條線  Things of one kind in the rows of one list stand on one line, at the start or at the end of their rows.
//   疊在一起    Two controls, pictures or tags have no place in common, nothing that is there while somebody types lies below the keys, and
//               no word below the camera of an iPhone that lies on its side.
//   出去的路    The way back, 「取消」 and 「關閉」 stand before everything else in their bar: on top where it stands at the side, and in
//               the first half otherwise.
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
  // What a button with a name holds is not read out, and iOS gives the symbol in it a name only now and then.
  const isInButton = ({ up }) => up && ((up.type === 'Button' && up.label) || isInButton(up))
  const says = (one) => one && [one.type, isInButton(one) ? '' : nameOf(one), one.value ?? ''].join(' ')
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
  // The button that takes a photo away stands on its corner, and the photos of a field scroll out of it at its side.
  const isOfPhoto = (a, b) => b.type === 'AttachmentThumbnail' && (a.type === 'Button' ? a.label.includes(b.label) : a.type === 'CommentComposer' && a.y < b.y && a.bottom > b.bottom)
  const removes = (a, b) => a.type === 'CommentComposer' && b.type === 'Button' && page.ours.some((photo) => isOfPhoto(b, photo) && isOfPhoto(a, photo))
  const mayMeet = (a, b) => isPart(a, b) || [[a, b], [b, a]].some((pair) => isOfPhoto(...pair) || removes(...pair)) || a.overlay !== b.overlay || (a.label && a.label === b.label) || (a.bar !== b.bar && a.bar?.type === b.bar?.type)
    || (a.width === b.width && a.height === b.height && (a.x === b.x || a.y === b.y))
  const lies = (a, b) => gapX(a, b) < -2 && gapY(a, b) < -2
  // What stands in a bar of iOS stays below the keyboard, and so does what scrolls. The rest is there to be used while somebody types.
  const keys = page.onTop.filter(({ isOwn }) => !isOwn)
  return [
    ...all.flatMap((a, index) => all.slice(index + 1).filter((b) => lies(a, b) && !mayMeet(a, b)).map((b) => [a, b])),
    ...page.behind.filter((one) => controls.has(one.type) && !one.bar && !one.scrollers).flatMap((one) => keys.filter((other) => lies(one, other)).slice(0, 1).map((other) => [one, other])),
    ...belowCamera(page),
  ].map(([a, b]) => ({ kind: '疊在一起', a, b, by: Math.max(gapX(a, b), gapY(a, b)) }))
}

/** An iPhone on its side keeps 62 at both ends for the camera. What scrolls goes below it at the top, never at the side. */
const belowCamera = (page) => (page.screen.width < page.screen.height || page.screen.height > 450 ? [] : shown(page)
  .filter((one) => one.type === 'Text' && !one.bar && !one.overlay && (one.x < 58 || one.right > page.screen.width - 58))
  .map((one) => [one, { type: '相機', ...box([one.x < 58 ? 0 : page.screen.width - 58, 0, 58, page.screen.height]) }]))

// What a page says of itself.

const nothingThere = /^(?:沒有|找不到|無法)/
/** 3月10日 is 310, 5件 is 5. What is no number is not compared. */
const numberOf = (text) => (/^\d+月\d+日/.test(text) ? Number(text.replace(/(\d+)月(\d+)日.*/, (_, month, day) => month * 100 + Number(day))) : parseFloat(text))

function saysOtherwise(page) {
  const all = shown(page)
  const of = (...types) => all.filter(({ type }) => types.includes(type))
  const texts = of('Text')
  const wordsOf = (cell) => texts.filter((one) => one.cell === cell).map(({ label }) => label)
  const namesOf = (cell) => wordsOf(cell).filter((words) => words.length > 2 && !/^\d/.test(words))
  const found = []
  const say = (a, b, label) => found.push({ kind: '說的不一樣', a, b: { ...b, label }, by: 0 })

  // The same person can be in two groups of one list.
  const chosen = [...new Map(page.cells.filter((cell) => cell.isSelected || page.things.some((one) => one.cell === cell && (one.isSelected || one.label === '已選取'))).map((cell) => [wordsOf(cell).join(), cell])).values()]
  const [row] = chosen
  const titles = chosen.length === 1 && page.screen.width >= 600 ? texts.filter(({ bar, x, label }) => bar?.type === 'NavigationBar' && x > row.right && label) : []
  if (titles.length > 0 && wordsOf(row).length > 0 && !titles.some(({ label }) => wordsOf(row).some((one) => one.includes(label) || label.includes(one)))) say(titles[0], row, `選了${wordsOf(row)[0]}`)

  for (const one of texts) {
    const count = /^已選取? ?(\d+)/.exec(one.label)?.[1]
    if (count && chosen.length > count) say(one, row, `選了 ${chosen.length} 個`)
    const searched = /「([^」]+)」的(?:搜尋)?結果/.exec(one.label)?.[1]
    const field = of('SearchField')[0]
    if (searched && field && field.value !== searched) say(one, field, field.value)
  }
  for (const one of of('ProgressView')) {
    const empty = !one.cell && [one, ...texts.filter(({ cell }) => !cell)].find(({ label }) => nothingThere.test(label))
    if (empty) say(one, empty, `${empty.label}，還在載入`)
    const share = texts.filter(({ cell, group }) => cell === one.cell && group === one.group).find(({ label }) => /\d%/.test(label))
    if (/%$/.test(one.value) && share && Math.abs(parseFloat(/[\d.]+(?=%)/.exec(share.label)[0]) - parseFloat(one.value)) > 1) say(share, one, one.value)
  }
  for (const one of of('TabBar', 'SegmentedControl')) {
    const parts = of('Button').filter((part) => holds(one, part) && !part.cell === !one.cell)
    const on = parts.filter(({ isSelected }) => isSelected).length
    if (parts.length > 1 && on !== 1) say(one, parts[0], `${on} 個選了`)
  }
  for (const one of of('Button')) {
    if (/^0 ?個/.test(one.value)) say(one, one, '沒有新的，不放標記')
    if (/^再試一次/.test(one.label) && !all.some(({ label, value }) => /無法|未|沒有網路|離線|中斷/.test(`${label} ${value ?? ''}`))) say(one, { type: '這一頁' }, '沒有說什麼失敗了')
    const own = one.cell ? namesOf(one.cell) : []
    const other = own.length > 0 && page.cells.filter(({ list }) => list === one.cell.list).flatMap(namesOf).find((words) => !own.includes(words) && one.label.includes(words))
    if (other && !own.some((words) => one.label.includes(words) || words.includes(other))) say(one, one.cell, `那是${other}的`)
    const arrow = page.things.find(({ up, type, identifier }) => up === one && type === 'Image' && /^chevron\.(?:up|down)$/.test(identifier))
    const column = arrow ? texts.filter(({ cell, x }) => cell && cell !== one.cell && x - one.x > 0 && x - one.x < 16).toSorted((a, b) => a.y - b.y) : []
    const wrong = column.find((text, index) => index > 0 && (numberOf(text.label) - numberOf(column[index - 1].label)) * (arrow.identifier === 'chevron.up' ? 1 : -1) < 0)
    if (wrong) say(one, wrong, `${wrong.label}，不照順序`)
  }
  for (const one of page.things.filter(({ type }) => type === 'Popover').filter((one) => isOnScreen(one, page.screen))) {
    const from = all.filter((other) => other.overlay !== one && other !== one && (controls.has(other.type) || other.type === 'Cell')).map((other) => Math.max(gapX(other, one), gapY(other, one)))
    if (from.length > 0 && Math.min(...from) > 30) say(one, { type: '箭頭' }, '指的地方沒有東西')
  }
  // After a list has moved iOS writes the title small.
  for (const one of of('NavigationBar')) {
    const list = page.edges.find(({ of: list, isAtStart, isAtEnd }) => list && !isAtStart && !isAtEnd && Math.abs(list.x - one.x) < 2)
    if (list && one.height > 90) say(one, list, `捲到 ${list.value}，標題還是大的`)
  }
  for (const one of of('Image')) if (/^(?:chevron|arrow)(?:\.compact)?\.(?:left|right)$/.test(one.identifier)) say(one, one, '從右到左時不會翻過來')
  return found
}

/** The words of a row or a page at the largest size, beside the same words at the usual one. */
function notLarger(usual, large) {
  const wordsIn = (page) => shown(page).filter(({ type, bar, overlay, up, label }) => type === 'Text' && !bar && !overlay && up?.type !== 'Button' && label)
  const before = Map.groupBy(wordsIn(usual), ({ label }) => label)
  return wordsIn(large).filter(({ label, height }) => before.get(label)?.every((one) => height <= one.height + 1))
    .map((one) => ({ kind, a: one, b: { ...before.get(one.label)[0], label: '一般字級時一樣大' }, by: 0 }))
}

/** What stood in the fields before somebody only turned or folded the device. */
function lostByTurning(before, after) {
  const written = (page) => page.things.filter(({ type, value }) => ['TextField', 'TextEditor'].includes(type) && value).map(({ value }) => value)
  const [here, there] = [written(after), written(before)]
  const lost = here.length < there.length ? undefined : there.find((value) => !here.includes(value))
  return lost ? [{ kind, a: { type: 'TextEditor', label: lost.slice(-20) }, b: { type: '轉過以後', label: '不見了' }, by: 0 }] : []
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
 * @param steps How a flow gets to each picture: `{ from, action }`.
 */
export function unlike({ pages, base = 'standard', phone = [], steps = {} }) {
  const of = (list, wanted) => list.find(({ state }) => state === wanted)?.page
  const known = new Set(phone.flatMap(({ page }) => page.things.map((one) => `${one.type} ${words(one.label)}`)))
  return [...resized(pages), ...pages.flatMap(({ state, page }) => [
    ...(state === 'dark' && of(pages, base) ? inTheDark(of(pages, base), page) : []),
    ...(of(phone, state) ? onAnotherDevice(page, of(phone, state), known) : []),
    ...(state === 'largest' && of(pages, base) ? notLarger(of(pages, base), page) : []),
    ...(/^(?:再?摺|打開手機|把手機)/.test(steps[state]?.action) && of(pages, steps[state].from) ? lostByTurning(of(pages, steps[state].from), page) : []),
    ...saysOtherwise(page), ...onEachOther(page), ...wayOut(page, state === 'mirrored'), ...outOfLine(page),
  ].map((one) => ({ state, ...one })))]
}

export function selftest() {
  const node = (type, label, frame, ...children) => ({ type, label, frame, children })
  const bar = (x, ...more) => node('NavigationBar', '', [0, 62, 402, 54], node('Button', '取消', [x, 66, 36, 36]), ...more)
  const list = (heights, x, moved = '0%') => node('List', '', [0, 0, 402, 874], { ...node('Other', '垂直捲軸, 2頁', [390, 116, 12, 700]), value: moved }, ...heights.map((height, index) => (
    node('Cell', '', [16, 130 + index * 60, 370, height], node('Text', `場地 ${index}`, [36, 140 + index * 60, 80, 20]), node('Switch', '', [index === 1 ? x : 303, 140 + index * 60, 63, 28]))
  )))
  const page = (...children) => ({ page: read({ screen: [0, 0, 402, 874], system: node('Application', '', [0, 0, 402, 874], ...children) }) })
  const withOurs = (own, ...children) => ({ page: read({ screen: [0, 0, 402, 874], system: node('Application', '', [0, 0, 402, 874], ...children), own: own.map(([name, label, frame]) => ({ facts: { name, label }, frame })) }) })
  const named = (words) => node('Button', '留言選項', [335, 159, 44, 44], node('Text', words, [335, 159, 44, 44]))
  const field = [['CommentComposer', '留言', [67, 215, 319, 310]], ['AttachmentThumbnail', '樓梯', [290, 222, 206, 155]]]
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
    '叉叉壓在別的照片上': [{ pages: [{ state: 'standard', ...withOurs(field, bar(20), node('Button', '移除壞掉的燈', [270, 230, 44, 44])) }] }, '疊在一起'],
    '鍵盤蓋住': [{ pages: [{ state: 'typing', ...page(bar(20), node('Button', '傳送', [342, 600, 38, 28]), ...typing) }] }, '疊在一起'],
    '取消在後面': [{ pages: [{ state: 'standard', ...page(bar(346)) }] }, '出去的路'],
    '旁邊的返回不在最上面': [{ pages: [{ state: 'standard', ...page(node('Toolbar', '', [0, 0, 402, 874], node('Button', '分享', [350, 80, 38, 38]), { ...node('Button', '', [350, 140, 38, 38]), identifier: 'BackButton' })) }] }, '出去的路'],
  }
  const right = {
    '深色一樣': { pages: [light, { ...light, state: 'dark' }] },
    '按鈕裡的符號沒有名字': { pages: [{ state: 'standard', ...page(bar(20), named('更多')) }, { state: 'dark', ...page(bar(20), named('')) }] },
    '捲到旁邊的照片和它的叉叉': { pages: [{ state: 'standard', ...withOurs(field, bar(20), node('Button', '移除樓梯', [368, 206, 44, 44])) }] },
    '捲過，標題變小': { pages: [light, { state: 'scrolled', ...page(bar(20, save), list([52, 52, 52], 303, '30%')) }] },
    '收進「⋯」': { pages: [{ state: 'standard', ...page(bar(20, { ...node('Button', '更多', [346, 66, 36, 36]), identifier: 'BottomOverflowBarButtonItem' }), rows) }], phone: [light, { state: 'other', ...page(node('Button', '更多', [346, 66, 36, 36])) }] },
    '鍵盤自己的鍵': { pages: [{ state: 'typing', ...page(bar(20), node('Button', '下一個鍵盤', [20, 800, 60, 60]), ...typing) }] },
  }
  for (const [name, [given, says]] of Object.entries(wrong)) assert.deepEqual(kinds(given), [says], name)
  for (const [name, given] of Object.entries(right)) assert.deepEqual(kinds(given), [], name)

  // One page that is right, and what it says when one word of it is another: each line has what stands there and what stands there instead.
  const text = (label, x, y, height = 20) => node('Text', label, [x, y, 80, height])
  const told = (more, state = 'standard') => (change = []) => {
    const wide = [0, 0, 834, 1210]
    const tree = JSON.stringify(node('Application', '', wide, ...more)).replace(change[0] ?? '', () => change[1] ?? '')
    return { state, page: read({ screen: wide, system: JSON.parse(tree) }) }
  }
  const row = (y, isSelected, ...parts) => ({ ...node('Cell', '', [16, y, 370, 52], ...parts), isSelected })
  const names = [['露營燈', '3月6日'], ['投影機', '3月17日']]
  const arrow = { ...node('Image', '', [110, 210, 11, 6]), identifier: 'chevron.up' }
  const pages = {
    chosen: [[node('NavigationBar', '', [400, 24, 434, 54], text('投影機', 500, 40)), node('List', '', [0, 0, 400, 1210], row(100, false, text('露營燈', 36, 110)), row(152, true, text('投影機', 36, 160))), text('已選 1 個', 420, 200)],
      [['"投影機","frame":[500', '"露營燈","frame":[500'], ['已選 1', '已選 0']]],
    searched: [[{ ...node('SearchField', '搜尋', [16, 1100, 300, 44]), value: '帳篷' }, text('沒有「帳篷」的結果', 200, 500)], [['"value":"帳篷"', '"value":"投影機"']]],
    loading: [[node('ProgressView', '正在載入', [400, 500, 40, 40]), node('Popover', '', [100, 700, 288, 190]), node('Button', '刪除', [120, 900, 200, 44])], [['正在載入', '沒有工作'], ['[100,700', '[100,200']]],
    tabs: [[node('TabBar', '', [0, 1100, 834, 80], { ...node('Button', '借用', [100, 1110, 90, 54]), isSelected: true, value: '3個項目' }, node('Button', '我的', [200, 1110, 90, 54]))], [['3個項目', '0個項目'], ['"isSelected":true,', '']]],
    failed: [[text('無法載入工作', 300, 500), node('Button', '再試一次', [300, 560, 120, 50])], [['無法載入', '沒有符合的']]],
    sorted: [[node('List', '', [0, 200, 834, 900], node('Cell', '', [0, 200, 834, 40], node('Button', '歸還日', [40, 204, 100, 30], arrow)), ...names.map(([name, day], index) => node('Cell', '', [0, 240 + index * 52, 834, 52], text(day, 50, 250 + index * 52), text(name, 300, 250 + index * 52),
      node('Button', `取消${name}`, [700, 250 + index * 52, 44, 44]))))], [['3月17日', '3月1日'], ['取消投影機', '取消露營燈'], ['chevron.up', 'chevron.down']]],
  }
  for (const [name, [more, changes]] of Object.entries(pages)) {
    assert.deepEqual(kinds({ pages: [told(more)()] }), [], name)
    for (const change of changes) assert.deepEqual(kinds({ pages: [told(more)(change)] }), ['說的不一樣'], change.join(' → '))
  }
  const written = [{ ...node('TextEditor', '', [16, 200, 370, 200]), value: '寫到一半' }, text('說明', 36, 500)]
  const steps = { after: { from: 'standard', action: '把手機轉成直的' } }
  const turned = (change) => kinds({ pages: [told(written)(), told(written, 'after')(change)], steps })
  const large = (change) => kinds({ pages: [told(written)(), told(written, 'largest')(change)] })
  assert.deepEqual([turned(), turned(['寫到一半', '寫到']), large(['80,20]', '80,63]']), large()], [[], [kind], [], [kind]])
}
