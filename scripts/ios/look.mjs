#!/usr/bin/env node
// Finds what looks broken in the recorded pictures of our own examples and products, and fails when there is something.
//
//   node scripts/ios/look.mjs [example …] [--recordings=folder] [--json]     (default: build/recordings)
//   node scripts/ios/look.mjs --selftest                                     checks that it finds one of each kind
//
//   貼邊      a control that we put below the title is nearer to the lower edge of the bar than the search field of iOS. The
//             list keeps a distance of its own, but that scrolls away, and the edge is seen then. At the bottom iOS draws
//             no edge, so nothing can stand on it.
//   卡片距離  a card is not as far from the card above it, or from the controls above the list, as iOS puts it: the table
//             「卡片上面留多少」 in Layout.spec.md
//   卡片左右  the cards of a list stand nearer to its sides than iOS puts them: the table 「左右邊距」 there. iOS does it to
//             every list with a bar
//   蓋住      a control, a picture or a tag lies partly on another one. A list may lie below everything, because it scrolls.
//   浮在字上  a button that floats at the bottom lies on the words of a list that cannot be scrolled any further
//   換了大小  the title of a page, or a row with the same words, has another height in another picture of the same recording,
//             although nobody scrolled, typed or turned anything
//   切掉      words that end with ⋯, or leave the screen
//   值不一樣  the values in the rows of one card differ in size or colour, or only some have a picture before them
//
// Where something stands in its row is the job of rows.mjs, and how far the parts of a component are from each other that of
// pairs.mjs. The dark pictures have the same places as the light ones, so it leaves them out.
import assert from 'node:assert/strict'
import { existsSync, readFileSync, readdirSync } from 'node:fs'
import { cpus } from 'node:os'
import { join, resolve } from 'node:path'
import { Worker, isMainThread, parentPort, workerData } from 'node:worker_threads'
import { selftest as provesGaps, wrongGaps } from './card-gaps.mjs'
import { selftest as provesSides, wrongSides } from './card-sides.mjs'
import { recordings } from './definitions.mjs'
import { keeper } from './kept.mjs'
import { measureAll, readMeasures } from './measures.mjs'
import { Picture, apart, isLarger } from './pixels.mjs'
import { root, specs } from './project.mjs'

/** Smaller is noise of the pictures. */
const least = 8

const controls = new Set([
  'Button', 'Toggle', 'TextField', 'SecureTextField', 'SearchField', 'SegmentedControl', 'DatePicker', 'Stepper', 'Picker',
  'PopUpButton', 'MenuButton',
])
const ownShapes = new Set([
  'Avatar', 'Tag', 'Photo', 'Card', 'Notice', 'AttachmentThumbnail', 'CommentComposer',
])
const leaves = new Set([...controls, 'Text', 'Image', 'ProgressView', 'Slider', 'Link'])
const bars = new Set(['NavigationBar', 'Toolbar', 'TabBar'])
const overlays = new Set(['Popover', 'Alert', 'Sheet', 'Menu'])
/** Things of one kind that belong together, so they are allowed to touch. */
const groups = new Set(['SegmentedControl', 'Stepper', 'Keyboard', 'DatePicker', 'Gallery', 'PhotoGrid'])

const box = ([x, y, width, height]) => ({ x, y, width, height, right: x + width, bottom: y + height })
const middle = (one) => one.y + one.height / 2
const holds = (a, b, slack = 1.5) =>
  a.x <= b.x + slack && a.y <= b.y + slack && a.right >= b.right - slack && a.bottom >= b.bottom - slack
const isSame = (a, b) => holds(a, b) && holds(b, a)
const gapX = (a, b) => Math.max(a.x - b.right, b.x - a.right)
const gapY = (a, b) => Math.max(a.y - b.bottom, b.y - a.bottom)
/** Whether two things are at one place, or one in the other. */
const covers = (a, b) => gapX(a, b) < 0 && gapY(a, b) < 0
  && gapX(a, b) * gapY(a, b) > Math.min(a.width * a.height, b.width * b.height) * 0.8
const round = (number) => Math.round(number * 10) / 10

