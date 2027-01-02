#!/usr/bin/env node
// Finds what looks broken in the recorded pictures of our own examples and products, and fails when there is something.
//
//   node scripts/ios/look.mjs [example …] [--recordings=folder] [--json]     (default: build/recordings)
//   node scripts/ios/look.mjs --selftest                                     checks that it finds one of each kind
//
//   貼邊      a control that we put below the title is nearer to the lower edge of the bar than the search field of iOS. The
//             list keeps a distance of its own, but that scrolls away, and the edge is seen then
//   卡片距離  a card is not as far from the card above it, or from the controls above the list, as iOS puts it: the table
//             「卡片上面留多少」 in Layout.spec.md
//   卡片左右  the cards of a list stand nearer to its sides than iOS puts them: the table 「左右邊距」 there. iOS does it to
//             every list with a bar
//   一列      a part of a row does not stand where 「一列的排法」 there puts it: row-places.mjs
//   出了那一列 something in a row reaches over the edge of that row, so it is cut or lies on the next one
//   擠成一條  words stand in a strip that is narrower than one letter, or a popover is too small for any, because the list in it
//             has not said how large it is
//   時間底下  a row that scrolls sideways on an iPhone Duo goes on below the clock and the buttons at the side, which cover it
//   標題兩次  a bar shows its small title and keeps the room of the large one, which iOS then draws over the first row
//   捲不到底  somebody swiped up until nothing moved, and the last row is still behind what is fixed at the bottom
//   透出藍底  a tag or picture on a row that iOS fills with the accent colour lets that colour through, so nobody can read it:
//             only in dark mode, where our grounds are not opaque
//   底跑掉    the ground of a chosen row stands higher or lower than the row, so it covers another one and the words of its own row,
//             which are white, stand beside it: an iPad that was turned
//   點了沒用  a tap in a flow led to the same page again, so the picture has the name of a page that nobody saw
//   看不出底  a filter above a list has the colour of what is around it, as in the white first column of an open iPhone Duo
//   底不一樣  in a list without cards a title has another ground than the rows, as on the first page of a sheet on iPad
//   字碰長條  words in a chart lie on a bar or right at it, where bars that lie carry their names above themselves
//   讀兩次    VoiceOver reads a text of a row more often than it is written there: spoken.mjs
//   沒有名稱  VoiceOver reads what stands in a field, and not what it is for: the same file
//
// 換了樣子 and 不在一條線 are the rules of alike.mjs. All of them are too small for the eye, or show only beside another picture. What one picture
// shows, such as words that are cut or lie on each other, is for the reader (reading.mjs), and how far the parts of a component
// are from each other for pairs.mjs.
import assert from 'node:assert/strict'
import { existsSync, readdirSync } from 'node:fs'
import { cpus } from 'node:os'
import { join, resolve } from 'node:path'
import { Worker, isMainThread, parentPort, workerData } from 'node:worker_threads'
import { controls, gapX, middle, ownShapes, read, selftest as provesAlike, unlike } from './alike.mjs'
import { holds, round } from './boxes.mjs'
import { selftest as provesCards, wrongGaps, wrongSides } from './cards.mjs'
import { components, recordings } from './definitions.mjs'
import { keeper } from './kept.mjs'
import { measureAll, readMeasures } from './measures.mjs'
import { Picture, apart, isTint } from './pixels.mjs'
import { build, readJson, specs } from './project.mjs'
import { faultsOfRows, selftest as provesRows } from './row-places.mjs'
import { nameless, saidTwice, selftest as provesSpoken } from './spoken.mjs'

const leaves = new Set([...controls, 'Text', 'Image', 'ProgressView', 'Slider', 'Link'])

/** Rows with a ground that lie on each other are one card. A ground has two ends: at one end alone can also stand a symbol. */
function cardsOf(picture, cells, screen) {
  const cards = []
  for (const cell of cells) {
    // A row without a card reaches from one edge of its list to the other. A card can lie on one of them: layout-arrangement-duo.
    const [isAtStart, isAtEnd] = cell.list ? [cell.x <= cell.list.x + 2, cell.right >= cell.list.right - 2] : []
    if (!cell.list || (isAtStart && isAtEnd) || cell.bottom <= screen.y || cell.y >= screen.bottom) continue
    const last = cards.at(-1)
    const line = Math.min(picture.height - 1, Math.max(0, Math.round(middle(cell) * picture.scale)))
    const colour = (x) => picture.at(Math.round(x * picture.scale), line)
    const ends = [...(isAtStart ? [] : [[cell.x - 3, cell.x + 3]]), [cell.right + 3, cell.right - 3]].filter(([outside]) => outside < screen.right)
    if (ends.some(([outside, inside]) => apart(colour(outside), colour(inside)) <= 4)) continue
    if (last && Math.abs(last.bottom - cell.y) < 1.5 && Math.abs(last.x - cell.x) < 1.5 && last.list === cell.list) {
      Object.assign(last, { bottom: cell.bottom, height: cell.bottom - last.y, rows: [...last.rows, cell] })
    } else cards.push({ ...cell, type: 'Card', label: cell.label || '一組列', cell: undefined, isCard: true, rows: [cell] })
  }
  return cards
}

const name = ({ type, label, identifier }) => `${type}${label || identifier ? `「${String(label || identifier).slice(0, 26)}」` : ''}`

const lowest = (things) => things.toSorted((a, b) => b.bottom - a.bottom)[0]

