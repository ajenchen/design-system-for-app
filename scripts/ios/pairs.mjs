#!/usr/bin/env node
// Compares ours with the picture of iOS it was taken from, and begins with that picture: everything that can be seen in it
// has to be in ours as well, as large, as far from the next thing and in the same colour. The other checks begin with what
// somebody wrote down, so they say nothing about what nobody noticed: a comment being changed had no field around its
// words, and the state below a comment touched it.
//
//   node scripts/ios/pairs.mjs [component …] [--recordings=folder]     what differs and has no reason yet
//   node scripts/ios/pairs.mjs --parts <recording/screen>              what can be seen on a recorded screen, with its names
//   node scripts/ios/pairs.mjs --parts <address of a picture of Apple> <width> <x,y,w,h>
//                                          the same, to be copied: how many of its pixels are 402 points wide, and where to
//                                          look, in points, from the left edge of its screen
//   node scripts/ios/pairs.mjs --pictures [component …]                fetches the pictures of Apple and says what is in
//                                                                      them and not in the file
//   node scripts/ios/pairs.mjs --show [component …]                    both pictures with the numbers of their parts, in
//                                                                      build/pairs
//   node scripts/ios/pairs.mjs --judged [component …]                  somebody looked at the pictures: writes that down
//   node scripts/ios/pairs.mjs --release                               fails while anything is open: before a release
//   node scripts/ios/pairs.mjs --selftest                              breaks a picture, and fails unless that is found
//
// Which pictures belong together stands in `<Name>.pairs.json` beside the specification: docs/ios-component.md「pairs.json」.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { basename, dirname, join, resolve } from 'node:path'
import { devices, exampleName, isProof } from '../../apps/template/src/ios/graph.ts'
import { jobHeading, levelIn, numbersIn } from '../../apps/template/src/ios/not-native.ts'
import { components } from './definitions.mjs'
import { keeper } from './kept.mjs'
import { box, contains, flat, holds, nested, paintCaret, partsIn, withEdges, withNames } from './parts.mjs'
import { apart, hex, Picture } from './pixels.mjs'
import { columns, nothing, tableIn } from './job-table.mjs'
import { isColour as isOfColour, isDistance, measureAll, readMeasures } from './measures.mjs'
import { root, specs } from './project.mjs'

/** Before a release no line is open. Until then the open ones are listed. */
const isRelease = process.argv.includes('--release')
const ending = '.pairs.json'
/** Two pixels, as in measures.mjs. */
const most = 0.7
/** Between the ink of two letters of the same size, such as 一 and 國, and in a picture of Apple, which is smaller than a screen. */
const mostOfInk = 2
const mostOfColour = 3
/** A label of UIKit says 19.33 for the line of a text that SwiftUI makes 20.33 high, with the same letters. */
const mostOfLine = 1.1
/** More is the room that is left over, which depends on the words and on the width of the screen. */
const mostRoom = 44
/** What the user decided against iOS, and which differences that explains. */
const isColour = ({ what }) => what === '顏色'
/** The page of iOS is white below a plain list and grey below cards. What stands on it is found as a part. */
const pageGrounds = ['#ffffff', '#f2f2f7']
const byUser = {
  '使用者：主色': isColour, '使用者：分類色': isColour, '使用者：狀態色': isColour, '使用者：一列的排法': ({ what }) => what === '高低' || what.startsWith('位置'),
  '使用者：標籤的樣子和位置': ({ isOfTag }) => isOfTag, '使用者：固定的一排離卡片的距離': ({ what }) => what === '距離',
}

const right = (rect) => rect.x + rect.width
const bottom = (rect) => rect.y + rect.height
const round = (number) => Math.round(number * 10) / 10 || 0
const around = (places) => {
  const [x, y] = [Math.min(...places.map((one) => one.x)), Math.min(...places.map((one) => one.y))]
  return { x, y, width: Math.max(...places.map(right)) - x, height: Math.max(...places.map(bottom)) - y }
}
const colourOf = (text) => [1, 3, 5].map((start) => parseInt(text.slice(start, start + 2), 16))

// ── What is on a picture ───────────────────────────────────────────────────────────────────────────────────────────────

const ask = keeper(import.meta.url)
const looked = new Map()
/** In `in`, instead of what lies below it. */
const titleBar = 'NavigationBar'
/** Everything on a recorded screen between the title and the tabs or the keyboard with its upper edge, which iOS puts there by itself. */
function recordedParts(folder, name, isBar = false) {
  const path = join(folder, `${name}.json`)
  const key = isBar ? `${path} ${titleBar}` : path
  if (looked.has(key)) return looked.get(key)
  if (!existsSync(path)) return undefined
  const show = (width, carets = []) => new Picture(path.replace(/json$/, 'png'), width, (picture) => { for (const place of carets) paintCaret(picture, place) })
  const found = ask(path, isBar ? titleBar : 'page', () => {
    const screen = JSON.parse(readFileSync(path, 'utf8'))
    return partsOnScreen(show(screen.screen[2]), screen, isBar)
  })
  looked.set(key, found && { ...found, picture: show(found.screen.screen[2], found.carets) })
  return looked.get(key)
}

/** What is asked of a picture again and again. One of the self test has no file. */
const askPicture = (picture, question, find) => (picture.file ? ask(picture.file, question, find) : find())

/**
 * Below a sheet the page that it covers goes on marking its components, but iOS no longer tells of anything there.
 */
function withoutCovered(nodes, screen) {
  const at = nodes.findIndex(({ type, frame }) => type === 'Other' && frame[0] < 0 && frame[2] > screen.screen[2] * 2)
  if (at < 0) return { screen, top: 0 }
  const isThere = (one) => nodes.some(({ label, frame }) => label && one.facts.label && label.includes(one.facts.label) && Math.abs(frame[1] - one.frame[1]) < 30)
  const marks = screen.own ?? []
  const isKept = (one) => isThere(one) || marks.some(({ id }) => id === one.facts.parent) && isKept(marks.find(({ id }) => id === one.facts.parent))
  return { screen: { ...screen, own: marks.filter(isKept) }, top: nodes[at + 1].frame[1] + 1 }
}

/** The three lines of a filter, the page of a file with its letters, or the spokes of a spinner are one symbol. */
function wholeSymbols(parts) {
  const isNear = (a, b, by) => a.x - right(b) < by && b.x - right(a) < by && a.y - bottom(b) < by && b.y - bottom(a) < by
  const isOne = (a, b) => {
    if (a.is?.type !== b.is?.type || a.is?.label !== b.is?.label) return false
    if ([a, b].every(({ kind, is, ink }) => kind === '符號' && is?.label && Math.max(ink.width, ink.height) < 80)) return isNear(a.ink, b.ink, 8)
    const { width, height } = around([a.ink, b.ink])
    return [a, b].every(({ kind }) => ['符號', '字'].includes(kind)) && a.is?.type !== 'Text' && Math.max(width, height) <= 24 && isNear(a.ink, b.ink, 3)
  }
  for (const [index, part] of parts.entries()) {
    const other = parts.findIndex((one, at) => at > index && isOne(part, one))
    if (other < 0) continue
    const [large] = [part, parts[other]].sort((a, b) => b.ink.width * b.ink.height - a.ink.width * a.ink.height)
    const ink = around([part.ink, parts[other].ink])
    return wholeSymbols([...parts.slice(0, index), { ...large, kind: '符號', ink, place: ink }, ...parts.slice(index + 1).filter((one) => one !== parts[other])])
  }
  return parts
}

function partsOnScreen(picture, everything, isBar = false) {
  const nodes = flat(everything.system).filter(({ frame }) => frame[2] > 0 && frame[3] > 0)
  const { screen, top: edge } = withoutCovered(nodes, everything)
  // A card can begin where the bar ends. A row of pixels above it shows its edge.
  const bar = nodes.filter(({ type, frame }) => type === 'NavigationBar' && frame[1] < 120).map(({ frame }) => frame[1] + frame[3] - 1)
  const keyboard = nodes.filter(({ type, identifier, frame }) => (type === 'Keyboard' || identifier === 'SystemInputAssistantView') && frame[2] >= screen.screen[2] * 0.9).map(({ frame }) => frame[1])
  const top = Math.max(54, edge, ...bar)
  const tabs = nodes.filter(({ type, frame }) => type === 'TabBar' && frame[1] > screen.screen[3] / 2).map(({ frame }) => frame[1])
  const below = { x: 0, y: top, width: screen.screen[2], height: Math.min(screen.screen[3], ...[...keyboard, ...tabs].map((edge) => edge - 3)) - top }
  const above = nodes.findLast(({ type, frame }) => type === titleBar && frame[1] < 120)?.frame
  if (isBar && !above) return undefined
  const page = isBar ? box(above) : below
  const seen = partsIn(picture, page, screen)
  const isCorner = ({ ink }) => edge > 0 && ink.y < top + 2 && (ink.x < 1 || right(ink) > page.width - 1)
  const isOfBar = ({ kind, ink }) => !isBar && kind === '線' && bottom(ink) <= Math.max(...bar) + 1.1
  return {
    parts: nested(withNames(wholeSymbols(seen.parts.filter((part) => !isCorner(part) && !isOfBar(part))))), ground: seen.page, carets: seen.carets, page, screen,
    cells: nodes.filter(({ type }) => type === 'Cell').map(({ frame }) => box(frame)),
  }
}

/**
 * What somebody wrote down from a picture of Apple, which has no words that a program can read. Behind a photo by itself is
 * whatever the page of Apple has there, such as a map, so there the ground may be left out.
 */
function writtenParts({ parts, ground }) {
  const list = parts.map(({ at, colour, ...part }) => ({ ...part, ink: box(at), place: box(at), colour: colour && colourOf(colour) }))
  const photos = list.filter(({ kind }) => kind === '圖')
  if (!ground && !list.every((one) => photos.some(({ ink }) => holds(ink, one.ink, 1)))) throw Error('少了 ground：只有照片可以不寫底色')
  return { parts: nested(list), ground: ground && colourOf(ground), page: { x: 0, y: 0, width: 402, height: 874 }, isWritten: true }
}

/**
 * The parts in the region: `in` names what is in it, and the rows around that belong to it as a whole. What `beside`
 * names is not compared, and nothing on a shape that it names. A shape in `named` is a part, also when it is a card.
 */