function read({ system, own, rows, screen }) {
  const things = []
  const edges = []
  const visit = (element, inside) => {
    const { type, label = '', value, frame, children = [] } = element
    const here = { type, label, value, ...box(frame), ...inside }
    if (type !== 'Other') things.push(here)
    // The scroll bar of a list begins where the bar above it ends, whether the edge is seen or not.
    // iOS names it twice.
    if (/^垂直捲軸/.test(label) && !edges.some((other) => isSame(here, other))) {
      edges.push({ ...here, of: inside.scrollers?.at(-1), isAtStart: element.value === '0%', isAtEnd: element.value === '100%' || / 1頁$/.test(label) })
    }
    const next = { ...inside }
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
    things: things.filter((one) => !isOfKeyboard(one)), edges,
    ours: ours.filter((one) => !isCovered || isNamed(one)),
    // A list in the middle may cut a name that can be read in full elsewhere: 「一列的排法」 in Layout.spec.md.
    mayBeCut: (rows ?? []).filter(({ placement }) => placement === 'centered').flatMap(({ parts }) => parts)
      .filter(({ kind }) => ['name', 'note'].includes(kind)).map(({ frame }) => box(frame)),
    // What is written through these is paler, or not seen at all.
    onTop: [keyboard, offers, ...ours.filter((one) => one.type === 'CommentComposer' && !one.cell)].filter(Boolean),
    cells, screen: box(screen),
  }
}

/** Whether something is drawn around this place on most of its sides: a ground, a rim or a shadow. */
function hasEdge(picture, one, screen) {
  const at = (x, y) => picture.at(
    Math.min(picture.width - 1, Math.max(0, Math.round(x * picture.scale))),
    Math.min(picture.height - 1, Math.max(0, Math.round(y * picture.scale))),
  )
  const shares = [0.3, 0.5, 0.7]
  const isSeen = (points) => {
    const colours = points.map(([x, y]) => at(x, y))
    return colours.some((colour) => apart(colour, colours[0]) > least)
  }
  const steps = [-3, -2, -1, -0.5, 0, 0.5, 1, 2, 3]
  const sides = [
    one.x > screen.x + 3 && shares.map((share) => steps.map((step) => [one.x + step, one.y + share * one.height])),
    one.right < screen.right - 3 && shares.map((share) => steps.map((step) => [one.right - step, one.y + share * one.height])),
    one.y > screen.y + 3 && shares.map((share) => steps.map((step) => [one.x + share * one.width, one.y + step])),
    one.bottom < screen.bottom - 3 && shares.map((share) => steps.map((step) => [one.x + share * one.width, one.bottom - step])),
  ].filter(Boolean)
  const seen = sides.filter((side) => side.filter(isSeen).length >= 2).length
  return sides.length > 1 && seen >= Math.max(2, sides.length - 1)
}

/** Rows with a ground that lie on each other are one card. */
function cardsOf(picture, cells, screen) {
  const cards = []
  for (const cell of cells) {
    if (!cell.list || cell.x <= cell.list.x + 2 || cell.bottom <= screen.y || cell.y >= screen.bottom) continue
    const last = cards.at(-1)
    const line = Math.min(picture.height - 1, Math.max(0, Math.round(middle(cell) * picture.scale)))
    const colour = (x) => picture.at(Math.round(x * picture.scale), line)
    if (apart(colour(cell.x - 3), colour(cell.x + 3)) <= 4) continue
    if (last && Math.abs(last.bottom - cell.y) < 1.5 && Math.abs(last.x - cell.x) < 1.5 && last.list === cell.list) {
      Object.assign(last, { bottom: cell.bottom, height: cell.bottom - last.y, rows: [...last.rows, cell] })
    } else cards.push({ ...cell, type: 'Card', label: cell.label || '一組列', cell: undefined, isCard: true, rows: [cell] })
  }
  return cards
}

function shapesOf(picture, { things, ours, cells, screen }) {
  const shapes = cardsOf(picture, cells, screen)
  const isOnScreen = (one) => one.width > 4 && one.height > 4 && one.right > screen.x && one.x < screen.right && one.bottom > screen.y && one.y < screen.bottom
  const all = [...things.filter((one) => controls.has(one.type)), ...ours.filter((one) => ownShapes.has(one.type))]
  /** A button that is the whole row has the ground of the row. */
  const isRow = ({ cell, width, height }) => cell && (width > cell.width - 44 || height > cell.height - 2)
  for (const one of all.filter((thing) => isOnScreen(thing) && !isRow(thing))) {
    let shape = one
    if (one.bar && !one.cell) {
      const glass = picture.around(one)
      const seen = glass && { ...one, ...glass, right: glass.x + glass.width, bottom: glass.y + glass.height }
      // A line of the list below may join the glass to the next one.
      const isJoined = (other) => other !== one && gapX(seen, other) < 0 && gapY(seen, other) < 0 && !holds(seen, other) && !holds(other, seen)
      if (seen && isLarger(glass, one) && glass.width < screen.width - 8 && glass.height < 100 && !all.some(isJoined)) shape = seen
    }
    if (shapes.some((other) => isSame(other, shape)) || !hasEdge(picture, shape, screen)) continue
    shapes.push(shape)
  }
  return shapes
}