/** Whether somebody put it above the list, outside of it and of the bars of iOS. */
const isAbove = (one, list, place) => one.width > 0 && !one.cell && !one.bar && !one.overlay && !one.scrollers?.includes(list)
  && gapX(one, list) < 0 && middle(one) < place

/**
 * @param room How far the search field of iOS stays away from the edge below it. Only what always has a ground is looked at.
 */
const onGround = ['SegmentedControl', 'Toggle', 'TextField']
function onEdge({ things, edges }, room, example = '') {
  // On an iPhone Duo the scroll bar stands beside the bar and goes past its edge.
  if (/-duo(?:-|$)/.test(example)) return []
  return edges.filter((edge) => edge.of).flatMap((edge) => {
    const control = lowest(things.filter((one) => onGround.includes(one.type) && !one.group && isAbove(one, edge.of, edge.y)))
    const by = control && edge.y - control.bottom
    // Two pixels are noise.
    return by < room - 0.7 ? [{ kind: '貼邊', a: control, b: { ...edge, type: '標題列的下緣', label: '' }, by }] : []
  })
}

/** What stands above the first row of each list that nobody has moved. */
function topsOf({ things, ours, cells, edges }, cards) {
  return edges.filter(({ of, isAtStart }) => of && isAtStart && cards.some(({ list }) => list === of)).flatMap(({ of: list, y }) => {
    const rows = cells.filter((cell) => cell.list === list).sort((a, b) => a.y - b.y)
    const first = rows.find((cell) => cell.y > y - 1)
    // A keyboard moves a list too, and iOS still calls it the start.
    if (!first || rows[0].y < first.y) return []
    // A large title reaches below the edge of its bar. Now and then iOS still names that room after the title has gone.
    const reaches = (bar) => bar.bottom <= y + 1 || things.some((one) => one.bar === bar && one.bottom > y + 1)
    const bars = things.filter((one) => one.type === 'NavigationBar' && one.height > 10 && gapX(one, list) < 0 && one.y < y && reaches(one))
    // A sidebar that lies over the list of the page has a bar of its own.
    const own = bars.filter((one) => Math.abs(one.x - list.x) < 1 && Math.abs(one.width - list.width) < 1)
    const title = Math.max(0, ...(own.length > 0 ? own : bars).map(({ bottom }) => bottom))
    const edge = { type: '標題列的下緣', bottom: Math.max(y, title), x: list.x, y, width: list.width, height: 0 }
    const fixed = [...things.filter(({ type }) => leaves.has(type)), ...ours.filter(({ type }) => ownShapes.has(type))]
    return [{ first, edge, control: lowest(fixed.filter((one) => isAbove(one, list, first.y) && one.bottom > title && one.bottom < first.y + 1)) }]
  })
}

const offGaps = (example, page, cards) => wrongGaps({ example, ...page, cards, tops: topsOf(page, cards) })
  .map(({ a, b, by, wanted }) => ({ kind: '卡片距離', a, b: { ...b, label: `${(b.label ?? '').slice(0, 8)}，iOS 是 ${wanted}` }, by }))

const offSides = (example, { things, screen }, cards) => wrongSides({ example, screen, lists: things.filter(({ type }) => type === 'List'), cards })
  .map(({ card, list, side, by, wanted }) => ({ kind: '卡片左右', a: card, b: { ...list, label: `的${side}邊，iOS 是 ${wanted}` }, by }))

/** A wheel is higher than the row that it is cut to. A part named as the whole is no place of its own: iOS reads the whole. */
function outOfRow({ things }) {
  const out = new Map()
  for (const one of things) {
    const { cell, type } = one
    if (!cell?.height || !one.height || type === 'Picker' || (one.label && one.up?.label === one.label)) continue
    const by = Math.max(cell.y - one.y, one.bottom - cell.bottom)
    if (by > 4 && by > (out.get(cell)?.by ?? 0)) out.set(cell, { kind: '出了那一列', a: one, b: { ...cell, type: '那一列', label: '' }, by })
  }
  return [...out.values()]
}

/**
 * Words that somebody should see and nobody can read. Whoever looks for them by their name still finds them. Popovers begin at
 * 240, and the lowest line of words in any recording is 13 high. The bar that leaves the name to an ItemHeader keeps an empty
 * place of 10 for it: iOS 27.3 makes that as wide as the bar, and iOS 27.1 makes it 10 wide.
 */
function squeezed({ things, screen }) {
  const isTooSmall = ({ type, label, width, height }) => width > 0
    && (type === 'Popover' ? width < 150 : type === 'Text' && [...label].length > 2 && width < 12 && height > 12)
  const isSeen = ({ x, y, right, bottom }) => right > screen.x && x < screen.right && bottom > screen.y && y < screen.bottom
  return things.filter((one) => isTooSmall(one) && isSeen(one)).map((one) => ({ kind: '擠成一條', a: one, b: { type: '看得到的寬', label: '' }, by: one.width }))
}

/** Beside the cards of an iPhone Duo iOS keeps this much for the clock and the buttons, folded and open on its side. */
const [sideOfDuo, screensWithSide] = [84, ['466x678', '951x669']]
function underClock({ things, screen }) {
  if (!screensWithSide.includes(`${screen.width}x${screen.height}`)) return []
  const side = screen.right - sideOfDuo
  // A page that scrolls up and down is as high as the screen, and its words end before the side by themselves. A question of
  // iOS lies over the clock: equipment-loan-borrow-duo-folded.
  const isRow = (one) => one.type === 'ScrollView' && !one.overlay && one.height < screen.height / 2 && one.right > side + 1
  return things.filter(isRow).flatMap((row) => {
    const part = things.find((one) => leaves.has(one.type) && one.scrollers?.includes(row) && one.x < screen.right && one.right > side + 1)
    return part ? [{ kind: '時間底下', a: part, b: { type: '時間那一欄', label: '' }, by: part.right - side }] : []
  })
}