function within({ parts: all, cells = [], page, ground, ...more }, wanted, beside = [], named = []) {
  const shapes = [...all.filter(({ kind, name }) => kind === '底' && beside.includes(name)), ...beside.filter(Array.isArray).map((place) => ({ ink: box(place) }))]
  const parts = all.filter((one) => !beside.includes(one.name) && !one.beside && !shapes.some(({ ink }) => holds(ink, one.ink, 1)))
  let region = wanted ? page : around(parts.map(({ ink }) => ink))
  if (wanted?.every((one) => typeof one === 'number')) region = box(wanted)
  else if (wanted) {
    region = around(wanted.map((name) => {
      const found = all.find((one) => one.name === name)
      if (!found) throw Error(`in：沒有「${name}」，有的：${all.map((one) => one.name).join('、')}`)
      const { ink } = found
      const cell = cells.filter((one) => contains(one, [ink.x + ink.width / 2, ink.y + ink.height / 2])).sort((a, b) => a.height - b.height)[0]
      return cell && cell.height >= ink.height ? cell : ink
    }))
    const [x, y] = [Math.max(region.x, page.x), Math.max(region.y, page.y)]
    region = { x, y, width: Math.min(right(region), right(page)) - x, height: Math.min(bottom(region), bottom(page)) - y }
  }
  // A photo can begin behind the bar, and the buttons of the bar lie on it.
  const onPage = ({ ink }) => ({ ...ink, y: Math.max(ink.y, page.y), height: bottom(ink) - Math.max(ink.y, page.y) })
  const isIn = (one) => holds(region, onPage(one), 2) && one !== card
  // The rows of a card stand on the card, also when the region is all its rows.
  const isOfRows = ({ is, ink }) => !['Menu', 'TextField', 'TextEditor'].includes(is?.type) && cells.some((cell) => Math.abs(cell.width - ink.width) < 4 && holds(ink, cell, 2))
  const card = all.filter((one) => one.kind === '底' && one.colour && (!holds(region, one.ink, 2) || (isOfRows(one) && !named.includes(one.name))) && holds(one.ink, region, 2)).sort((a, b) => a.ink.height - b.ink.height)[0]
  const seen = parts.filter((one) => onPage(one).height > 0)
  return { ...more, ground: card?.colour ?? ground, card: card && { ...card, isOfRows: isOfRows(card) }, page, region, all, parts: seen.filter(isIn), others: seen.filter((one) => one !== card && !isIn(one)) }
}

/** A tag, or what stands on one. */
const isOfTag = ({ is, in: on }) => is?.type === 'Tag' || on?.is?.type === 'Tag'

/** Whether a part is one more of the same, such as the name in the next row of a list. */
function isSame(a, b) {
  if (isOfTag(a) && isOfTag(b)) return a.kind === b.kind
  if (a.kind !== b.kind || (Math.abs(a.ink.x - b.ink.x) > mostOfInk && Math.abs(right(a.ink) - right(b.ink)) > mostOfInk)) return false
  // A card is as high as what stands on it.
  const isCard = a.kind === '底' && a.ink.width > 300 && Math.abs(a.ink.width - b.ink.width) < mostOfInk && a.colour && b.colour && apart(a.colour, b.colour) <= mostOfColour
  if (a.kind !== '字') return isCard || Math.abs(a.ink.height - b.ink.height) < mostOfInk
  return a.is?.font && b.is?.font ? a.is.font === b.is.font : apart(a.colour, b.colour) < 30
}

// ── Comparing ──────────────────────────────────────────────────────────────────────────────────────────────────────────

/**
 * The frame of a text can be that of its whole row, or as high as the symbol beside it. Then it says nothing about the words.
 * A line is at most 1.4 times as high as the Chinese letters in it.
 */
const isTight = ({ kind, place, ink, is }) => Boolean(is) && (kind !== '字' || (is.type === 'Text' && place.height < Math.max(ink.height * 1.5, 24)))

/** Where two parts that belong together are: by their frames when both have one that fits them, otherwise by what is drawn. */
function placesOf(own, theirs) {
  // Around glass the frame ends before its rim. When only one side has a frame of its own, both are measured by what is drawn.
  const isDrawn = own.kind !== '字' && theirs.kind !== '字' && (own.place === own.ink) !== (theirs.place === theirs.ink)
  // One letter of iOS without a name of its own is found as a symbol.
  const isLetter = own.kind === '字' && theirs.kind === '符號'
  const isByFrame = !isDrawn && !isLetter && isTight(own) && (isTight(theirs) || theirs.kind !== '字')
  // A label of iOS is as wide as its column, a `Text` as its words: only what is drawn says where the words begin and end.
  const isWide = isByFrame && [own, theirs].some(({ kind, place, ink }) => kind === '字' && place.width > ink.width + 8)
  const placeOf = ({ place, ink }) => (!isByFrame ? ink : isWide ? { ...place, x: ink.x, width: ink.width } : place)
  return { ours: placeOf(own), there: placeOf(theirs), isByFrame: (isByFrame && !isWide) || own.kind !== '字' }
}

const isUpright = ({ kind, is, ink }) => kind === '符號' && !is && ink.width < 8 && ink.height > ink.width * 3

/** Its spokes are darker one after the other, so their colour is that of the moment. */
const isSpinner = ({ is, ink }) => ['ProgressView', 'ActivityIndicator'].includes(is?.type) && Math.max(ink.width, ink.height) < 45

/** The lines of a text, each with the place and the height of what is drawn: rows of pixels in which something changes, with empty rows between. */
const linesOf = (picture, { x, y, width, height }) => askPicture(picture, ['lines', x, y, width, height], () => {
  const { left, top, right: end, bottom: last } = picture.pixels({ x, y: y - 0.5, width, height: height + 1 })
  const lines = []
  for (let row = top; row < last; row += 1) {
    let isInk = false
    for (let column = left + 1; column < end && !isInk; column += 1) isInk = apart(picture.at(column, row), picture.at(column - 1, row)) > 24
    if (!isInk) continue
    const line = lines.at(-1)
    if (line && row - line.end <= picture.scale) line.end = row
    else lines.push({ start: row, end: row })
  }
  return lines.map(({ start, end: until }) => ({ y: start / picture.scale, height: (until + 1 - start) / picture.scale })).filter(({ height: one }) => one > 3)
})

/** How far the lines of a text stand apart, or nothing when it has only one. */
function lineSpace({ ink }, picture) {
  const middles = picture ? linesOf(picture, ink).map(({ y, height }) => y + height / 2) : []
  const spaces = middles.slice(1).map((one, index) => one - middles[index]).sort((a, b) => a - b)
  return spaces[Math.floor(spaces.length / 2)]
}

/** How far the ink of a line goes above and below the line on which the letters stand, as a share of their size: 國 is higher than To and lower than Type. */
function reachOf({ name, is }) {
  const words = (is?.words ?? is?.label ?? name).replace(/ 的字(?: \d+)?$/, '')
  if (/[\u3040-\u30ff\u4e00-\u9fff]/.test(words)) return { up: 0.84, down: 0.07 }
  return { up: /[A-Zbdfhklt\d]/.test(words) ? 0.73 : 0.53, down: /[gjpqy(),;]/.test(words) ? 0.21 : 0 }
}
const shareOf = (part) => reachOf(part).up + reachOf(part).down

/** The place of words, as if their first and last line had the highest and the lowest letters. */
function asHighAsAll(part, picture) {
  const { up, down } = reachOf(part)
  const size = lineOf(part, picture, false) / (up + down)
  const y = part.ink.y - (0.84 - up) * size
  return { ...part.ink, y, height: bottom(part.ink) + (0.21 - down) * size - y }
}

/** How high one line of a text is. A line of iOS is about 1.4 times as high as what is drawn in it. */
function lineOf({ ink, place, lines = 1 }, picture, isByFrame, lineHeight) {
  if (!picture) return ink.height / (1 + (lines - 1) * 1.4)
  const heights = linesOf(picture, ink).map(({ height }) => height)
  if (heights.length === 0) return ink.height
  return isByFrame ? place.height - (heights.length - 1) * lineHeight : Math.max(...heights)
}

/** How round the corners of a shape are, or nothing when something covers one of them. */
function cornerOf({ corner, kind, place }, picture) {
  if (corner !== undefined || !['底', '圖'].includes(kind) || !picture) return corner
  try {
    return askPicture(picture, ['corner', place], () => picture.corner(place))
  } catch {
    return undefined
  }
}
const isRound = ({ width, height }, corner) => corner > Math.min(width, height) * 0.4

/** The next thing on every side that has a partner, and the sides of the shape around it when nothing stands between. */
function neighbours(pairs, side, edges) {
  const relations = new Map()
  const size = (pair) => pair[side].width * pair[side].height
  const shapeOf = (pair) => pairs.filter((other) => other !== pair && (other.own.kind === '底' || other.own.is?.type === 'Avatar') && holds(other[side], pair[side], 1) && size(other) > size(pair))
    .sort((a, b) => size(a) - size(b))[0] ?? edges
  const shapes = new Map(pairs.map((pair) => [pair, shapeOf(pair)]))
  for (const pair of pairs) {
    const place = pair[side]
    const inside = shapes.get(pair)
    // The symbol in a button is measured to its button, and the button to what stands beside it.
    const beside = pairs.filter((other) => other !== pair && shapes.get(other) === inside && !holds(other[side], place, 1) && !holds(place, other[side], 1))
    const across = beside.filter(({ [side]: one }) => one.y < bottom(place) - 0.5 && bottom(one) > place.y + 0.5)
    const down = beside.filter(({ [side]: one }) => one.x < right(place) - 0.5 && right(one) > place.x + 0.5)
    const nearest = (list, distance) => list.map((one) => [distance(one[side]), one]).filter(([by]) => by > -4).sort((a, b) => a[0] - b[0])[0]?.[1]
    const add = (kind, a, b) => relations.set([kind, a.name, b.name].join('\u0000'), { kind, a, b, inside })
    const left = nearest(across, (one) => place.x - right(one))
    const next = nearest(across, (one) => one.x - right(place))
    const above = nearest(down, (one) => place.y - bottom(one))
    const below = nearest(down, (one) => one.y - bottom(place))
    if (left) add('左右', left, pair)
    else add('左邊', inside, pair)
    if (next) add('左右', pair, next)
    else add('右邊', inside, pair)
    if (above) add('上下', above, pair)
    else if (inside !== edges) add('上緣', inside, pair)
    if (below) add('上下', pair, below)
    else if (inside !== edges) add('下緣', inside, pair)
  }
  return relations
}