const name = (one) => `${one.type}${one.label ? `「${one.label.slice(0, 16)}」` : ''}`

function touching(shapes) {
  const found = []
  shapes.forEach((a, index) => shapes.slice(index + 1).forEach((b) => {
    if ((a.group && a.group === b.group) || shapes.includes(a.group) || shapes.includes(b.group)) return
    if ((a.overlay ?? null) !== (b.overlay ?? null)) return
    if (holds(a, b) || holds(b, a)) return
    // The photos in a composer scroll sideways.
    if ([[a, b], [b, a]].some(([photo, composer]) => composer.type === 'CommentComposer' && photo.y >= composer.y && photo.bottom <= composer.bottom)) return
    // A bar and what is fixed lie on what scrolls below them.
    if (!a.bar !== !b.bar || a.isCard || b.isCard || a.cell || b.cell) return
    // iOS itself puts the tabs at the side of an iPhone Duo so close that their places overlap by 8. What is drawn does not.
    if (a.bar && a.bar === b.bar && a.type === 'Button' && b.type === 'Button' && a.x === b.x && a.width === b.width && a.height === b.height) return
    if (gapX(a, b) < -2 && gapY(a, b) < -2) found.push({ kind: '蓋住', a, b, by: Math.max(gapX(a, b), gapY(a, b)) })
  }))
  return found
}

/** Whether the words end with ⋯. What is read out can be longer than what is written: 「期限後天」 for 「後天」. */
function endsInDots(picture, { x, width, bottom, height }, lineHeight) {
  const line = Math.min(lineHeight, height)
  const last = { x, y: bottom - line, width, height: line }
  // Another page lies on it.
  if (picture.pieces(last).length === 0) return false
  const { x: from, width: written } = picture.drawn(last)
  const letter = Math.min(line / 1.2, written)
  const right = from + written
  return picture.drawn({ ...last, x: right - letter * 0.55, width: letter * 0.55 }).height < letter / 4
}

function cut({ things, ours, screen, mayBeCut }, picture) {
  const found = []
  for (const one of [...things.filter((thing) => ['Text', 'Image'].includes(thing.type)), ...ours.filter((thing) => ['Text', 'Tag', 'Symbol', 'Avatar'].includes(thing.type))]) {
    if (one.width < 1 || one.height < 1 || one.bottom < screen.y || one.y > screen.bottom) continue
    const { cell } = one
    const out = Math.max(screen.x - one.x, one.right - screen.right)
    const isSwiped = cell && (cell.x < screen.x || cell.right > screen.right)
    if (out > 1 && !one.scroll && !one.isOwn && !isSwiped && one.label) found.push({ kind: '切掉', a: one, b: { type: '螢幕' }, by: out })
    const font = one.facts?.tokens?.find((token) => token.fontSize)
    const title = one.bar?.type === 'NavigationBar' && one.type === 'Text' && one.height / 1.21
    if (one.type !== 'Text' || mayBeCut.some((other) => isSame(other, one))) continue
    // How many are chosen stands where the title was. iOS still names the title, which nobody sees, with the room of the new words.
    if (title && things.slice(things.indexOf(one) + 1).some((other) => other.type === 'Text' && ['x', 'y', 'right', 'bottom'].every((side) => Math.abs(other[side] - one[side]) < 1))) continue
    // iOS does not say how large it writes. One line of a height that two lines never have says it, and a Chinese letter is
    // as wide as it is high. A Tag is read out with more words than it shows.
    const isTag = ours.some((other) => other.type === 'Tag' && covers(other, one))
    const line = !one.isOwn && !isTag && one.height < 24.5 && /^[\u4e00-\u9fff]{2,}$/.test(one.label) && one.height / 1.2
    const missing = line && one.label.length * line - one.width
    if (missing > line / 2 && endsInDots(picture, one, one.height)) found.push({ kind: '切掉', a: one, b: { type: '少了字' }, by: missing })
    if (missing > line / 2 || !(font || title)) continue
    const size = font?.fontSize ?? title
    const lines = font ? Math.max(1, Math.round(one.height / font.lineHeight)) : 1
    const needs = [...one.label].reduce((sum, letter) => sum + (letter > '\u2e80' ? 1 : 0.5), 0) * size
    if (needs > one.width * lines * 1.1 + size && endsInDots(picture, one, one.height / lines)) found.push({ kind: '切掉', a: one, b: { type: '少了字' }, by: needs - one.width * lines })
  }
  return found
}