/** iOS names only one of the two titles, so the other one shows only as room in which nothing stands. */
const titledTwice = ({ things }) => things.filter((one) => one.type === 'NavigationBar' && one.height > 90).flatMap((bar) => {
  const parts = things.filter((one) => one.bar === bar && one !== bar && one.height > 0)
  const title = parts.find((one) => one.type === 'Text' && one.label)
  const by = bar.bottom - Math.max(...parts.map(({ bottom }) => bottom))
  return title && by > 30 ? [{ kind: '標題兩次', a: title, b: { type: '第一列', label: '' }, by }] : []
})

/** Which grounds of ours on a chosen row have the colour beside them mixed into their own. */
function letsThrough({ things, ours }, at) {
  const rows = things.filter((one) => one.type === 'Cell' && one.isSelected)
  return ours.flatMap((one) => {
    const ground = one.facts?.tokens?.find(({ property, color }) => property === 'background' && color?.[3] < 1)?.color
    if (!ground || !rows.some((row) => holds(row, one) && one.bottom <= row.bottom)) return []
    const [inside, beside] = [at(one.x + 2, middle(one)), at(one.x - 3, middle(one))]
    const mixed = beside?.map((part, index) => ground[index] * 255 * ground[3] + part * (1 - ground[3]))
    return inside && isTint(beside) && apart(inside, mixed) < 8 ? [{ kind: '透出藍底', a: one, b: { type: '那一列', label: '' }, by: 0 }] : []
  })
}

/**
 * How far the ground of a chosen row goes past the row, or ends within it, at the upper and the lower edge. It is looked at on
 * both sides, where the round corners are over and no words begin. Rows that are chosen one below the other have one ground.
 */
function leftBehind({ things, edges, screen }, at) {
  const rows = things.filter((one) => one.type === 'Cell' && one.width > 90 && one.height > 20)
  const isLike = (colour, other) => colour && other && apart(colour, other) <= 8
  return rows.filter((row) => row.isSelected && !things.some(({ overlay }) => overlay?.width > 0 && overlay !== row.overlay)).flatMap((row) => {
    // A search field or a button at the bottom lies over the list, and a sidebar, which has a name, over the list of the page.
    const isOver = (one) => (one.type === 'List' ? one !== row.list && !row.scrollers?.includes(one) && (one.label || !row.list?.label) : leaves.has(one.type) && !one.cell)
    const isUnder = (one, x, y) => isOver(one) && Math.abs(x - one.x - one.width / 2) < one.width / 2 + 2 && Math.abs(y - middle(one)) < one.height / 2 + 6
    const isSeen = (x, y) => holds(screen, { x, y, width: 0, height: 0 }, 0) && !things.some((one) => isUnder(one, x, y))
    const columns = [row.x + 28, row.right - 28]
    // The ground is what both sides have and a row that is not chosen has not.
    const usual = rows.find((one) => one.list === row.list && !one.isSelected && holds(screen, one))
    const sides = columns.map((x) => steps(row.y + 1, row.bottom - 1).filter((y) => isSeen(x, y)).map((y) => at(x, y)).filter(Boolean))
    const isOnBoth = (colour) => sides.every((side) => side.length === 0 || side.some((one) => isLike(one, colour)))
    const ground = mostOften(sides.flat(), (colour) => isOnBoth(colour) && (usual ? !isLike(colour, at(columns[0], usual.y + 6)) : isTint(colour)))
    if (!ground) return []
    const places = [row.list, edges.find(({ of }) => of && of === row.list)].filter(Boolean)
    const off = (edge, inward) => {
      const isJoined = rows.some((one) => one.isSelected && one !== row && one.list === row.list && Math.abs((inward > 0 ? one.bottom : one.y) - edge) < 1.5)
      const seen = columns.filter((x) => isSeen(x, edge))
      if (isJoined || seen.length === 0 || places.some(({ y, bottom }) => edge < y + 6 || edge > bottom - 6)) return 0
      const isGround = (by) => seen.map((x) => isLike(at(x, edge + inward * by), ground))
      const past = steps(1, row.height).find((by) => !isGround(-by).every(Boolean)) ?? row.height
      return past > 1 ? past : steps(0.5, row.height).find((by) => isGround(by).some(Boolean)) ?? row.height
    }
    const by = Math.max(off(row.y, 1), off(row.bottom, -1))
    return by > 2 ? [{ kind: '底跑掉', a: row, b: { type: '它的底', label: '' }, by }] : []
  })
}
const steps = (from, to) => Array.from({ length: Math.max(0, Math.ceil((to - from) * 2)) }, (_, index) => from + index / 2)
/** The colour that fits and that a quarter of them has. */
function mostOften(colours, fits) {
  const counts = new Map()
  for (const colour of colours) counts.set(String(colour), (counts.get(String(colour)) ?? 0) + 1)
  return [...counts].sort(([, a], [, b]) => b - a).filter(([, count]) => count > colours.length / 4)
    .map(([colour]) => colour.split(',').map(Number)).find(fits)
}