const distance = {
  左右: (a, b) => b.x - right(a), 上下: (a, b) => b.y - bottom(a),
  左邊: (a, b) => b.x - a.x, 右邊: (a, b) => right(a) - right(b), 上緣: (a, b) => b.y - a.y, 下緣: (a, b) => bottom(a) - bottom(b),
}
/** What a distance up or down reaches over. */
const roomOf = {
  上下: (a, b) => [bottom(a), b.y], 上緣: (a, b) => [a.y, b.y], 下緣: (a, b) => [bottom(b), bottom(a)],
}
function isBetween(one, side, kind, a, b) {
  const [from, to] = roomOf[kind](a[side], b[side])
  return one !== a && one !== b && one[side].y > from - 1 && bottom(one[side]) < to + 1
}
/** A text with more lines in one picture stands beside this distance: `a` and `b` are as far apart as its words are long. */
const hasOtherLines = (pairs, kind, a, b) => roomOf[kind] && pairs.some((one) => one.own.kind === '字'
  && Math.abs(one.ours.height - one.there.height) > 8 && ['ours', 'there'].every((side) => isBetween(one, side, kind, a, b)))
const inWords = (kind, a, b) =>
  kind === '左右' ? `${a}，到右邊的 ${b}` : kind === '上下' ? `${a}，到下面的 ${b}` : `${b}，到${a}的${kind}`

/** The letters or the symbol on an avatar. iOS calls it a button. */
const letteredOn = ({ parts }, avatar) => parts.find((one) => one !== avatar && ['字', '符號'].includes(one.kind) && holds(avatar.ink, one.ink, 1))

/**
 * Which part of ours is which part of iOS. `same` says it; what has the same name belongs together without that. One part of
 * ours can stand for several of iOS, such as words for a bubble with its words: the first says where it is, the one of the
 * same kind how large it is.
 */
function partners(own, ios, same = {}) {
  const part = ({ parts }, name, whose) => {
    const one = parts.find((other) => other.name === name)
    if (!one) throw Error(`same：${whose}沒有「${name}」，有的：${parts.map((other) => other.name).join('、')}`)
    return one
  }
  const pairs = Object.entries(same).map(([name, theirs]) => ({ own: part(own, name, '我們的圖'), theirs: [theirs].flat().map((one) => part(ios, one, 'iOS 的圖')) }))
  for (const one of own.parts) {
    if (pairs.some((pair) => pair.own === one)) continue
    const other = ios.parts.find((their) => their.name === one.name && !pairs.some(({ theirs }) => theirs.includes(their)))
    if (other) pairs.push({ own: one, theirs: [other] })
  }
  for (const { own: avatar, theirs: [photo] } of pairs.filter((pair) => pair.own.is?.type === 'Avatar' && pair.own.kind === '圖')) {
    const [one, other] = [letteredOn(own, avatar), letteredOn(ios, photo)]
    if (one && other && !pairs.some((pair) => pair.own === one || pair.theirs.includes(other))) pairs.push({ own: one, theirs: [other] })
  }
  for (const pair of pairs) {
    const [first] = pair.theirs
    const areWords = pair.own.kind === '字' && first.kind === '字'
    // The pieces of one text, where iOS gives a name only to the whole row.
    const theirs = areWords && pair.theirs.length > 1 ? { ...first, is: undefined, ink: around(pair.theirs.map(({ ink }) => ink)) } : first
    Object.assign(pair, { name: pair.own.name }, placesOf(pair.own, theirs))
    const [a, b] = [pair.own, theirs].map(reachOf)
    // Words with other letters: both as high as if they had all.
    if (pair.ours === pair.own.ink && areWords && (a.up !== b.up || a.down !== b.down)) {
      Object.assign(pair, { ours: asHighAsAll(pair.own, own.picture), there: asHighAsAll(theirs, ios.picture) })
    }
  }
  return pairs
}

/** iOS leaves so much at the edge of a page or a card, and between two texts of a row. */
const leastRoom = { 左邊: 16, 右邊: 16, 左右: 6 }
/**
 * Whether only the length of the words says how far it is: a text begins at the same place in both pictures and ends
 * somewhere else, or it is in the middle. A shape that is as wide as its words is measured on both sides.
 */
function isFree(kind, a, b, inside, wide) {
  if (!leastRoom[kind] || inside.ours.width < wide * 0.7) return false
  const from = (pair, side) => ({ left: pair[side].x - inside[side].x, right: right(inside[side]) - right(pair[side]) })
  const isFixed = (pair, by) => Math.abs(by(from(pair, 'ours')) - by(from(pair, 'there'))) <= mostOfInk
  const isText = (pair) => pair.own?.kind === '字'
  if (kind === '左右') return isText(a) && isFixed(a, ({ left }) => left) && isFixed(b, (one) => one.right)
  return isText(b) && (isFixed(b, (one) => (kind === '右邊' ? one.left : one.right)) || isFixed(b, (one) => (one.left - one.right) / 2))
}

/**
 * Every difference between two pictures: { key, what, own, ios }. `known` are the parts that have a partner in another
 * state: the name above the words is compared once, not in every state again. `isOfList`: the component says how the list looks, so
 * a card on one side only is its own difference.
 */
export function differences(own, ios, pairs, known = { own: [], ios: [] }, isOfList = false) {
  const found = []
  const add = (key, what, ours, theirs, about = []) => found.push({ key, what, own: ours, ios: theirs, isOfTag: about.some(isOfTag) })
  // One person has a photo and the other two letters: that is compared only when both have letters or a symbol.
  const isInPhoto = (one) => {
    const avatar = pairs.find((pair) => pair.own.is?.type === 'Avatar' && [pair.own, pair.theirs[0]].some((photo) => photo !== one && holds(photo.ink, one.ink, 1) && [own, ios].some(({ parts }) => parts.includes(one) && parts.includes(photo))))
    return avatar ? !letteredOn(own, avatar.own) || !letteredOn(ios, avatar.theirs[0]) : one.inside
  }
  const isKnown = (one, side) => isInPhoto(one) || side.some((other) => isSame(one, other))
  for (const one of ios.parts) if (!pairs.some(({ theirs }) => theirs.includes(one)) && !isKnown(one, known.ios)) add(`iOS 的 ${one.name}`, '我們沒有', undefined, undefined, [one])
  for (const one of own.parts) if (!pairs.some((pair) => pair.own === one) && !isKnown(one, known.own)) add(one.name, 'iOS 沒有', undefined, undefined, [one])

  // Glass and pale words let the page shine through: they differ by a part of what the page differs, which is a line of its own.
  const shift = own.ground.map((value, channel) => value - ios.ground[channel])
  const isGroundOther = apart(own.ground, ios.ground) > (ios.isWritten ? 6 : mostOfColour)
  const isShining = (ours, theirs) => isGroundOther && ours.every((value, channel) => {
    const by = value - theirs[channel]
    return by >= Math.min(0, shift[channel]) - mostOfColour && by <= Math.max(0, shift[channel]) + mostOfColour
  })
  // The same letters stand one point lower in the frame that UIKit gives them.
  const allowedUp = (a, b) => (allowed(a, b) === most && [a, b].some(({ own: part }) => part?.kind === '字') ? mostOfLine : allowed(a, b))
  const allowed = (...some) => (some.every(({ isByFrame }) => isByFrame) && !ios.isWritten ? most : mostOfInk)
  const compare = (name, what, ours, theirs, by, part) => {
    if (Math.abs(ours - theirs) > by) add(`${name}｜${what}`, what, round(ours), round(theirs), part && [part])
  }
  for (const pair of pairs) {
    const theirs = pair.theirs.find(({ kind }) => kind === pair.own.kind) ?? pair.theirs[0]
    if (pair.own.kind === '字' && theirs.kind === '字') {
      const isByFrame = !ios.isWritten && isTight(pair.own) && isTight(theirs)
      const lineHeight = own.screen?.own?.find(({ facts }) => facts.name === 'Text' && facts.label === pair.own.is?.label)?.facts.tokens?.find((token) => token.lineHeight)?.lineHeight ?? 22
      const inTheirWords = isByFrame ? 1 : shareOf(theirs) / shareOf(pair.own)
      compare(pair.name, '字高', lineOf(pair.own, own.picture, isByFrame, lineHeight) * inTheirWords, lineOf(theirs, ios.picture, isByFrame, lineHeight), isByFrame ? mostOfLine : mostOfInk, pair.own)
      const [space, there] = [lineSpace(pair.own, own.picture), lineSpace(theirs, ios.picture)]
      if (space && there) compare(pair.name, '行距', space, there, mostOfLine, pair.own)
    // The page says how large a photo is.
    } else if (pair.own.is?.type !== 'Photo' && !pairs.some((other) => other !== pair && holds(pair.ours, other.ours, 1))) {
      if (pair.own.kind !== '線') compare(pair.name, '寬', pair.ours.width, pair.there.width, allowed(pair), pair.own)
      // iOS makes a menu as high as its rows, and a line between two things is as long as what stands beside it.
      if (pair.own.is?.type !== 'Menu' && !isUpright(pair.own)) compare(pair.name, '高', pair.ours.height, pair.there.height, allowed(pair), pair.own)
    }
    const [corner, there] = [cornerOf(pair.own, own.picture), cornerOf(theirs, ios.picture)]
    if (corner !== undefined && there !== undefined && !(isRound(pair.own.ink, corner) && isRound(theirs.ink, there))) compare(pair.name, '圓角', corner, there, mostOfInk, pair.own)
    const colours = isSpinner(pair.own) || isSpinner(theirs) ? [] : [pair.own.colour, theirs.colour]
    // A picture of Apple is smaller, so its thin lines are paler.
    if (colours.length > 0 && colours.every(Boolean) && pair.own.kind !== '圖' && theirs.kind !== '圖' && apart(...colours) > (ios.isWritten ? 60 : mostOfColour) && !isShining(...colours)) {
      add(`${pair.name}｜顏色`, '顏色', ...colours.map(hex), [pair.own])
    }
  }
  const isPlain = (ground) => pageGrounds.some((one) => apart(ground, colourOf(one)) <= mostOfColour)
  if (isGroundOther && ![own.ground, ios.ground].every(isPlain)) add('底色｜顏色', '顏色', hex(own.ground), hex(ios.ground))

  // Where the cards of a list stand is what iOS does, unless the component changes it.
  if (own.card && ios.card && (isOfList || !own.card.isOfRows)) {
    compare('卡片', '左邊', own.card.ink.x, ios.card.ink.x, most)
    compare('卡片', '右邊', own.page.width - right(own.card.ink), ios.page.width - right(ios.card.ink), most)
    const [corner, there] = [cornerOf(own.card, own.picture), cornerOf(ios.card, ios.picture)]
    if (corner !== undefined && there !== undefined) compare('卡片', '圓角', corner, there, mostOfInk)
  }

  // A row on a card ends at the edge of its card, in a list without cards at the edge of the screen. iOS leaves 20 there and 16 here.
  const listMargin = !own.card === !ios.card ? 0 : own.card ? 4 : -4
  if (listMargin !== 0 && isOfList) add('卡片', own.card ? 'iOS 沒有' : '我們沒有')
  const edges = { name: '畫面', isByFrame: true, ours: { ...(own.card?.ink ?? own.page) }, there: { ...(ios.card?.ink ?? ios.page) } }
  const relations = new Map([...neighbours(pairs, 'there', edges), ...neighbours(pairs, 'ours', edges)])
  for (const { kind, a, b, inside } of relations.values()) {
    if ([a, b].some((pair) => pair.own?.is?.type === 'Menu') && ['左邊', '右邊'].includes(kind)) continue
    // Something else covers this side on the picture of Apple.
    if ([a, b].some((pair) => pair.theirs?.[0].hidden === kind)) continue
    if (hasOtherLines(pairs, kind, a, b)) continue
    // Something else stands between them, and its distance to what is below it is compared.
    if (kind === '上下' && pairs.some((one) => ['ours', 'there'].every((side) => isBetween(one, side, kind, a, b)) && relations.has(['上下', one.name, b.name].join('\u0000')))) continue
    // Where iOS has the state below the name, everything below it is farther away.
    const about = [a.own, b.own, ...pairs.filter((one) => roomOf[kind] && isOfTag(one.own) && isBetween(one, 'there', kind, a, b) !== isBetween(one, 'ours', kind, a, b)).map(({ own: part }) => part)].filter(Boolean)
    const [ours, theirs] = [distance[kind](a.ours, b.ours), distance[kind](a.there, b.there)]
    if (isFree(kind, a, b, inside, own.page.width) && !(ours < Math.min(theirs, leastRoom[kind]) - mostOfInk)) continue
    if (inside === edges && ['左邊', '右邊'].includes(kind) && Math.abs(ours - theirs - listMargin) <= allowed(a, b)) continue
    const isRoom = [ours, theirs].map((one) => one > mostRoom)
    if (isRoom[0] !== isRoom[1]) add(inWords(kind, a.name, b.name), `位置，iOS ${round(theirs)}，我們 ${round(ours)}`, undefined, undefined, about)
    else if (!isRoom[0] && Math.abs(ours - theirs) > (roomOf[kind] ? allowedUp : allowed)(a, b)) add(inWords(kind, a.name, b.name), '距離', round(ours), round(theirs), about)
    if (kind !== '左右') continue
    // Two texts of different length stand alike when their first lines, their middles or their last lines do.
    const isAlike = [0, 0.5, 1].some((share) => {
      const [oursAt, theirsAt] = ['ours', 'there'].map((side) => b[side].y + b[side].height * share - a[side].y - a[side].height * share)
      return Math.abs(oursAt - theirsAt) <= allowedUp(a, b)
    })
    const [oursBy, theirsBy] = ['ours', 'there'].map((side) => b[side].y + b[side].height / 2 - a[side].y - a[side].height / 2)
    if (!isAlike) add(`${a.name}，和右邊的 ${b.name}｜高低`, '高低', round(oursBy), round(theirsBy), about)
  }
  return found
}