/** The values of the rows in one card. From right to left a row begins at its right end. */
function unevenCards(picture, { things, ours, screen, onTop }, cards, isMirrored) {
  const start = (one) => (isMirrored ? screen.right - one.right : one.x)
  const end = (one) => start(one) + one.width
  const found = []
  const pictures = [
    ...ours.filter((one) => ['Avatar', 'Symbol', 'Photo', 'Tag'].includes(one.type)),
    ...things.filter((one) => one.type === 'Image'),
  ]
  const isWord = (one) => ['Text', 'TextField', 'TextEditor'].includes(one.type) && one.width > 1 && one.height > 1
  // A dot or a dash before a line is not its name.
  const all = [...things, ...ours].filter((one) => isWord(one) && one.cell && !one.group && !/^[\s•\-–—]*$/.test(one.label || one.type)
    && !pictures.some((other) => other.isOwn && holds(other, one)))
  const words = all.filter((one) => !all.some((other) => other !== one && holds(one, other) && !isSame(one, other)))
  /** The colour of the letters: the one that is farthest from the ground. */
  const colour = (one) => {
    const [left, top, right, bottom] = [one.x, one.y, one.right, one.bottom].map((place) => Math.round(place * picture.scale))
    const ground = picture.at(left - 4, top)
    let ink = ground
    for (let y = top; y < bottom - 1; y++) {
      for (let x = left; x < right - 1; x++) if (apart(picture.at(x, y), ground) > apart(ink, ground)) ink = picture.at(x, y)
    }
    return ink
  }
  for (const card of cards.filter(({ rows }) => rows.length > 1)) {
    const values = []
    for (const cell of card.rows.filter((row) => row.y >= screen.y && row.bottom <= screen.bottom)) {
      const isInButton = (word) => things.some((one) => one.type === 'Button' && one.cell === cell && one.width < cell.width / 2 && holds(one, word))
      const texts = words.filter((one) => one.cell === cell && !isInButton(one)).sort((a, b) => start(a) - start(b) || a.y - b.y)
      const [first, last] = [texts[0], texts.at(-1)]
      if (!first || start(first) > start(cell) + cell.width / 2) continue
      if (last.type !== 'Text' || gapX(first, last) < 8 || end(last) < end(cell) - 60 || gapY(first, last) >= 0) continue
      // Nobody has filled it in, so there is no picture of it: the words of Writing.spec.md.
      if (last.label === '未設定' || onTop.some((other) => gapX(last, other) < 0 && gapY(last, other) < 0)) continue
      const hasPicture = pictures.some((one) => holds(cell, one) && gapY(one, last) < 0
        && (holds(last, one) || Math.abs(start(last) - end(one) - 6) < 8))
      values.push({ ...last, hasPicture, ink: colour(last) })
    }
    for (const [what, differs] of Object.entries({
      大小: (one) => Math.abs(one.height - values[0].height) > 1.5 && Math.max(one.height, values[0].height) < 30,
      顏色: (one) => apart(one.ink, values[0].ink) > 40,
      前面的圖: (one) => one.hasPicture !== values[0].hasPicture,
    })) {
      const odd = values.find(differs)
      if (odd) found.push({ kind: `值不一樣（${what}）`, a: values[0], b: odd, by: 0 })
    }
  }
  return found
}