/** Which filters have no ground that somebody can see. One that is on is filled, so it is never among them. */
const withoutGround = ({ things, ours }, at) => ours.filter(({ type }) => type === 'FilterBar').flatMap((bar) =>
  things.filter((one) => ['Button', 'Toggle'].includes(one.type) && holds(bar, one)).flatMap((one) => {
    const [inside, beside] = [at(one.x + 3, middle(one)), at(one.x - 3, middle(one))]
    return inside && beside && apart(inside, beside) <= 8 ? [{ kind: '看不出底', a: one, b: { type: '旁邊', label: '' }, by: apart(inside, beside) }] : []
  }))

/** Rows that go from edge to edge, where nothing but the ground is: three from the edge. What lies over them, as a menu, makes many grounds. */
const stripes = ({ things, screen }, at) => things.filter(({ type }) => type === 'List').flatMap((list) => {
  const rows = things.filter((one) => one.list === list && one.type === 'Cell' && !one.isSelected && one.width > list.width - 1 && holds(list, one) && holds(screen, one))
    .map((one) => ({ ...one, ground: at(one.x + 3, middle(one)) })).filter(({ ground }) => ground)
  const kinds = []
  for (const row of rows) (kinds.find(([one]) => apart(one.ground, row.ground) <= 2) ?? kinds[kinds.push([]) - 1]).push(row)
  if (kinds.length !== 2 || kinds.some(({ length }) => length < 2)) return []
  const [[a], [b]] = kinds
  const by = apart(a.ground, b.ground)
  return by > 4 ? [{ kind: '底不一樣', a, b, by }] : []
})

/**
 * Which bars of a chart have words at their edge. XCUITest gives a bar and its name one frame, so the picture tells where the bar is:
 * what has a colour a little behind where all bars begin. Only bars that lie below each other have names above themselves.
 */
function touchesBar({ system, screen }, at) {
  const all = [system]
  for (const one of all) all.push(...(one.children ?? []))
  const places = all.filter(({ type, label, value }) => type === 'Other' && label && value).map(({ label, frame: [x, y, width, height] }) => ({ type: '長條', label, x, y, width, bottom: y + height }))
  const isBelow = (a, b) => a.x === b.x && a.width === b.width && Math.abs(a.bottom - b.y) < 1
  const shown = places.filter((one) => one.y > screen[1] && one.bottom + 3 < screen[3] && places.some((other) => isBelow(one, other) || isBelow(other, one)))
  return shown.flatMap((one) => {
    const lines = Array.from({ length: Math.floor((one.bottom - one.y) * 2) }, (_, index) => one.y + index / 2).filter((y) => isTint(at(one.x + 2, y)))
    if (lines.length === 0) return []
    const edges = [lines[0] - 1.5, lines.at(-1) + 2]
    // The next sixty points: every name begins there. The axis is a line where the bars begin.
    const isTouched = edges.some((y) => Array.from({ length: 120 }, (_, index) => at(one.x + 2 + index / 2, y)).some((colour) => apart(colour, at(one.x - 6, y)) > 40))
    return isTouched ? [{ kind: '字碰長條', a: one, b: { type: '字', label: '' }, by: 0 }] : []
  })
}

/** iOS says of the scroll bar how many pages a list has, and how far it is scrolled. */
function stopsEarly(system) {
  const all = [system]
  for (const one of all) all.push(...(one.children ?? []))
  const places = all.filter(({ frame }) => frame[3] > system.frame[3] / 3)
    .map(({ label, value }) => [Number(/^垂直捲軸, (\d+)頁/.exec(label ?? '')?.[1]), value])
  return places.find(([pages, value]) => pages > 1 && value !== '100%')?.[1]
}