// ── What is written ────────────────────────────────────────────────────────────────────────────────────────────────────

function specOf(component) {
  const file = readdirSync(specs, { recursive: true }).find((one) => basename(one) === `${component}.spec.md`)
  return file && readFileSync(join(specs, file), 'utf8')
}

/** Whether the component says how a list looks. Otherwise its rows stand in any list of iOS, with cards or without. */
function setsList(component) {
  const file = readdirSync(specs, { recursive: true }).find((one) => basename(one) === `${component}.spec.md`)
  const code = file ? readdirSync(join(specs, dirname(file))).filter((one) => one.endsWith('.swift')) : []
  return code.some((one) => /\.(listStyle|listRowBackground|listRowInsets)\(/.test(readFileSync(join(specs, dirname(file), one), 'utf8')))
}

/** A row of 「不是 iOS 給的」, which the page shows as well. `Layout：…` is a row of another specification. */
function rowOf(component, title) {
  const [, name = component, item = title] = /^([A-Z]\w+)：(.+)$/.exec(title) ?? []
  const [, section = ''] = specOf(name)?.split(/^## 不是 iOS 給的$/m) ?? []
  return section.split(/^## /m)[0].split('\n').find((line) => line.startsWith('|') && line.split('|')[1].trim() === item)
}

const measures = new Map(readMeasures().map((one) => [one.id, one]))
const measureOf = (id) => measures.has(id) && measureAll([measures.get(id)], folder)[0]
const kindOf = (measure) => (isDistance(measure) ? ['距離', '位置', '高低'] : isOfColour(measure) ? ['顏色'] : measure.what === 'corner' ? ['圓角'] : ['寬', '高', '字高', '行距'])
/** The words that a measure and a picture both have for a part: `Cell(木工入門.pdf…) > Image` is about 木工入門.pdf. */
const wordsOf = ({ from, to }) => [from, to].filter(Boolean).map((one) => (/\(([^)…]+)/.exec(one)?.[1] ?? one).replace(/^\w+: |…$/g, ''))
/** A picture of Apple can be of an older iOS or have larger words. Then the recording says how it is now. */
function faultOfMeasure(measure, reason, { key, what }) {
  if (!measure) return `沒有「${reason}」`
  if (!kindOf(measure).includes(what)) return `「${reason}」量的不是${what}`
  if (!wordsOf(measure.ours).some((one) => key.includes(one))) return `「${reason}」量的是別的東西：${wordsOf(measure.ours).join('、')}`
  return measure.state === 'different' ? `「${reason}」跟現在的 iOS 不一樣` : ''
}

/** What is wrong with a reason for a difference, or nothing. */
function faultOf(component, reason, difference, { find = rowOf, measure = measureOf, isPicture = false } = {}) {
  const { what, own, ios } = difference
  if (reason in byUser) return byUser[reason](difference) ? '' : `「${reason}」說的不是${what}`
  if (reason.startsWith('使用者：')) return `使用者沒有決定過「${reason.slice(4)}」`
  if (reason.startsWith('實測：')) return isPicture ? faultOfMeasure(measure(reason.slice(3)), reason, difference) : '「實測：」只說明 Apple 的圖，兩邊都是錄的就改到一樣'
  const row = find(component, reason)
  if (!row) return `規格的「不是 iOS 給的」沒有「${reason}」這一列`
  const said = numbersIn(row)
  const missing = [own, ios].filter((one) => typeof one === 'number' && !said.some((number) => Math.abs(number - Math.abs(one)) <= 0.5))
  return missing.length > 0 ? `「${reason}」那一列沒有寫 ${missing.join('、')}` : ''
}

/** What the picture of ours looked like when somebody judged it. */
const signOf = ({ parts }) => createHash('sha256').update(JSON.stringify(parts.map(({ name, kind, ink, colour }) =>
  [name, kind, ...[ink.x, ink.y, ink.width, ink.height].map((one) => Math.round(one)), colour ? hex(colour) : '']))).digest('hex').slice(0, 10)

/** The parts of a screen that are compared nowhere: `beside` says why, and which. */
const namesBeside = (beside = {}, screen) => Object.values(beside[screen] ?? {}).flat()

/** Both sides of a pair, or the names of the screens that nobody recorded yet. */
/** A name with the time of the recording in it is another one every time. `Button(你的iMessage, …)` in what is written stands for it. */
function withOpenNames(parts, written) {
  const open = [...new Set(written.match(/\w+\([^()]*…\)/g))].filter((name) => !parts.some((part) => part.name.includes(name)))
    .map((name) => ({ name, all: new RegExp(`^${name.split('…').map((piece) => piece.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).join('[^)]*')}`) }))
  return parts.map((part) => ({ ...part, name: open.reduce((now, { name, all }) => now.replace(all, name), part.name) }))
}

function open({ ours, ios, same = {}, because }, recorded, beside = {}, screens = []) {
  const missing = []
  const at = (one, named) => {
    const isBar = one.in?.includes(titleBar)
    const screen = one.picture ?? `${screenOf(one)}${isBar ? ` ${titleBar}` : ''}`
    const found = one.picture ? writtenParts(one) : recordedParts(join(recorded, one.example), one.screen ?? 'standard', isBar)
    if (!found) missing.push(screen)
    const says = ({ name, is }) => one.words?.[name] && { ...is, words: one.words[name] }
    const parts = found && { ...found, parts: withOpenNames(withEdges(found.parts, screens), JSON.stringify([one, named, beside, because])).map((part) => ({ ...part, is: says(part) || part.is })) }
    return parts && { ...within(parts, isBar ? undefined : one.in, namesBeside(beside, screen), named), name: screen }
  }
  const [own, theirs] = [at(ours, Object.keys(same)), at(ios, Object.values(same).flat())]
  return missing.length > 0 ? { missing } : { missing, own, ios: { ...theirs, ground: theirs.ground ?? own.ground } }
}
const screenOf = ({ example, screen = 'standard' }) => `${example}/${screen}`

/** Every pair with both its sides, or with what is wrong in how it is written. */
function opened({ pairs, beside }, recorded) {
  const screens = pairs.flatMap(({ ours, ios }) => [ours, ios]).filter(({ picture }) => !picture)
    .flatMap((one) => recordedParts(join(recorded, one.example), one.screen ?? 'standard')?.parts ?? [])
  return pairs.map((pair) => {
    try {
      const sides = open(pair, recorded, beside, screens)
      return { pair, ...sides, matches: sides.own ? partners(sides.own, sides.ios, pair.same) : [] }
    } catch (error) {
      return { pair, missing: [], matches: [], problem: error.message }
    }
  })
}

function judge(component, { pair, own, ios, missing, matches, problem }, all) {
  if (problem) return { pair, faults: [problem], missing, count: 0 }
  if (missing.length > 0) return { pair, faults: [], missing, count: 0 }
  const faults = []
  const reasons = new Map(Object.entries(pair.because ?? {}).flatMap(([reason, keys]) => keys.map((key) => [key, reason])))
  const elsewhere = all.filter((other) => other.pair !== pair).flatMap((other) => other.matches)
  const found = differences(own, ios, matches, { own: elsewhere.map((one) => one.own), ios: elsewhere.flatMap(({ theirs }) => theirs) }, setsList(component))
  for (const one of found) {
    const says = one.own === undefined ? one.what : `iOS ${one.ios}，我們 ${one.own}`
    const reason = reasons.get(one.key)
    const fault = reason && faultOf(component, reason, one, { isPicture: Boolean(pair.ios.picture) })
    if (!reason || fault) faults.push(`${one.key}：${says}${fault ? `。${fault}` : ''}`)
  }
  for (const key of reasons.keys()) if (!found.some((one) => one.key === key)) faults.push(`「${key}」沒有不一樣，because 裡不用寫`)
  const sign = signOf(own)
  if (pair.seen !== sign) faults.push(pair.seen ? '我們的圖變了，要再看一次（--judged）' : '還沒有人看過（--judged）')
  return { pair, faults, missing, count: own.parts.length + ios.parts.length, sign, own, ios }
}

/**
 * What stands on a picture and in no pair of it: a screen can show more than one state, of iOS as well as of ours. The card on
 * which a pair stands is compared with it.
 */
function forgottenParts({ beside = {} }, results) {
  const sides = results.flatMap(({ own, ios }) => (own ? [own, ios] : []))
  return [...Map.groupBy(sides, ({ name }) => name)].flatMap(([screen, regions]) => {
    const compared = regions.flatMap(({ parts, card }) => (card ? [...parts, card] : parts))
    const known = namesBeside(beside, screen)
    return [
      ...regions[0].others.filter((one) => !one.inside && !compared.some((other) => other.name === one.name || isSame(one, other))).map(({ name }) => `${screen} 的 ${name}：沒有比`),
      ...known.filter((name) => typeof name === 'string' && !regions[0].all.some((one) => one.name === name)).map((name) => `beside：${screen} 沒有「${name}」`),
    ]
  })
}

/** Where the table of the specification says that iOS does the same as this example. */
function doneIn(text, id) {
  return (tableIn(text).rows ?? []).filter(({ examples }) => examples.includes(id)).map(({ place }) => place)
}

const files = new Map(readdirSync(specs, { recursive: true }).filter((file) => file.endsWith(ending)).map((file) => [basename(file, ending), join(specs, file)]))
const writtenFor = (component) => (files.has(component) ? JSON.parse(readFileSync(files.get(component), 'utf8')) : { pairs: [] })

/** `without` says why a state has no pair. */
const whyWithout = /^(iOS 沒有這種狀態|整個畫面是 iOS 的|找不到圖)：.{4,}|^跟 ?(?:([A-Z]\w+) 的)?「([\w-]+)」一樣：.{2,}/
/** The state that this one is like, of the same component or of another. */
function sameAs(sentence, component) {
  const [, , other = component, id] = whyWithout.exec(sentence ?? '') ?? []
  return id && { component: other, id }
}
/** Its recording on an iPad is `itemrow-open-ipad`. */
const isCompared = (component, { pairs }, id) => pairs.some(({ ours }) => Object.values(devices).some(({ suffix }) => ours.example === exampleName(component, id) + suffix))

/** What a state shows that the state, which it says to be like, does not show. */
function unlike(component, { without = {}, beside = {} }, resultsOf, recorded) {
  return Object.entries(without).filter(([, sentence]) => sameAs(sentence, component)).flatMap(([id, sentence]) => {
    const like = sameAs(sentence, component)
    const isOfBar = ({ own }) => own?.name.endsWith(` ${titleBar}`)
    const [bars, pages] = [true, false].map((isBar) => resultsOf(like.component).filter((one) => one.own && isOfBar(one) === isBar))
    const example = exampleName(component, id)
    // The title bar is compared by itself, so it is only looked at when somebody compared one.
    return [[pages, false], ...(bars.some(({ own }) => own.name.startsWith(`${exampleName(like.component, like.id)}/`)) ? [[bars, true]] : [])].flatMap(([sides, isBar]) => {
      // What nobody compared there is a line of that state, and what `beside` explains there is explained here as well.
      const compared = sides.flatMap(({ own }) => own.all)
      const screen = `${example}/standard${isBar ? ` ${titleBar}` : ''}`
      const found = recordedParts(join(recorded, example), 'standard', isBar)
      if (!found) return [`${id}：還沒有錄影 ${screen}`]
      return within(found, undefined, namesBeside(beside, screen)).parts.filter((one) => !compared.some((other) => isSame(one, other)))
        .map(({ name }) => `${screen} 的 ${name}：「${like.id}」沒有這樣的零件`)
    })
  })
}

/** The examples of a component that no pair and no sentence speaks of. Nothing to compare with is what the table says. */
function forgotten(component, written, text = specOf(component)) {
  const { without = {} } = written
  const known = components.find((one) => one.component === component)
  return known.examples.filter((example) => !isProof(known, example)).flatMap(({ id }) => {
    const places = doneIn(text, id)
    if (isCompared(component, written, id)) return []
    const like = sameAs(without[id], component)
    if (like && !isCompared(like.component, like.component === component ? written : writtenFor(like.component), like.id)) return [`${id}：「${like.id}」自己也沒有比`]
    if (without[id]) return whyWithout.test(without[id]) ? [] : [`${id}：要寫「iOS 沒有這種狀態：<在哪裡找過>」、「整個畫面是 iOS 的：<哪一個>」、「跟「<狀態>」一樣：<差在哪裡>」、「跟 <元件> 的「<狀態>」一樣：<差在哪裡>」，或「找不到圖：<在哪裡找過>」`]
    if (places.length > 0 && places.every((place) => place.startsWith(nothing))) return []
    return [`${id}：沒有拿 iOS 的圖來比${places.length > 0 ? `：${places.filter((place) => !place.startsWith(nothing)).join('；')}` : '，也沒有寫「iOS 沒有這種狀態：…」'}`]
  })
}

// ── Pictures of Apple ──────────────────────────────────────────────────────────────────────────────────────────────────

/** The picture as a PNG of the browser, because Apple sends JPEG and WebP, and the sha of what was sent. */
async function fetched(what) {
  const address = /^https?:/.test(what) || existsSync(what) ? what : join(folder, what)
  const bytes = existsSync(address) ? readFileSync(address) : Buffer.from(await (await fetch(address)).arrayBuffer())
  const sha = createHash('sha256').update(bytes).digest('hex')
  const file = join(root, 'build/pairs', `${sha.slice(0, 16)}.png`)
  if (!existsSync(file)) {
    mkdirSync(dirname(file), { recursive: true })
    const { launch } = await import('./browser.mjs')
    const browser = await launch()
    const page = await browser.newPage()
    const kind = bytes.toString('latin1', 1, 4) === 'PNG' ? 'png' : bytes.toString('latin1', 8, 12) === 'WEBP' ? 'webp' : 'jpeg'
    await page.setContent(`<body style="margin:0"><img style="display:block" src="data:image/${kind};base64,${bytes.toString('base64')}">`)
    await page.locator('img').screenshot({ path: file })
    await browser.close()
  }
  return { file, sha }
}

/** What a program finds in a picture of Apple: words, symbols and shapes with a clear edge. The rim of a glass is too pale. */
function partsOfPicture(file, pixels, region) {
  const picture = new Picture(file, (402 * readFileSync(file).readUInt32BE(16)) / pixels)
  const place = box(region)
  const { page, parts } = partsIn(picture, place)
  return { ground: page, parts: withNames(parts).map((part) => ({ ...part, corner: cornerOf(part, picture), ink: { ...part.ink, x: part.ink.x - place.x, y: part.ink.y - place.y } })) }
}

async function checkPicture({ picture, sha, pixels, region, parts }) {
  const { file, sha: now } = await fetched(picture)
  // A picture of our own recordings is another one every time, but has the same parts.
  if (/^https?:/.test(picture) && sha !== now) return [`Apple 換了這張圖，或 sha 沒寫：${now}`]
  const places = parts.map(({ at }) => box(at))
  return partsOfPicture(file, pixels, region).parts
    .filter(({ ink }) => Math.max(ink.width, ink.height) > 5 && !places.some((place) => holds(place, ink, 3)))
    .map(({ name, ink }) => `圖上的 ${name}（${[ink.x, ink.y, ink.width, ink.height].map(round).join(', ')}）：沒有寫在 parts 裡`)
}

async function printParts([what, pixels, region]) {
  const isBar = pixels === titleBar
  const { file, sha } = pixels && !isBar ? await fetched(what) : {}
  const found = file ? partsOfPicture(file, Number(pixels), region.split(',').map(Number)) : recordedParts(dirname(join(folder, what)), basename(what), isBar)
  if (!found) throw Error(`${folder} 裡沒有 ${what}`)
  const { ground, parts } = found
  if (sha) console.log(`"sha": "${sha}",`)
  console.log(sha ? `"ground": "${hex(ground)}",` : `底色 ${hex(ground)}`)
  for (const { name, kind, ink, colour, corner } of parts) {
    const at = [ink.x, ink.y, ink.width, ink.height].map(round)
    console.log(sha ? `${JSON.stringify({ name, kind, at, corner: corner && round(corner), colour: colour && hex(colour) })},` : [name, kind, at.join(', '), colour && hex(colour)].filter(Boolean).join('｜'))
  }
}

/** Both pictures beside each other, every part in a box with the number that the list beside it has. */
async function show(component, all) {
  const { launch } = await import('./browser.mjs')
  const browser = await launch()
  const page = await browser.newPage({ viewport: { width: 1500, height: 900 }, deviceScaleFactor: 1.5 })
  const side = (title, { parts, region }, image, width, from = { x: 0, y: 0 }) => {
    const zoom = Math.min(1.6, 640 / region.width)
    const at = ({ x, y, width: w, height: h }) => `left:${(x - region.x + 8) * zoom}px;top:${(y - region.y + 8) * zoom}px;width:${w * zoom}px;height:${h * zoom}px`
    const url = `data:image/png;base64,${readFileSync(image).toString('base64')}`
    return `<section><h2>${title}</h2><div class="picture" style="width:${(region.width + 16) * zoom}px;height:${(region.height + 16) * zoom}px;background:#888 url(${url}) no-repeat ${-(region.x + from.x - 8) * zoom}px ${-(region.y + from.y - 8) * zoom}px / ${width * zoom}px auto">
      ${parts.map(({ ink }, index) => `<i style="${at(ink)}"><b>${index + 1}</b></i>`).join('')}</div>
      <ol>${parts.map(({ name, kind, ink }) => `<li>${name}｜${kind}｜${[ink.x, ink.y, ink.width, ink.height].map(round).join(', ')}`).join('')}</ol></section>`
  }
  for (const [index, { pair, faults, own, ios }] of all.entries()) {
    if (!own || !ios) continue
    const image = ({ example, screen = 'standard' }) => join(folder, example, `${screen}.png`)
    const theirs = pair.ios.picture ? await fetched(pair.ios.picture) : { file: image(pair.ios) }
    const width = pair.ios.picture ? (402 * readFileSync(theirs.file).readUInt32BE(16)) / pair.ios.pixels : ios.page.width
    const [x, y] = pair.ios.region ?? [0, 0]
    await page.setContent(`<style>body{font:13px sans-serif;margin:16px}main{display:flex;gap:24px;align-items:flex-start}section{flex:1}h1{font-size:18px}h2{font-size:15px}.picture{position:relative;overflow:hidden;border:1px solid #ccc}
      i{position:absolute;box-shadow:0 0 0 1px #e0007a}b{position:absolute;left:100%;top:-6px;font:bold 10px sans-serif;color:#fff;background:#e0007a;padding:0 2px}ol{padding-left:28px}</style>
      <h1>${component}｜${pair.state}</h1><main>${side('iOS', ios, theirs.file, width, { x, y })}${side('我們的', own, image(pair.ours), own.page.width)}</main>
      <h2>不一樣又沒有原因</h2><ul>${faults.map((one) => `<li>${one}`).join('')}</ul>`)
    const file = join(root, 'build/pairs', `${component}-${index + 1}.png`)
    mkdirSync(dirname(file), { recursive: true })
    await page.screenshot({ path: file, fullPage: true })
    console.log(file)
  }
  await browser.close()
}

// ── Whether it finds what is wrong ─────────────────────────────────────────────────────────────────────────────────────

/** A drawn screen: words are drawn as letters, everything else as a filled shape. `rows` is what iOS tells of a list. */
function drawing(things, rows = []) {
  const scale = 3
  const picture = Object.assign(Object.create(Picture.prototype), { width: 402 * scale, height: 400 * scale, scale, bytes: new Uint8Array(402 * 400 * scale * scale * 3).fill(255) })
  const isCut = (across, down, corner) => across < corner && down < corner && Math.hypot(corner - across, corner - down) > corner
  const fill = ([x, y, width, height], colour, corner = 0) => {
    for (let row = Math.round(y * scale); row < Math.round((y + height) * scale); row += 1) {
      for (let column = Math.round(x * scale); column < Math.round((x + width) * scale); column += 1) {
        const [across, down] = [column / scale - x, row / scale - y]
        if (!isCut(Math.min(across, width - across), Math.min(down, height - down), corner)) picture.colours.set(colourOf(colour), (row * picture.width + column) * 3)
      }
    }
  }
  const children = [...rows]
  const own = []
  for (const { type, label, at, colour = '#000000', corner, isOurs } of things) {
    const [x, y, width, height] = at
    if (isOurs) own.push({ facts: { name: type, label }, frame: at })
    if (type !== 'Text') fill(at, colour, corner)
    else for (let letter = 0; letter * 12 + 8 <= width; letter += 1) fill([x + letter * 12, y + 3, 8, height - 6], colour)
    if (label && !isOurs) children.push({ type, label, frame: at })
  }
  return { ...partsOnScreen(picture, { screen: [0, 0, 402, 400], system: { type: 'Application', frame: [0, 0, 402, 400], children }, own }), name: 'drawn', picture }
}

function selftest() {
  const screen = {
    field: { type: 'TextField', label: '訊息', at: [70, 200, 250, 60], colour: '#eeeeef' },
    words: { type: 'Text', label: '明天見', at: [90, 219, 56, 22] },
    cancel: { type: 'Button', label: '取消', at: [16, 210, 40, 40], colour: '#dddddd' },
    state: { type: 'Text', label: '已編輯', at: [70, 266, 44, 14], colour: '#8a8a8e' },
  }
  const draw = (changed = {}) => within(drawing(Object.values({ ...screen, ...changed }).filter(Boolean)))
  const ios = draw()
  const keys = (own, theirs = ios) => differences(own, theirs, partners(own, theirs)).map(({ key }) => key)
  assert.deepEqual(ios.parts.map(({ name }) => name).sort(), ['Button(取消)', 'Text(已編輯)', 'Text(明天見)', 'TextField(訊息)'])
  assert.deepEqual(keys(draw()), [])
  const moved = (one, by) => ({ ...screen[one], at: screen[one].at.map((value, index) => value + (by[index] ?? 0)) })
  for (const [what, changed, expected] of [
    ['no field around the words', { field: undefined }, 'iOS 的 TextField(訊息)'],
    ['a state that touches the field', { state: moved('state', [0, -6]) }, 'TextField(訊息)，到下面的 Text(已編輯)'],
    ['one point too far to the right', { words: moved('words', [1]) }, 'Text(明天見)，到TextField(訊息)的左邊'],
    ['a button with other corners', { cancel: { ...screen.cancel, corner: 8 } }, 'Button(取消)｜圓角'],
    ['a button that is too large', { cancel: moved('cancel', [-2, -2, 4, 4]) }, 'Button(取消)｜寬'],
    ['another grey', { field: { ...screen.field, colour: '#e4e4e6' } }, 'TextField(訊息)｜顏色'],
    ['something that nobody named', { more: { at: [340, 220, 12, 20], colour: '#ff3b30' } }, '符號'],
    ['larger words', { words: moved('words', [0, -2, 0, 4]) }, 'Text(明天見)｜字高'],
    ['a button that stands higher', { cancel: moved('cancel', [0, -12]) }, 'Button(取消)，和右邊的 TextField(訊息)｜高低'],
  ]) assert.ok(keys(draw(changed)).includes(expected), `${what}: expected „${expected}“, found ${keys(draw(changed)).join(', ') || 'nothing'}`)
  // The other way round, a thing of iOS that we forgot.
  assert.ok(keys(ios, draw({ more: { at: [340, 220, 12, 20], colour: '#ff3b30' } })).includes('iOS 的 符號'))

  const [alone, both] = [draw({ state: undefined }), partners(ios, ios)]
  assert.deepEqual(differences(ios, alone, partners(ios, alone), { own: both.map(({ own }) => own), ios: [] }), [])

  const onGrey = { ...draw({ field: { ...screen.field, colour: '#e4e4eb' } }), ground: [242, 242, 247] }
  assert.deepEqual(keys(onGrey), [], 'What lets the page shine through is a difference of its own')
  assert.deepEqual(keys({ ...onGrey, ground: [226, 226, 231] }), ['底色｜顏色'], 'A ground that iOS does not have is not found')
  assert.ok(keys({ ...draw({ field: { ...screen.field, colour: '#d0d0d4' } }), ground: [242, 242, 247] }).includes('TextField(訊息)｜顏色'))

  const photo = { name: '照片', kind: '圖', at: [16, 5, 164, 164] }
  assert.equal(writtenParts({ parts: [photo, { name: '更多', kind: '符號', at: [150, 10, 20, 20] }] }).ground, undefined)
  assert.throws(() => writtenParts({ parts: [photo, { name: '名稱', kind: '字', at: [200, 10, 40, 20] }] }), /少了 ground/)

  // The text of a row of iOS reaches over the symbol before it.
  const row = { frame: [16, 200, 370, 52], children: [{ type: 'Image', frame: [34, 212, 28, 28] }, { type: 'Text', label: '一般', frame: [34, 212, 76, 28] }] }
  const inRow = drawing([{ type: 'Image', at: [34, 212, 28, 28], colour: '#0088ff' }, { type: 'Text', at: [78, 216, 32, 20] }], [{ type: 'Cell', frame: row.frame, children: [{ type: 'Button', label: '一般', ...row }] }])
  assert.deepEqual(inRow.parts.map(({ name, ink }) => [name, Math.round(ink.width)]), [['Image', 28], ['Text(一般)', 32]])

  // The state stands beside a message that has two lines in one picture.
  const besideMessage = (height) => within(drawing([
    { type: 'Text', label: '標題', at: [16, 200, 44, 22] }, { type: 'Text', label: '狀態', at: [300, 200, 44, 22] },
    { type: 'Text', label: '說明', at: [16, 226, 200, height] }, { type: 'Button', label: '按鈕', at: [16, 230 + height, 340, 40], colour: '#dddddd' },
  ]))
  assert.deepEqual(keys(besideMessage(22), besideMessage(44)).filter((key) => key.includes('狀態')), [])

  // What only depends on how long the words are is no difference, but words too near to the edge are.
  const titled = (at) => within(drawing([{ type: 'Text', label: '名字', at }]))
  assert.deepEqual(keys(titled([20, 200, 104, 22]), titled([20, 200, 344, 22])), [])
  assert.deepEqual(keys(titled([20, 200, 376, 22]), titled([20, 200, 344, 22])), ['Text(名字)，到畫面的右邊'])

  // Two lines, 20 apart in one picture and 24 in the other.
  const spaced = (by) => within(drawing([0, by].map((down) => ({ type: 'Text', at: [20, 200 + down, 104, 22] })), [{ type: 'Text', label: '說明', frame: [20, 200, 104, 22 + by] }]))
  assert.ok(keys(spaced(24), spaced(20)).includes('Text(說明)｜行距'))
  assert.ok(!keys(spaced(20.7), spaced(20)).includes('Text(說明)｜行距'))

  // The frame that UIKit gives the same letters is one point lower, and what stands below them one point nearer.
  const below = (by) => within(drawing([{ type: 'Text', label: '名稱', at: [20, 200, 104, 22] }, { type: 'Text', label: '說明', at: [20, 230 + by, 104, 22] }]))
  assert.deepEqual(keys(below(1), below(0)), [])
  assert.deepEqual(keys(below(1.5), below(0)), ['Text(名稱)，到下面的 Text(說明)'])

  // The only row of a card stands on its card, 20 from its edge. In a plain list it is 16 from the edge of the screen.
  const inCard = (x) => within(drawing([{ type: 'Button', label: '一列', at: [16, 200, 370, 52], colour: '#f2f2f7' }, { type: 'Text', label: '名字', at: [x, 215, 56, 22] }], [{ type: 'Cell', frame: [16, 200, 370, 52] }]), ['Text(名字)'])
  assert.deepEqual(keys(inCard(36), titled([16, 215, 56, 22])), [])
  assert.deepEqual(keys(inCard(40), titled([16, 215, 56, 22])), ['Text(名字)，到畫面的左邊'])
  const chosen = [inCard(36), titled([16, 215, 56, 22])]
  assert.deepEqual(differences(...chosen, partners(...chosen), undefined, true).map(({ key }) => key), ['卡片'])

  // iOS names only the whole row, so the pieces of its text are given one by one.
  const [whole, pieces] = [[{ type: 'Text', label: '說明', frame: [20, 200, 104, 52] }], []].map((names) => within(drawing([
    ...[0, 30].map((down) => ({ type: 'Text', at: [20, 200 + down, 104, 22] })), { type: 'Button', label: '按鈕', at: [20, 270, 340, 40], colour: '#dddddd' },
  ], names)))
  assert.deepEqual(differences(whole, pieces, partners(whole, pieces, { 'Text(說明)': pieces.parts.filter(({ kind }) => kind === '字').map(({ name }) => name) })).map(({ key }) => key), [])

  // The time stands above the words of a row, and its subject between them.
  const letter = (by) => within(drawing([['名字', [16, 200, 56, 22]], ['時間', [330, 200, 56, 22]], ['主旨', [16, 226, 104, 22]], ['內文', [16, 252 + by, 368, 22]]].map(([label, at]) => ({ type: 'Text', label, at }))))
  assert.deepEqual(keys(letter(4), letter(0)), ['Text(主旨)，到下面的 Text(內文)'])

  // The letters of an avatar are compared with the letters of another, not with a photo.
  const person = (photo, by = 0) => within(drawing([{ type: 'Avatar', label: '小禾', at: [20, 200, 46, 46], colour: '#7a5cc0', isOurs: true }, ...(photo ? [] : [{ type: 'Text', at: [31 + by, 212, 24, 22], colour: '#ffffff' }])]))
  assert.deepEqual(keys(person(false), person(false)), [])
  assert.deepEqual(keys(person(false), person(true)), [])
  assert.ok(keys(person(false, 5), person(false)).some((key) => key.includes('Avatar(小禾)的左邊')))

  // A tag is the decision of the user, with everything that moves because of it.
  const withTag = (at) => within(drawing([{ type: 'Text', label: '三腳架', at: [20, 200, 56, 22] }, { type: 'Tag', label: '可借用', at, colour: '#d8f0d8', isOurs: true }, { type: 'Button', label: '借用', at: [20, 300, 340, 40], colour: '#dddddd' }]))
  const tagged = [withTag([300, 199, 60, 24]), withTag([20, 230, 60, 24])]
  const moves = differences(...tagged, partners(...tagged))
  assert.ok(moves.length > 0 && moves.every(({ isOfTag: is }) => is), moves.map(({ key }) => key).join('、'))

  // A space gives a row its height, and the name of a line can be cut to its words.
  const choice = drawing([{ at: [36, 215, 22, 22], colour: '#0088ff', corner: 11 }, { type: 'Text', label: '屋頂菜園', at: [100, 219, 56, 16], isOurs: true }],
    [{ type: 'Image', label: '圓形', frame: [36, 215, 22, 22] }, { type: 'Text', label: ' ', frame: [45, 216, 5, 20] }, { type: 'Text', label: '屋頂菜園', frame: [100, 215, 56, 20] }])
  assert.deepEqual(choice.parts.map(({ name, is }) => [name, is.place.height]), [['Image(圓形) 的符號', 22], ['Text(屋頂菜園)', 20]])

  // A caret that touches the last letter of what is written.
  const written = (color) => drawing([{ type: 'TextField', label: '訊息', at: [70, 200, 250, 60], colour: '#eeeeef' }, { type: 'Text', at: [90, 219, 56, 22] }, ...(color ? [{ at: [134, 235, 1, 3], colour: '#000000' }, { at: [135, 216, 2, 28], colour: color }, { at: [135, 216, 0.34, 28], colour: '#7ec1fd' }, { at: [135, 235, 0.34, 3], colour: '#00447f' }] : [])]).parts.find(({ kind }) => kind === '字').ink
  assert.ok(Math.abs(written('#0088ff').height - written().height) < 0.5, `The caret counts as a letter: ${written('#0088ff').height}, without it ${written().height}`)

  // Two photos side by side are two, and a photo can begin behind the bar.
  const tiles = (size) => wholeSymbols([0, size + 6].map((x) => ({ kind: '符號', is: { type: 'Button', label: 'PhotoTile' }, ink: box([x, 200, size, size]) }))).length
  assert.deepEqual([tiles(164), tiles(12)], [2, 1])
  const behind = within({ ...drawing([{ type: 'Photo', label: '星空', at: [0, 10, 402, 200], colour: '#203050', isOurs: true }]), page: { x: 0, y: 54, width: 402, height: 340 } }, ['Photo(星空)'])
  assert.deepEqual(behind.parts.map(({ name }) => name), ['Photo(星空)'])

  // The × of a photo is as large as it is, also where it lies on the photo, and a white photo does not make it larger.
  const removes = (colour) => drawing([{ type: 'Photo', label: '星空', at: [16, 200, 100, 80], colour, isOurs: true }, { at: [100, 192, 22, 22], colour: '#e5e5ea', corner: 11 }, { at: [102, 194, 18, 18], colour: '#8e8e93', corner: 9 }], [{ type: 'Button', label: '移除', frame: [89, 181, 44, 44] }])
    .parts.filter(({ is }) => is?.label === '移除').map(({ ink }) => [ink.x, ink.y, ink.width, ink.height].map(Math.round))
  assert.deepEqual(removes('#203050'), [[100, 192, 22, 22]])
  assert.ok(removes('#e5e5ea').every(([, , width, height]) => width <= 22 && height <= 22), `${removes('#e5e5ea')}`)

  // The button around a sent photo is higher than the photo, and the next message reaches into it.
  const cornerIn = (frame, ...more) => drawing([{ at: [16, 200, 180, 120], colour: '#203050', corner: 20 }, ...more]).picture.corner(box(frame))
  const inItsFrame = cornerIn([16, 200, 180, 120])
  assert.ok(Math.abs(inItsFrame - 20) < 0.5, `A corner of 20 is measured as ${inItsFrame}`)
  assert.equal(cornerIn([16, 200, 180, 127], { at: [120, 324, 76, 40], colour: '#e9e9eb', corner: 18 }), inItsFrame)

  // A card that begins where the bar ends: along its round corner the page turns into the card in small steps. The line of a bar belongs to the bar.
  const steps = Array.from({ length: 12 }, (_, step) => ({ at: [42 - (12 - step) / 3, 100, 1 / 3, 1 / 3], colour: `#${[254 - step, 254 - step, Math.max(247, 254 - step)].map((one) => one.toString(16)).join('')}` }))
  const underBar = (...things) => drawing(things, [{ type: 'NavigationBar', frame: [0, 0, 402, 100] }]).parts.map(({ kind, ink }) => [kind, ...[ink.y, ink.height].map(Math.round)])
  assert.deepEqual(underBar({ at: [16, 100, 370, 104], colour: '#f2f2f7', corner: 26 }, ...steps, { at: [36, 152, 350, 1], colour: '#d0d0d4' }), [['底', 100, 104], ['線', 152, 1]])
  assert.deepEqual(underBar({ at: [0, 99, 402, 1], colour: '#d0d0d4' }), [])

  // iOS can make the frame of a word as high as the symbol beside it.
  const besideSymbol = (height) => within(drawing([{ type: 'Text', at: [70, 209, 56, 22] }, { type: 'Button', label: '按鈕', at: [70, 260, 200, 40], colour: '#dddddd' }], [{ type: 'Text', label: '一般', frame: [70, 220 - height / 2, 56, height] }]))
  assert.deepEqual(keys(besideSymbol(20), besideSymbol(28)), [])

  // iOS draws glass around a button of a bar and does not say so.
  const bar = { type: 'Other', frame: [0, 330, 402, 48], children: [{ type: 'Other', frame: [335, 330, 51, 48], children: [{ type: 'Button', label: '格式', frame: [340, 335, 41, 38] }] }] }
  assert.deepEqual(drawing([{ at: [335, 330, 51, 48], colour: '#fafafa', corner: 24 }], [{ type: 'Cell', frame: [0, 300, 402, 60] }, bar]).parts.map(({ name, ink }) => [name, Math.round(ink.width)]), [['Button(格式)', 51]])

  const find = (_, title) => (title === '取消的大小' ? '| 取消的大小 | 44 | 40 | … | … |' : undefined)
  const measured = { state: 'same', what: 'inset-left', ours: { from: 'Cell(留言)', to: 'Button(取消)' } }
  const fault = (reason, difference, more) => faultOf('Example', reason, difference, { find, measure: (id) => id === 'cancel-left' && measured, ...more })
  assert.equal(fault('取消的大小', { what: '寬', own: 44, ios: 40 }), '')
  assert.match(fault('取消的大小', { what: '寬', own: 48, ios: 40 }), /沒有寫 48/)
  assert.match(fault('別的', { what: '寬', own: 44, ios: 40 }), /沒有「別的」這一列/)
  assert.equal(fault('使用者：主色', { what: '顏色' }), '')
  assert.match(fault('使用者：主色', { what: '寬', own: 44, ios: 40 }), /說的不是寬/)
  assert.equal(fault('使用者：標籤的樣子和位置', { key: 'Tag(已借出)｜寬', what: '寬', isOfTag: true }), '')
  assert.match(fault('使用者：標籤的樣子和位置', { key: 'Button(借出)｜寬', what: '寬' }), /說的不是寬/)
  assert.equal(fault('使用者：固定的一排離卡片的距離', { what: '距離', own: 35, ios: 0 }), '')
  assert.match(fault('使用者：固定的一排離卡片的距離', { what: '高', own: 34, ios: 40 }), /說的不是高/)
  assert.match(fault('使用者：這樣比較好看', { what: '寬' }), /沒有決定過/)
  const left = { key: 'Button(取消)，到畫面的左邊', what: '距離', own: 16, ios: 12 }
  assert.equal(fault('實測：cancel-left', left, { isPicture: true }), '')
  assert.match(fault('實測：cancel-left', left), /只說明 Apple 的圖/)
  assert.match(fault('實測：別的', left, { isPicture: true }), /沒有「實測：別的」/)
  assert.match(fault('實測：cancel-left', { ...left, what: '寬' }, { isPicture: true }), /量的不是寬/)
  assert.match(fault('實測：cancel-left', { ...left, key: 'Text(已編輯)，到畫面的左邊' }, { isPicture: true }), /量的是別的東西/)
  assert.match(fault('實測：cancel-left', left, { isPicture: true, measure: () => ({ ...measured, state: 'different' }) }), /跟現在的 iOS 不一樣/)

  const pairOf = (example) => ({ pairs: [{ ours: { example } }] })
  assert.ok(forgotten('Comment', pairOf('comment-thread')).some((one) => one.startsWith('editing：沒有拿 iOS 的圖來比')))
  assert.ok(!forgotten('Comment', pairOf('comment-editing')).some((one) => one.startsWith('editing')))
  const table = (place) => `## ${jobHeading}\n\n| ${columns.join(' | ')} |\n|---|---|---|---|---|\n| \`editing\` | 改自己的留言 | ${place} | — | — |\n`
  assert.ok(forgotten('Comment', { pairs: [] }, table('「訊息」')).includes('editing：沒有拿 iOS 的圖來比：「訊息」'))
  assert.ok(!forgotten('Comment', { pairs: [] }, table('沒有找到')).some((one) => one.startsWith('editing')))
  assert.ok(forgotten('Comment', { pairs: [], without: { editing: '沒有' } }).some((one) => one.startsWith('editing：要寫')))
  assert.ok(!forgotten('Comment', { pairs: [], without: { editing: 'iOS 沒有這種狀態：「訊息」「備忘錄」' } }).some((one) => one.startsWith('editing')))

  const like = (sentence) => forgotten('Comment', { pairs: [{ ours: { example: 'comment-thread' } }], without: { editing: sentence } })
  assert.ok(!like('跟「thread」一樣：字比較長').some((one) => one.startsWith('editing')))
  assert.ok(like('跟「empty」一樣：字比較長').includes('editing：「empty」自己也沒有比'))
  assert.ok(like('跟 Button 的「empty」一樣：字比較長').includes('editing：「empty」自己也沒有比'))
  assert.deepEqual(sameAs('跟 ItemRow 的「lines」一樣：頁面比較寬', 'Layout'), { component: 'ItemRow', id: 'lines' })
  const [latin, chinese] = [{ name: 'iMessage 的字', kind: '字', ink: box([90, 200, 71, 16.3]) }, { name: '留言 的字', kind: '字', ink: box([90, 197.8, 32, 15.8]) }].map((one) => asHighAsAll(one))
  assert.ok(Math.abs(latin.y - chinese.y) < 1 && Math.abs(bottom(latin) - bottom(chinese)) < 1, 'Two scripts on the same line are not in the same place')
  assert.ok(!like('找不到圖：使用手冊只有字，網路上也沒有').some((one) => one.startsWith('editing')))
  looked.set(join('recorded', 'comment-editing', 'standard.json'), drawing([screen.field, screen.words, screen.state]))
  const saysLike = { pairs: [], without: { editing: '跟「thread」一樣：字比較長' } }
  assert.deepEqual(unlike('Comment', saysLike, () => [{ own: { ...within(drawing([screen.field, screen.words])), name: 'comment-thread/standard' } }], 'recorded').map((one) => one.split('：')[0]), ['comment-editing/standard 的 Text(已編輯)'])

  const barOf = (example, ...items) => ({ own: { ...within(drawing(items)), name: `${example}/standard ${titleBar}` } })
  looked.set(`${join('recorded', 'comment-editing', 'standard.json')} ${titleBar}`, drawing([screen.cancel]))
  const page = { own: { ...within(drawing([screen.field, screen.words, screen.state])), name: 'comment-thread/standard' } }
  assert.deepEqual(unlike('Comment', saysLike, () => [page, barOf('comment-thread', screen.words)], 'recorded').map((one) => one.split('：')[0]), [`comment-editing/standard ${titleBar} 的 Button(取消)`])
  assert.deepEqual(unlike('Comment', saysLike, () => [page, barOf('comment-thread', screen.cancel)], 'recorded'), [])

  assert.deepEqual(within(drawing(Object.values(screen)), undefined, [[60, 190, 280, 80]]).parts.map(({ name }) => name), ['Button(取消)', 'Text(已編輯)'])
  const half = within(drawing(Object.values(screen)), ['TextField(訊息)'])
  assert.deepEqual(forgottenParts({}, [{ own: half, ios: half }]).map((one) => one.split('的 ')[1]), ['Button(取消)：沒有比', 'Text(已編輯)：沒有比'])
  // Two states of a screen, each on a card of its own.
  const cards = drawing([[100, 60, 36, '一', '#f2f2f7'], [200, 90, 80, '二', '#c0d0f0']].flatMap(([y, height, x, label, colour]) => [{ at: [16, y, 370, height], colour }, { type: 'Text', label, at: [x, y + 20, 20, 22] }]))
  const onCards = ['Text(一)', 'Text(二)'].map((name) => within(cards, [name])).map((one) => ({ own: one, ios: one }))
  assert.deepEqual(forgottenParts({}, onCards), [])
  assert.deepEqual(forgottenParts({}, onCards.slice(0, 1)).map((one) => one.split('的 ')[1]).sort(), ['Text(二)：沒有比', '底(二)：沒有比'])
  const timed = withOpenNames([{ name: 'Button(照片, 上午8:04) 的符號' }, { name: 'Text(載入中…)' }], '["Button(照片, …)","Text(載入中…)"]')
  assert.deepEqual(timed.map(({ name }) => name), ['Button(照片, …) 的符號', 'Text(載入中…)'])
  // A row lies behind the glass, so only its frame is known. Alone on another screen its edge is one point farther out.
  const [frame, edge, finger] = [[60, 200, 280, 40], [59, 199, 282, 42], [300, 205, 30, 30]].map(box)
  const field = { kind: '底', is: { type: 'CommentComposer', label: '留言', place: frame } }
  const send = { kind: '底', is: { type: 'Button', label: '傳送', place: finger }, ink: finger, place: finger }
  const [glass, other] = withEdges([{ ...field, ink: frame, place: frame, isFrame: true }, { ...send, isFrame: true }], [{ ...field, ink: edge, place: frame }])
  assert.deepEqual([glass.ink, glass.place, other.ink], [edge, frame, finger])

  const beside = { drawn: { 別組比過: ['Button(取消)', 'Text(已編輯)'] } }
  const known = within(drawing(Object.values(screen)), ['TextField(訊息)'], namesBeside(beside, 'drawn'))
  assert.deepEqual(forgottenParts({ beside }, [{ own: known, ios: known }]), [])
  assert.notEqual(signOf(ios), signOf(draw({ words: moved('words', [2]) })))
  console.log('It finds what is missing, too much, moved, larger or of another colour, reasons that do not fit, and what nobody compared')
}

// ── Running it ─────────────────────────────────────────────────────────────────────────────────────────────────────────

const options = process.argv.slice(2)
const isAsked = (name) => options.includes(`--${name}`)
const folder = resolve(options.find((one) => one.startsWith('--recordings='))?.slice('--recordings='.length) ?? join(root, 'build/recordings'))
const names = options.filter((one) => !one.startsWith('--'))

/** The components that are not iOS's own, so somebody took their look from somewhere. */
function wanted() {
  return readdirSync(specs, { recursive: true }).filter((file) => file.endsWith('.spec.md') && !['原生', undefined].includes(levelIn(readFileSync(join(specs, file), 'utf8'))))
    .map((file) => basename(file, '.spec.md')).sort()
}

async function run() {
  let count = 0
  const unseen = []
  for (const component of [...new Set([...files.keys(), ...wanted()])].sort().filter((one) => names.length === 0 || names.includes(one))) {
    const written = writtenFor(component)
    const results = opened(written, folder).map((one, _, all) => judge(component, one, all))
    if (isAsked('pictures')) for (const { pair, faults } of results) if (pair.ios.picture) faults.push(...await checkPicture(pair.ios))
    if (isAsked('judged') && files.has(component)) {
      for (const { pair, sign } of results) pair.seen = sign ?? pair.seen
      writeFileSync(files.get(component), `${JSON.stringify(written, null, 2)}\n`)
    }
    if (isAsked('show')) await show(component, results)
    const open = [...forgotten(component, written), ...unlike(component, written, (one) => (one === component ? results : opened(writtenFor(one), folder)), folder), ...forgottenParts(written, results)]
    unseen.push(...Object.entries(written.without ?? {}).filter(([, sentence]) => sentence.startsWith('找不到圖')).map(([id, sentence]) => `${component}｜${id}｜${sentence.slice(5)}`))
    if (open.length > 0) console.log(`\n${component}，沒有比的：${open.length} 個\n${open.map((one) => `  ${one}`).join('\n')}`)
    for (const { pair, faults, missing, count: parts } of results) {
      console.log(`\n${component}｜${pair.state}：${missing.length > 0 ? `還沒有錄影 ${missing.join('、')}` : `${parts} 個零件，${faults.length} 個不一樣又沒有原因`}`)
      for (const one of faults) console.log(`  ${one}`)
    }
    count += open.length + results.reduce((sum, { faults, missing }) => sum + faults.length + missing.length, 0)
  }
  if (unseen.length > 0) console.log(`\n做同一件事的地方找得到，它的圖找不到，所以沒有比：${unseen.length} 種狀態\n${unseen.map((one) => `  ${one}`).join('\n')}`)
  console.log(`\n${count} 個還沒有說明${isRelease ? '' : '。現在只列出來，發佈前一個都不能有'}`)
  if (isRelease && count > 0) process.exitCode = 1
}

if (isAsked('selftest')) selftest()
else if (isAsked('parts')) await printParts(names)
else await run()