function floating({ things, edges, screen }, shapes) {
  const isAtEnd = (list) => edges.some((edge) => edge.of === list && edge.isAtEnd)
  const texts = things.filter((one) => one.type === 'Text' && one.cell?.list && !one.overlay && isAtEnd(one.cell.list))
  const isFloating = (one) => one.type === 'Button' && !one.cell && !one.overlay && !one.group
    && middle(one) > middle(screen) && [undefined, 'Toolbar'].includes(one.bar?.type)
  return shapes.filter(isFloating).flatMap((a) => {
    const text = texts.find((one) => gapX(a, one) < -2 && gapY(a, one) < -2)
    return text ? [{ kind: '浮在字上', a, b: { ...text, cell: undefined }, by: -Math.max(gapX(a, text), gapY(a, text)) }] : []
  })
}

/** What a row says: two rows with the same words are the same row. */
const saysOf = (cell, things) => things.filter((one) => one.cell === cell && one.label && !/捲軸/.test(one.label)).map(({ type, label, value }) => `${type} ${label} ${value ?? ''}`).join('/')

/**
 * What changes its size between two pictures of one recording although nothing did that to it: the title of a page whose list stands
 * at its start, and a row with the same words. The width of the screen, of the list and the size of the letters are the same.
 */
function unsteady(pages) {
  const seen = new Map()
  const found = []
  for (const { state, page } of pages) {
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
      else if (Math.abs(first.height - one.height) > 1.6) found.push({ kind: '換了大小', state, a: one, b: { ...first, label: `${first.state} 裡` }, by: one.height - first.height })
    }
  }
  return found
}

const lowest = (things) => things.toSorted((a, b) => b.bottom - a.bottom)[0]

/** Whether somebody put it above the list, outside of it and of the bars of iOS. */
const isAbove = (one, list, place) => one.width > 0 && !one.cell && !one.bar && !one.overlay && !one.scrollers?.includes(list)
  && gapX(one, list) < 0 && middle(one) < place

/**
 * @param room How far the search field of iOS stays away from the edge below it.
 * @param isSeen Whether the control has a ground. The words of a button without one stay away further than its frame.
 */
function onEdge({ things, edges }, room, isSeen = () => true, example = '') {
  // On an iPhone Duo the scroll bar stands beside the bar and goes past its edge.
  if (/-duo(?:-|$)/.test(example)) return []
  return edges.filter((edge) => edge.of).flatMap((edge) => {
    const control = lowest(things.filter((one) => controls.has(one.type) && !one.group && isAbove(one, edge.of, edge.y) && isSeen(one)))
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
    // A large title reaches below the edge of its bar.
    const title = Math.max(0, ...things.filter((one) => one.type === 'NavigationBar' && one.height > 10 && gapX(one, list) < 0 && one.y < y)
      .map(({ bottom }) => bottom))
    const edge = { type: '標題列的下緣', bottom: Math.max(y, title), x: list.x, y, width: list.width, height: 0 }
    const fixed = [...things.filter(({ type }) => leaves.has(type)), ...ours.filter(({ type }) => ownShapes.has(type))]
    return [{ first, edge, control: lowest(fixed.filter((one) => isAbove(one, list, first.y) && one.bottom > title && one.bottom < first.y + 1)) }]
  })
}

const offGaps = (example, page, cards) => wrongGaps({ example, ...page, cards, tops: topsOf(page, cards) })
  .map(({ a, b, by, wanted }) => ({ kind: '卡片距離', a, b: { ...b, label: `${(b.label ?? '').slice(0, 8)}，iOS 是 ${wanted}` }, by }))

const offSides = (example, { things, screen }, cards) => wrongSides({ example, screen, lists: things.filter(({ type }) => type === 'List'), cards })
  .map(({ card, list, side, by, wanted }) => ({ kind: '卡片左右', a: card, b: { ...list, label: `的${side}邊，iOS 是 ${wanted}` }, by }))