function lookAt(folder, example, state, { room, isShown }) {
  const recording = readJson(join(folder, example, `${state}.json`))
  const { system } = recording
  if (!system) return []
  const file = join(folder, example, `${state}.png`)
  const grounds = () => {
    const page = read(recording)
    const isNeeded = page.things.some((one) => one.type === 'Cell' && one.isSelected) || page.ours.some(({ type }) => type === 'FilterBar') || example.startsWith('chart-') || page.things.some((one) => one.type === 'Cell' && one.width > (one.list?.width ?? Infinity) - 1)
    if (!recording.screen || !isNeeded || !existsSync(file)) return []
    const picture = new Picture(file, page.screen.width)
    const at = (x, y) => picture.point(x, y)
    // On a page that only proves something the filter can be below the column beside it.
    return [...letsThrough(page, at), ...leftBehind(page, at), ...stripes(page, at), ...touchesBar(recording, at), ...(isShown ? withoutGround(page, at) : [])].map((one) => named(example, { state, ...one }))
  }
  // It has the places of the light one. Only the colours are others.
  if (state === 'dark') return grounds()
  const found = saidTwice(system).map(({ type, label, part }) => ({ kind: '讀兩次', example, state, a: name({ type, label }), b: `「${part}」`, by: 0, types: label }))
    .concat(isIOSAlone(`${example}-${state}`) ? [] : nameless(system).map(({ type, value }) => ({ kind: '沒有名稱', example, state, a: type, b: `「${value.slice(0, 16)}」`, by: 0, types: value })))
    .concat(grounds(), faultsOfRows(recording, example, state).map(({ row, fault }) => ({ kind: '一列', example, state, a: `「${row.slice(0, 16)}」`, b: fault, by: 0, types: fault.replace(/「[^」]*」|[\d.]+/g, '') })))
  const stop = state === 'end' && stopsEarly(system)
  if (stop) found.push({ kind: '捲不到底', example, state, a: '最後一列', b: `停在 ${stop}`, by: 0, types: '' })
  if (!recording.screen) return found
  const page = read(recording)
  // Also on a page that only proves something: the longest dates were cut on one of them, and nobody looked there.
  found.push(...[...outOfRow(page), ...titledTwice(page), ...squeezed(page), ...(example.startsWith('ioslayout-') ? [] : underClock(page))].map((one) => named(example, { state, ...one })))
  if (!isShown || !existsSync(join(folder, example, `${state}.png`))) return found
  const cards = cardsOf(new Picture(join(folder, example, `${state}.png`), page.screen.width), page.cells, page.screen)
  return [...found, ...[...onEdge(page, room, example), ...offGaps(example, page, cards), ...offSides(example, page, cards)].map((one) => named(example, { state, ...one }))]
}
/** The steps of a flow after which the screen says nothing new: the tap went nowhere, and a test that does not look goes on. */
function withoutAnswer(folder, example) {
  const open = (name) => { const file = join(folder, example, `${name}.json`); return existsSync(file) ? readJson(file) : {} }
  // What leads on by itself has the status bar for its place.
  return (open('recording').edges ?? []).filter(({ frame: [x, y, , height] }) => x || y || height !== 24).flatMap(({ from, to }) => {
    const [before, after] = [open(from).system, open(to).system]
    return before && after && saysNothingNew(before, after) ? [{ kind: '點了沒用', example, state: to, a: from, b: to, by: 0, types: to }] : []
  })
}
/** A keyboard that goes away is an answer as well. A page that another process draws, such as the photo library, says nothing at all. */
function saysNothingNew(before, after) {
  const says = (one) => [[one.type, one.label, one.value, one.isSelected, one.isEnabled].join(), ...(one.children ?? []).flatMap(says)].filter((words) => !/捲軸/.test(words))
  const [then, now] = [new Set(says(before)), says(after)]
  const hasKeyboard = (all) => all.some((words) => words.startsWith('Keyboard'))
  return now.some((words) => /^(?:Button|Text|Image)/.test(words)) && now.every((one) => then.has(one)) && hasKeyboard([...then]) === hasKeyboard(now)
}

/** A page that shows what iOS does wrong, and one that shows what it does alone. A test can show that page beside ours. */
const isFaultOfIOS = (page) => /^iosfaults-(?!.*-ours$)/.test(page)
const isIOSAlone = (page) => isFaultOfIOS(page) || /-ios(?:-|$)/.test(page)
const named = (example, { kind, state, a, b, by }) => ({ kind, example, state, by: round(by), a: name(a), b: name(b), types: [a.type, b.type].sort().join() })

/** How far iOS stays away from the edge. A product has no picture of the search field, so it takes the number measured here. */
const roomMeasured = 10
function roomOfIOS(folder) {
  if (!specs) return roomMeasured
  const { ios, ...measure } = readMeasures().find(({ id }) => id === 'segmentedcontrol-to-edge')
  const [{ results }] = measureAll([{ ...measure, ios, ours: ios }], folder)
  const all = results.map((one) => one.ios).filter(Number.isFinite)
  if (all.length === 0) return
  const room = Math.min(...all)
  assert.ok(Math.abs(room - roomMeasured) < 0.7, `iOS 現在留 ${room}，roomMeasured 還寫 ${roomMeasured}`)
  return room
}

function selftest() {
  // The page of an item as it was when somebody saw the segments on the edge, with other words.
  const page = (bottom) => read({
    screen: [0, 0, 402, 874],
    system: { type: 'Application', frame: [0, 0, 402, 874], children: [
      { type: 'NavigationBar', label: '投影機', frame: [0, 62, 402, 54], children: [{ type: 'Button', label: '返回', frame: [16, 67, 44, 44] }] },
      { type: 'Other', frame: [0, 116, 402, bottom - 116], children: [{ type: 'SegmentedControl', frame: [16, bottom - 32, 370, 32], children: [
        { type: 'Button', label: '一般', frame: [16, bottom - 32, 185, 32] }, { type: 'Button', label: '留言', frame: [201, bottom - 32, 185, 32] },
      ] }] },
      { type: 'List', frame: [0, 0, 402, 874], children: [
        { type: 'Cell', frame: [16, 160, 370, 52], children: [{ type: 'Button', label: '地點', frame: [16, 160, 370, 52] }] },
        { type: 'Other', label: '垂直捲軸, 3頁', value: '47%', frame: [369, 147, 30, 693] },
      ] },
    ] },
  })
  const hits = (bottom) => onEdge(page(bottom), 10).map(({ a, by }) => `${a.type} ${by}`)
  assert.deepEqual(hits(148), ['SegmentedControl -1'])
  assert.deepEqual(hits(139), ['SegmentedControl 8'])
  assert.deepEqual(hits(137), [])
  assert.deepEqual(onEdge(page(148), 10, 'loans-detail-duo-folded'), [])
  const scrolled = (pages, value) => stopsEarly({ frame: [0, 0, 402, 874], children: [
    { type: 'List', frame: [0, 0, 402, 874], children: [{ label: `垂直捲軸, ${pages}頁`, value, frame: [369, 116, 30, 696] }] },
  ] })
  assert.deepEqual([scrolled(2, '0%'), scrolled(2, '100%'), scrolled(1, '0%')], ['0%', undefined, undefined])
  const taken = ['itemrow-open-ipad', 'itemrow-open-words-ipad', 'peoplepicker-ios-chosen', 'ioslayout-below-cards-walk-ipad', 'contacts-list']
  assert.deepEqual(onTheWay(taken).map(({ name }) => name), ['itemrow-open-words-ipad'])
  provesOwnBar()
  provesGround()
  provesOutOfRow()
  provesTitledTwice()
  provesSqueezed()
  provesLetsThrough()
  provesLeftBehind()
  provesWithoutAnswer()
  provesWithoutGround()
  provesStripes()
  provesTouchesBar()
  provesUnderClock()
  provesAlike()
  provesCards()
  provesSpoken()
  provesRows()
  console.log('自我檢查：每一種都找到弄壞的那一個，對的沒有說它錯')
}