function lookAt(folder, example, state, room) {
  const recording = JSON.parse(readFileSync(join(folder, example, `${state}.json`), 'utf8'))
  if (!recording.screen || !existsSync(join(folder, example, `${state}.png`))) return []
  const page = read(recording)
  const picture = new Picture(join(folder, example, `${state}.png`), page.screen.width)
  const shapes = shapesOf(picture, page)
  const cards = shapes.filter((one) => one.isCard)
  const isSeen = (one) => ['SegmentedControl', 'Toggle'].includes(one.type) || shapes.some((shape) => isSame(shape, one))
  const found = [
    ...onEdge(page, room, isSeen, example), ...offGaps(example, page, cards), ...offSides(example, page, cards), ...touching(shapes),
    ...floating(page, shapes), ...cut(page, picture), ...unevenCards(picture, page, cards, state === 'mirrored'),
  ]
  return found.map((one) => named(example, { state, ...one }))
}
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
  assert.deepEqual(onEdge(page(148), 10, undefined, 'loans-detail-duo-folded'), [])

  // White, with one letter as high as a letter is, and behind it another one or the three dots.
  const writes = (end, x, y, width, height) => {
    const picture = Object.assign(Object.create(Picture.prototype), { width: 402, height: 874, scale: 1, bytes: new Uint8Array(402 * 874 * 3).fill(255) })
    const letter = Math.round(height / 1.2)
    const right = Math.round(x + width)
    const boxes = [[right - 2 * letter, y + 2, letter - 2, letter - 2], ...(end === '⋯' ? [1, 7, 13].map((at) => [right - letter + at, y + letter / 2, 2, 2]) : [[right - letter, y + 2, letter - 1, letter - 2]])]
    for (const [left, top, across, down] of boxes) for (let row = 0; row < down; row += 1) for (let column = 0; column < across; column += 1) picture.paint(left + column, Math.round(top) + row, [0, 0, 0])
    return picture
  }
  const word = (label, width, end) => cut(read({ screen: [0, 0, 402, 874], system: { type: 'Text', label, frame: [128, 128, width, 20.3] } }), writes(end, 128, 128, width, 20.3)).map(({ b }) => b.type)
  assert.deepEqual([word('借用人', 34, '⋯'), word('借用人', 34, '人'), word('借用人', 51, '人'), word('更多', 34, '多')], [['少了字'], [], [], []])
  const titles = (...labels) => cut(read({ screen: [0, 0, 402, 874], system: { type: 'NavigationBar', label: '', frame: [0, 62, 402, 54], children: labels.map((label) => ({ type: 'Text', label, frame: [160, 73.7, 82, 20.7] })) } }), writes('⋯', 160, 73, 82, 20.7)).length
  assert.deepEqual([titles('SelectionList'), titles('SelectionList', '已選取2個')], [1, 0])

  const place = (type, x, y, width, height, more) => ({ type, label: '', ...box([x, y, width, height]), ...more })
  const kinds = (found) => found.map(({ kind }) => kind)
  assert.deepEqual(kinds(touching([place('Button', 300, 700, 60, 44), place('Toggle', 340, 720, 60, 44)])), ['蓋住'])
  assert.deepEqual(kinds(touching([place('Button', 300, 700, 40, 44), place('Toggle', 340, 700, 60, 44)])), [])
  // The tabs of layout-field-in-tabs on an open iPhone Duo, and a button of another size among them.
  const bar = place('Toolbar', 0, 0, 951, 669)
  const tabs = (height) => kinds(touching([place('Button', 881, 535, 44, 58, { bar }), place('Button', 881, 585, 44, height, { bar })]))
  assert.deepEqual([tabs(58), tabs(40)], [[], ['蓋住']])

  // The last row of a list below a button that floats, before and after somebody scrolled to the end.
  const list = place('List', 0, 0, 402, 874)
  const last = place('Text', 36, 790, 330, 20, { label: '鑰匙在東館櫃台', cell: { list } })
  const plus = place('Button', 330, 780, 48, 48)
  const lies = (isAtEnd) => kinds(floating({ things: [last], edges: [{ of: list, isAtEnd }], screen: list }, [plus]))
  assert.deepEqual([lies(true), lies(false)], [['浮在字上'], []])

  // The same page as somebody opened it and after a tap, and scrolled; a row whose words are the same, and other ones.
  const column = (state, { tall = 21, by = '0%', row = 52, says = '活動室' }) => ({ state, page: read({ screen: [0, 0, 820, 1180], system: { type: 'Application', frame: [0, 0, 820, 1180], children: [
    { type: 'NavigationBar', frame: [0, 32, 340, 108], children: [{ type: 'Text', label: '借用紀錄', frame: [16, 80, 129, tall] }] },
    { type: 'List', frame: [0, 0, 340, 1180], children: [
      { type: 'Cell', frame: [16, 160, 308, row], children: [{ type: 'Text', label: says, frame: [36, 170, 68, 20] }] }, { type: 'Other', label: '垂直捲軸, 3頁', value: by, frame: [310, 140, 30, 900] },
    ] },
  ] } }) })
  const changes = (change) => kinds(unsteady([column('list', {}), column('detail', change)]))
  assert.deepEqual([changes({}), changes({ tall: 41 }), changes({ row: 80 })], [[], ['換了大小'], ['換了大小']])
  assert.deepEqual([changes({ tall: 41, by: '30%' }), changes({ row: 80, says: '攝影棚' })], [[], []])

  const leaves = (x) => cut(read({ screen: [0, 0, 402, 874], system: { type: 'Text', label: '搬到中庭', frame: [x, 128, 68, 20.3] } }), writes('人', x, 128, 68, 20.3)).map(({ b }) => b.type)
  assert.deepEqual([leaves(360), leaves(300)], [['螢幕'], []])

  // Two rows with a name and a value. `more` changes the second value.
  const values = ({ height = 20, ink = 0, own = [] }) => {
    const row = (y, label, tall) => ({ type: 'Cell', frame: [16, y, 370, 52], children: [
      { type: 'Text', label: '地點', frame: [36, y + 16, 34, 20] }, { type: 'Text', label, frame: [315, y + 16, 51, tall] },
    ] })
    const seen = read({ screen: [0, 0, 402, 874], own, system: { type: 'List', frame: [0, 0, 402, 874], children: [row(160, '活動室', 20), row(212, '攝影棚', height)] } })
    const picture = Object.assign(Object.create(Picture.prototype), { width: 402, height: 874, scale: 1, bytes: new Uint8Array(402 * 874 * 3).fill(255) })
    for (const [y, grey] of [[180, 0], [232, ink]]) for (let x = 320; x < 360; x += 1) picture.paint(x, y, [grey, grey, grey])
    return kinds(unevenCards(picture, seen, [{ rows: seen.cells }], false))
  }
  const avatar = { frame: [290, 228, 20, 20], facts: { name: 'Avatar' } }
  assert.deepEqual([values({}), values({ height: 24 }), values({ ink: 140 }), values({ own: [avatar] })], [[], ['值不一樣（大小）'], ['值不一樣（顏色）'], ['值不一樣（前面的圖）']])
  provesGaps()
  provesSides()
  console.log('自我檢查：每一種都找到弄壞的那一個，對的沒有說它錯：貼邊、卡片距離、卡片左右、蓋住、浮在字上、切掉、值不一樣、換了大小')
}