/** A row with a ground is a card, and a heading whose symbol begins where a ground would begin is none. */
function provesGround() {
  const [list, screen] = [{ x: 0, right: 402 }, { y: 0, right: 402, bottom: 874 }]
  const cell = { list, x: 16, y: 100, width: 370, height: 52, right: 386, bottom: 152 }
  const [page, white, red] = [[242, 242, 247], [255, 255, 255], [180, 40, 20]]
  const cardsIn = (colourAt, sides) => cardsOf({ height: 874, scale: 1, at: (x) => colourAt(x) }, [{ ...cell, ...sides }], screen).length
  assert.equal(cardsIn((x) => (x > 16 && x < 386 ? white : page)), 1)
  assert.equal(cardsIn((x) => (x > 16 && x < 40 ? red : page)), 0)
  assert.equal(cardsIn(() => page), 0)
  // On the edge of its list, as iOS puts it in the half of an open iPhone Duo. A row of a list without cards has both edges.
  assert.equal(cardsIn((x) => (x < 386 ? white : page), { x: 0 }), 1)
  assert.equal(cardsIn(() => white, { x: 0 }), 0)
  assert.equal(cardsIn((x) => (x < 400 ? white : page), { x: 0, right: 402 }), 0)
}

/** A row as it was when the date stood half a row too low, and one with a switch whose parts iOS names again. */
function provesOutOfRow() {
  const cell = (children) => outOfRow(read({ screen: [0, 0, 402, 874], system: { type: 'List', frame: [0, 0, 402, 874], children: [
    { type: 'Cell', frame: [16, 168, 370, 113], children },
  ] } })).map(({ a, by }) => `${a.type} ${Math.round(by)}`)
  const words = { type: 'Text', label: '報名截止時間', frame: [36, 183, 200, 41] }
  assert.deepEqual(cell([words, { type: 'DatePicker', frame: [36, 263, 220, 34] }]), ['DatePicker 16'])
  assert.deepEqual(cell([words, { type: 'DatePicker', frame: [36, 232, 220, 34] }]), [])
  assert.deepEqual(cell([{ type: 'Toggle', label: '提醒', frame: [16, 168, 370, 113], children: [{ type: 'Toggle', label: '提醒', frame: [36, 150, 330, 119] }] }]), [])
  assert.deepEqual(cell([{ type: 'Picker', frame: [36, 146, 330, 216] }]), [])
}

/** The bar of a page in a sheet, as it was, with one title, with the large one, and with a search field below it. */
function provesTitledTwice() {
  const bar = (height, title, ...more) => titledTwice(read({ screen: [0, 0, 402, 874], system: { type: 'Application', frame: [0, 0, 402, 874], children: [
    { type: 'NavigationBar', frame: [0, 78, 402, height], children: [{ type: 'Text', label: '帳號', frame: title }, ...more] },
  ] } })).length
  const small = [184, 90, 34, 21]
  const search = { type: 'SearchField', label: '搜尋', frame: [16, 126, 370, 44] }
  assert.deepEqual([bar(106, small), bar(54, small), bar(106, [16, 136, 97, 41]), bar(108, small, search)], [1, 0, 0, 0])
}

/** The card of an event as it was on iPad, as it should be, and a short mark or words beside the screen, which are right. */
function provesSqueezed() {
  const hits = (size, label, frame) => squeezed(read({ screen: [0, 0, 820, 1180], system: { type: 'Popover', frame: [300, 400, size, 300], children: [
    { type: 'Text', label, frame },
  ] } })).length
  assert.deepEqual([hits(68, '每週會議', [332, 410, 4, 48]), hits(68, '', [332, 410, 4, 48]), hits(320, '每週會議', [332, 410, 120, 22]), hits(320, '每週會議', [332, 410, 10, 10])], [2, 1, 0, 0])
  assert.deepEqual([hits(320, '14', [332, 410, 4, 22]), hits(320, '每週會議', [900, 410, 4, 48])], [0, 0])
}

/** The second of two chosen rows in a table, as it was in dark mode, and the first one. */
function provesLetsThrough() {
  const [blue, red] = [[25, 130, 255], [0.76, -0.03, 0.11, 0.235]]
  const row = { type: 'Cell', isSelected: true, x: 20, y: 230, width: 780, height: 52, right: 800, bottom: 282 }
  const tag = { type: 'Tag', x: 616, y: 244, width: 42, height: 24, right: 658, bottom: 268, facts: { tokens: [{ property: 'background', color: red }] } }
  const hits = (inside, cell = row) => letsThrough({ things: [cell], ours: [tag] }, (x) => (x < tag.x ? blue : inside)).length
  assert.deepEqual([hits([65, 99, 202]), hits([67, 21, 30]), hits([65, 99, 202], { ...row, isSelected: undefined })], [1, 0, 0])
}

/**
 * The open row of an iPad that was turned, whose ground stood 33 too high, and one that is right: on a page with a button over the
 * corner of the list, beside one that is chosen as well, and below a sidebar.
 */
function provesLeftBehind() {
  const [list, screen] = [{ type: 'List', x: 280, y: 0, width: 340, height: 820, right: 620, bottom: 820 }, { x: 0, y: 0, right: 1180, bottom: 820, width: 1180, height: 820 }]
  const row = (y, isSelected) => ({ type: 'Cell', isSelected, list, scrollers: [list], x: 296, y, width: 308, height: 108, right: 604, bottom: y + 108 })
  const hits = (ground, more = [], chosen = [row(400, true)]) => leftBehind({ things: [list, row(140), ...chosen, ...more], edges: [], screen }, (x, y) =>
    (chosen.some((one) => y > one.y + ground[0] && y < one.bottom + ground[1]) ? [0, 101, 234] : [255, 255, 255])).map(({ by }) => by)
  assert.deepEqual([hits([0, 0]), hits([-33, -33]), hits([33, -33]), hits([0, -20])], [[], [33.5], [33.5], [20.5]])
  const button = { type: 'Button', x: 570, y: 392, width: 36, height: 36, right: 606, bottom: 428 }
  const sidebar = { type: 'List', x: 0, y: 0, width: 640, height: 820, right: 640, bottom: 820 }
  assert.deepEqual([hits([-33, -33], [button]), hits([-33, -33], [sidebar]), hits([0, 0], [], [row(400, true), row(508, true)])], [[33.5], [], []])
}

/** The page that did not come although somebody tapped, one that came, a checkmark that took the keyboard away, and the photo library. */
function provesWithoutAnswer() {
  const page = (...children) => ({ type: 'Application', frame: [0, 0, 402, 874], children: children.map(([type, label, value]) => ({ type, label, value, frame: [0, 100, 402, 52] })) })
  const [row, bar] = [['Button', '負責人'], ['Other', '垂直捲軸, 3頁', '47%']]
  const hits = (before, after) => saysNothingNew(page(...before), page(...after))
  const others = [hits([row], [['Text', '張哲宇']]), hits([row, ['Keyboard']], [row]), hits([row, ['Other']], [['Other']])]
  assert.deepEqual([hits([row, bar], [row, [...bar.slice(0, 2), '90%']]), ...others], [true, false, false, false])
}

/** A filter as it was in the first column of an open iPhone Duo, in the light and in dark mode, and as iOS has it elsewhere. */
function provesWithoutGround() {
  const bar = { type: 'FilterBar', x: 0, y: 73, width: 320, height: 52, right: 320, bottom: 125 }
  const filter = { type: 'Button', label: '地點', x: 146, y: 82, width: 77, height: 34, right: 223, bottom: 116 }
  const hits = (inside, beside) => withoutGround({ things: [filter], ours: [bar] }, (x) => (x > filter.x ? inside : beside)).length
  const [white, column] = [[255, 255, 255], [56, 59, 63]]
  assert.deepEqual([hits(white, white), hits([60, 61, 65], column), hits([235, 235, 236], white), hits([28, 30, 32], column)], [1, 1, 0, 0])
}

/** Two titles and the people below each: as iOS left them on iPad, all white, and with a shade that nobody sees. */
function provesStripes() {
  const list = { type: 'List', x: 0, y: 0, width: 300, height: 400, right: 300, bottom: 400 }
  const rows = [0, 1, 2, 3].map((index) => ({ type: 'Cell', label: `${index}`, list, x: 0, y: index * 50, width: 300, height: 50, right: 300, bottom: (index + 1) * 50 }))
  const hits = (title) => stripes({ things: [list, ...rows], screen: list }, (x, y) => (y % 100 < 50 ? [title, title, title] : [255, 255, 255])).length
  assert.deepEqual([hits(243), hits(255), hits(252)], [1, 0, 0])
}

/** Two bars of a chart with their names: as they are, and as they were when a name lay on the bar above it. */
function provesTouchesBar() {
  const bar = (label, y) => ({ type: 'Other', label, value: '44件', frame: [36, y, 330, 44] })
  const system = { type: 'Application', frame: [0, 0, 402, 874], children: [bar('攝影棚', 200), bar('木工坊', 244)] }
  const [blue, grey, white] = [[0, 136, 255], [138, 138, 142], [255, 255, 255]]
  const hits = (from, to) => touchesBar({ system, screen: [0, 0, 402, 874] }, (x, y) => {
    const down = (y - 200 + 88) % 44
    if (x >= 36 && x < 80 && down >= from && down < to) return grey
    return x >= 36 && x < 60 && down >= 13 && down < 31 ? blue : white
  }).map(({ a }) => a.label)
  assert.deepEqual([hits(0, 7), hits(5, 13), hits(28, 38)], [[], ['攝影棚', '木工坊'], ['攝影棚', '木工坊']])
}

/** The filters of a folded iPhone Duo as they were, and as they end beside the clock. Upright an open one has no such side. */
function provesUnderClock() {
  const row = (width, [w, h] = [466, 678]) => underClock(read({ screen: [0, 0, w, h], system: { type: 'Application', frame: [0, 0, w, h], children: [
    { type: 'ScrollView', frame: [0, 0, width, 159], children: [{ type: 'Button', label: '地點', frame: [296, 82, 194, 77] }] },
  ] } })).map(({ a, by }) => `${a.label} ${by}`)
  assert.deepEqual([row(466), row(382), row(669, [669, 951])], [['地點 108'], [], []])
}