if (process.argv.includes('--selftest')) selftest()
else if (isMainThread) {
  const options = process.argv.slice(2)
  const folder = resolve(options.find((one) => one.startsWith('--recordings='))?.slice('--recordings='.length) ?? join(root, 'build/recordings'))
  const wanted = options.filter((one) => !one.startsWith('--'))
  const room = roomOfIOS(folder)
  if (room === undefined) {
    console.log('這裡沒有 iOS 的搜尋欄可以比（ioslayout-search-under-title-inline），所以沒有看「貼邊」')
    process.exitCode = 1
  }
  // Pages of iOS alone, and pages that only prove something, nobody sees.
  const isOurs = ({ isProof, isOfIOS, page }) => !isProof && !isOfIOS && !/^iosfaults-(?!.*-ours$)/.test(page)
  const work = recordings.filter((one) => isOurs(one) && existsSync(join(folder, one.name))).map(({ name }) => name)
    .filter((example) => wanted.length === 0 || wanted.some((one) => example === one || example.startsWith(`${one}-`)))
    .flatMap((example) => readdirSync(join(folder, example)).filter((file) => /^(?!recording|dark).*\.json$/.test(file))
      .map((file) => [example, file.replace('.json', '')]))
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
  for (const [example, states] of Map.groupBy(work, ([example]) => example)) {
    const pages = states.filter(([, state]) => !/^(?:largest|accessibility)/.test(state)).map(([, state]) => ({ state, json: JSON.parse(readFileSync(join(folder, example, `${state}.json`), 'utf8')) }))
    found.push(...unsteady(pages.filter(({ json }) => json.screen).map(({ state, json }) => ({ state, page: read(json) }))).map((one) => named(example, one)))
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
  parentPort.on('message', ([example, state]) => {
    try {
      const { folder, room } = workerData
      parentPort.postMessage(ask(join(folder, example, `${state}.json`), { room }, () => lookAt(folder, example, state, room)))
    } catch (error) {
      parentPort.postMessage([{ kind: '讀不到', example, state, a: error.message, b: '', by: 0, types: '' }])
    }
  })
}