/** On an upright iPad the sidebar lies over the list of the page, whose bar with a large title is higher. */
function provesOwnBar() {
  const list = { type: 'List', x: 0, y: 0, width: 280, height: 1180, right: 280, bottom: 1180 }
  const bar = (width, bottom) => ({ type: 'NavigationBar', x: 0, y: 32, width, right: width, bottom, height: bottom - 32 })
  const row = { type: 'Cell', list, x: 16, y: 86, width: 248, right: 264, height: 52, bottom: 138 }
  const titleOf = (one) => ({ type: 'Text', label: '會員 app', bar: one, x: 16, y: 90, width: 120, right: 136, height: 41, bottom: 131 })
  const page = (bars, titles) => ({ things: [list, ...bars, ...titles], ours: [], cells: [row], edges: [{ of: list, isAtStart: true, y: 86 }] })
  const title = (bars, titles = bars.map(titleOf)) => topsOf(page(bars, titles), [{ list }]).map(({ edge }) => edge.bottom)
  assert.deepEqual([title([bar(340, 140), bar(280, 86)]), title([bar(340, 140)]), title([bar(340, 140)], [])], [[86], [140], [86]])
}

const known = new Set(recordings.map(({ name }) => name))
const starts = components.filter(({ component }) => !/^IOS/.test(component)).map(({ component }) => `${component.toLowerCase()}-`)
/** What a test takes on its way has no story, so nobody else looks at it. */
const onTheWay = (names) => names.filter((name) => !known.has(name) && !name.includes('-ios-') && starts.some((start) => name.startsWith(start)))
  .map((name) => ({ name, page: name, isProof: true }))

if (process.argv.includes('--selftest')) selftest()
else if (isMainThread) {
  const options = process.argv.slice(2)
  const folder = resolve(options.find((one) => one.startsWith('--recordings='))?.slice('--recordings='.length) ?? join(build, 'recordings'))
  const wanted = options.filter((one) => !one.startsWith('--'))
  const room = roomOfIOS(folder)
  if (room === undefined) {
    console.log('這裡沒有 iOS 的搜尋欄可以比（ioslayout-search-under-title-inline），所以沒有看「貼邊」')
    process.exitCode = 1
  }
  // Pages of iOS alone nobody looks at, and pages that only prove something can be of any kind: there only the rows and what is read count.
  const isOurs = ({ isProof, page }) => !isProof && !isFaultOfIOS(page)
  const shows = [...recordings.filter((one) => !one.isOfIOS && existsSync(join(folder, one.name))), ...onTheWay(readdirSync(folder))]
    .filter(({ name }) => wanted.length === 0 || wanted.some((one) => name === one || name.startsWith(`${one}-`)))
  const pagesOf = (example) => readdirSync(join(folder, example)).filter((file) => /^(?!recording).*\.json$/.test(file)).map((file) => file.replace('.json', ''))
  const work = shows.flatMap((one) => pagesOf(one.name).map((state) => [one.name, state, isOurs(one)]))
  const found = []
  let next = 0
  // Each one keeps whole pictures in memory.
  await Promise.all(Array.from({ length: Math.min(3, cpus().length) }, () => new Promise((done, failed) => {
    const worker = new Worker(new URL(import.meta.url), { workerData: { folder, room } })
    const give = () => (next < work.length ? worker.postMessage(work[next++]) : worker.terminate().then(done))
    worker.on('message', (hits) => { found.push(...hits); give() })
    worker.on('error', failed)
    give()
  })))
  found.push(...shows.flatMap(({ name }) => withoutAnswer(folder, name)))
  for (const { name: example, graph } of shows.filter(isOurs)) {
    const pages = pagesOf(example).map((state) => [state, readJson(join(folder, example, `${state}.json`))])
      .filter(([, json]) => json.screen && json.system).map(([state, json]) => ({ state, page: read(json) }))
    found.push(...unlike({ pages, base: graph?.nodes.dark?.from }).map((one) => named(example, one)))
  }
  if (options.includes('--json')) console.log(JSON.stringify(found))
  else {
    // The same in every appearance and in every row is one place.
    const places = new Map()
    for (const one of found) {
      const key = [one.kind, one.example, one.types].join()
      const place = places.get(key) ?? { ...one, states: new Set(), count: 0, least: one.by, most: one.by }
      place.states.add(one.state)
      places.set(key, Object.assign(place, { count: place.count + 1, least: Math.min(place.least, one.by), most: Math.max(place.most, one.by) }))
    }
    const lines = [...places.values()].map(({ kind, example, states, a, b, count, least: low, most }) =>
      `${kind}  ${example}  ${a} ↔ ${b}  ${low === most ? low : `${low}–${most}`}  ${count}× ${[...states].sort().join()}`)
    console.log([...lines.sort(), `看了 ${work.length} 個畫面，${places.size} 個地方不對`].join('\n'))
    if (places.size > 0) process.exitCode = 1
  }
} else {
  const ask = keeper(import.meta.url)
  parentPort.on('message', ([example, state, isShown]) => {
    try {
      const { folder, room } = workerData
      parentPort.postMessage(ask(join(folder, example, `${state}.json`), { room, isShown }, () => lookAt(folder, example, state, { room, isShown })))
    } catch (error) {
      parentPort.postMessage([{ kind: '讀不到', example, state, a: error.message, b: '', by: 0, types: '' }])
    }
  })
}
