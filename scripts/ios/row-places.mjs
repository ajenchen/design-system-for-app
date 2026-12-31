// Reads the rows of the lists out of a recorded screen, and says where each part of a row should stand by the rule
// 「一列的排法」 in Layout.spec.md. The places come from the accessibility tree of the test and not from the library, so a
// row of iOS and one that somebody built by hand are read as well. The library only adds how it decided (`rows`).
import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { basename, dirname, join } from 'node:path'
import { box as boxOf, flat, holds, isMirrored } from './boxes.mjs'
import { keeper } from './kept.mjs'
import { Picture } from './pixels.mjs'

const toBox = (frame) => ({ ...boxOf(frame), middle: frame[1] + frame[3] / 2 })
const size = ({ width, height }) => width * height

/** What people can see: two pixels, and the rounding of both places. */
const seen = 1.2
/** And what they cannot see of a button that is larger for a finger. */
const seenOfTarget = 3

// ── What is in a cell ─────────────────────────────────────────────────────────────────────────────────────────────────

const arrows = ['chevron.forward', 'chevron.right', 'collapsed', 'expanded']
const marks = { circle: '圓圈', 'checkmark.circle.fill': '圓圈', 'minus.circle.fill': '減號', 'line.horizontal.3': '把手' }
/** What the dot of a row that is not read is called. */
const unread = '未讀'
const controls = ['Slider', 'Stepper', 'DatePicker', 'TextField', 'SecureField', 'TextEditor', 'SegmentedControl', 'Link', 'Picker']
/** The library says of these where they are. The tree has only what is drawn in them. */
const pictures = ['Avatar', 'AvatarStack', 'Photo']

/** A tag with a symbol says only its words. The text drawn in it says the symbol as well. */
const saysTheSame = (inner, { label = '' }) => inner.label === label || (label !== '' && Boolean(inner.label?.endsWith(` ${label}`)))

/** Everything that is drawn in the content of a cell, each once: `{ kind, box, label }`. */
function drawnIn(node, cell, found = []) {
  const box = toBox(node.frame)
  const children = node.children ?? []
  const label = (node.label ?? '').replaceAll('\n', ' ')
  // A button that is only a symbol: the tree says how large it is for a finger, and people see less.
  const isTarget = node.type === 'Button' && Math.abs(box.height - 44) < 1.5 && box.width < 47
  const add = (kind) => found.push({ kind, box, label, isTarget })
  const goOn = () => children.forEach((child) => drawnIn(child, cell, found))
  if (size(box) <= 0 || (node.type === 'Text' && !label.trim())) return found
  if (node.type === 'Image') {
    add(arrows.includes(node.identifier) ? 'arrow' : node.identifier === 'checkmark' ? 'checkmark' : 'picture')
  } else if (node.type === 'Text') {
    const [inner, ...more] = children
    const room = inner ? [toBox(inner.frame).x - box.x, box.right - toBox(inner.frame).right] : []
    const isTag = more.length === 0 && inner?.type === 'Text' && saysTheSame(inner, node) && room.every((one) => one > 1 && one < 10)
    if (children.length === 0 || isTag) add(isTag ? 'tag' : 'text')
    else goOn()
  } else if (node.type === 'Toggle' && !children.some((child) => flat(child).some(({ type }) => ['Text', 'Toggle'].includes(type)))) {
    add('toggle')
  } else if (node.type === 'Button' && box.width < cell.width - 60) {
    add('button')
  } else if (controls.includes(node.type)) {
    add('control')
  } else if (node.type === 'ProgressView') {
    add('progress')
  } else {
    goOn()
  }
  return found
}

/** What is drawn in a box of the screen, by its picture. Where nothing is to be seen the box itself counts. */
function inkOf(picture, recorded) {
  const width = recorded.system.frame[2]
  const turn = (box) => isMirrored(recorded.page, recorded.id) ? { ...box, x: width - box.x - box.width } : box
  return (box) => {
    try {
      const { x, y, width: across, height } = turn(picture.drawn(turn(box)))
      return toBox([x, y, across, height])
    } catch {
      return box
    }
  }
}

/** From left to right, so that a row begins at the left in every screen. */
function mirrored({ system, own = [], rows = [], ...screen }) {
  const width = system.frame[2]
  const turn = ([x, y, ...size]) => [width - x - size[0], y, ...size]
  const turned = ({ children, parts, ...node }) => ({
    ...node, frame: turn(node.frame), ...(children && { children: children.map(turned) }), ...(parts && { parts: parts.map(turned) }),
  })
  return { ...screen, system: turned(system), own: own.map(turned), rows: rows.map(turned) }
}

/** The rows of a screen, in groups that stand directly below each other. A title of a group is no row and ends it. */
export function groupsIn(recorded) {
  const screen = isMirrored(recorded.page, recorded.id) ? mirrored(recorded) : recorded
  const groups = []
  const lines = flat(screen.system).filter(({ type, label, frame }) => type === 'Other' && !label && frame[3] <= 1).map(({ frame }) => toBox(frame))
  const look = (node, list) => {
    // A tip is laid out by iOS as a whole, and is no row.
    if (node.type === 'Keyboard' || (node.type === 'Cell' && flat(node).some(({ identifier }) => identifier === 'TipView'))) return
    if (node.type !== 'Cell' || flat(node).slice(1).some(({ type }) => type === 'Cell')) {
      for (const child of node.children ?? []) look(child, node.type === 'List' ? node : list)
      return
    }
    const row = rowIn(node, screen)
    row.line = lines.find((line) => Math.abs(line.bottom - row.box.bottom) < 1 && holds(row.box, line, 1))
    const above = groups.at(-1)?.rows.at(-1)
    const goesOn = above && groups.at(-1).list === list && above.box.x === row.box.x && Math.abs(above.box.bottom - row.box.y) < 1
    // A title is a single text as large as its cell, and lower than any row.
    const isTitle = !row.name && row.box.height < 50
    if (goesOn && !isTitle) groups.at(-1).rows.push(row)
    else groups.push({ list, rows: [row] })
  }
  look(screen.system)
  // A row outside of a list, such as a notice, is only known from the library.
  const isInCell = (box) => groups.some(({ rows }) => rows.some((row) => holds(row.box, box)))
  const alone = (screen.rows ?? []).filter((one) => !one.outer && size(toBox(one.frame)) > 0 && !isInCell(toBox(one.frame))).map((one) => [aloneIn(one, screen)])
  return [...groups.map(({ rows }) => rows), ...alone].map((rows) => rows.filter(({ name }) => name)).filter((rows) => rows.length > 0)
}

/** One line of `body` in the screens where a row stands one part below the other. */
const largeLines = { largest: 62.7, accessibility: 33.7 }
/** Nothing for a row that keeps the usual size there, such as the picture of a notification. */
function largeLineOf(id, placement, name) {
  const large = largeLines[id.split('-')[0]]
  return placement && placement !== 'stacked' && name?.box.height < large * 0.9 ? undefined : large
}

const kinds = { name: 'text', content: 'text', note: 'text', supplement: 'text', value: 'text', control: 'button' }

function aloneIn({ frame, parts, placement, reason }, { system, id = '' }) {
  const all = parts.map(({ kind, frame }) => ({ is: kind, kind: kinds[kind] ?? kind, box: toBox(frame), label: '' }))
    .filter(({ box }) => size(box) > 0)
  const of = (...wanted) => all.filter(({ is }) => wanted.includes(is))
  const [name] = of('name', 'content')
  const isBeside = ({ box }) => name && box.x >= name.box.right - 1
  return {
    box: toBox(frame), largeLine: largeLineOf(id, placement, name), placement, reason, marks: [], name, picture: of('picture')[0],
    contents: [{ box: evenIn(toBox(system.frame), toBox(frame)), parts: all }],
    atEnd: of('supplement', 'tag', 'value', 'checkmark', 'control', 'toggle').filter(isBeside), below: of('note', 'tag').filter((one) => one.is === 'note' || !isBeside(one)),
  }
}

function rowIn(cell, { own = [], rows = [], id = '' }) {
  const box = toBox(cell.frame)
  const beside = []
  const drawn = []
  for (const child of cell.children ?? []) {
    // iOS puts its circle, minus and grip beside the content.
    const all = flat(child)
    const found = all.filter(({ type, identifier }) => type === 'Image' && identifier in marks)
    if (found.length > 0 && !all.some(({ type }) => type === 'Text')) {
      beside.push(...found.map((one) => ({ kind: 'mark', label: marks[one.identifier], box: toBox(one.frame) })))
    } else {
      drawnIn(child, box, drawn)
    }
  }
  const isHere = ({ frame }) => size(toBox(frame)) > 0 && holds(box, toBox(frame))
  // Not a picture of the page behind this one: the cell has something at the same place.
  const inCell = flat(cell).map(({ frame }) => toBox(frame))
  const isShown = ({ frame }) => inCell.some((one) => holds(one, toBox(frame), 1.5) && holds(toBox(frame), one, 1.5))
  const ofOurs = own.filter((one) => pictures.includes(one.facts.name) && isHere(one) && isShown(one))
    .map(({ facts, frame }) => ({ kind: 'picture', box: toBox(frame), label: facts.label ?? '' }))
  // What lies in something else is a part of it: a letter in a picture, a symbol in a text.
  // The line that says what is wrong with a field stands below the whole row.
  const problems = own.filter((one) => one.facts.name === 'FieldError' && isHere(one)).map(({ frame }) => toBox(frame))
  const inRow = [...ofOurs, ...drawn].filter(({ box }) => !problems.some((problem) => holds(problem, box, 2)))
  const all = inRow.filter((one, index, all) => !all.some((other, at) => other !== one && other.kind !== 'control'
    && holds(other.box, one.box) && (size(other.box) > size(one.box) + 1 || at < index)))
  // How the library decided for this row, and what it says that its parts are. A row of the page behind this one has other words.
  const isOfPage = (row) => {
    const all = rows.filter((one) => one === row || (row.id && one.outer === row.id)).flatMap(({ parts }) => parts)
    const words = all.filter(({ kind, frame }) => ['name', 'content'].includes(kind) && size(toBox(frame)) > 0)
    return words.length === 0 || words.some(isShown)
  }
  const decided = rows.filter((one) => !one.outer && isHere(one) && isOfPage(one)).toSorted((a, b) => b.parts.length - a.parts.length)[0]
  const isOne = (a, b) => holds(a, b, 2) && holds(b, a, 2)
  const contents = rows.filter(isHere).map((row) => {
    const parts = row.parts.map(({ kind, frame }) => ({ is: kind, box: toBox(frame) })).filter(({ box }) => size(box) > 0)
      .map((one) => ({ ...one, label: all.find(({ box }) => isOne(box, one.box))?.label ?? '' }))
    // iOS keeps room at the end for its arrow, and for the checkmark of a `Picker` also in the rows that have none. Words
    // that touch what it draws there are found by `covered`.
    return { box: row.outer ? toBox(row.frame) : evenIn(box, toBox(row.frame)), parts }
  })
  const said = contents.flatMap(({ parts }) => parts)
  for (const one of all) {
    // A name that is mentioned in a note is a part of the note.
    one.is = (said.find((other) => isOne(other.box, one.box)) ?? said.find((other) => other.is === 'note' && holds(other.box, one.box, 2)))?.is
    // A button in the place of the picture, such as the × while a comment is changed. It is wider than the place.
    const isInstead = ({ is, box }) => is === 'picture' && one.box.x <= box.x + 2 && one.box.right >= box.right - 2 && one.box.y < box.bottom && one.box.bottom > box.y
    if (one.kind === 'button' && said.some(isInstead)) Object.assign(one, { kind: 'picture', is: 'picture' })
  }
  const largeLine = largeLineOf(id, decided?.placement, all.find((one) => ['name', 'content'].includes(one.is)))
  const dot = flat(cell).find(({ type, label }) => type === 'Other' && label === unread)
  // On a phone on its side the cell reaches below the camera, and its content does not.
  const start = Math.max(...flat(cell).map(({ frame }) => toBox(frame)).filter(({ height }) => height === box.height).map(({ x }) => x))
  return {
    box, start, largeLine, isHead: own.some((one) => one.facts.name === 'ItemHeader' && isHere(one)), dot: dot && { box: toBox(dot.frame) }, placement: decided?.placement, reason: decided?.reason, marks: beside, contents: [{ box, parts: all }, ...contents],
    symbols: flat(cell).filter(({ type }) => type === 'Image').map(({ frame }) => toBox(frame)),
    // The name of a row that is half scrolled away can be above the screen: the tree does not have it any more.
    ...(decided || box.y >= 0 ? partsIn(all, box, largeLine) : {}),
  }
}

/** The row with as much free on both sides as on the side that has less: a note runs below the arrow of iOS. */
function evenIn(around, row) {
  const free = Math.min(row.x - around.x, around.right - row.right)
  const [x, right] = [around.x + free, around.right - free]
  return { ...row, x, right, width: right - x }
}

/** Which of them is the name, and what the others are to it. */
function partsIn(all, cell, largeLine) {
  const texts = all.filter(({ kind, box }) => kind === 'text' && !(box.width > cell.width - 2 && box.height > cell.height - 2))
  const images = all.filter(({ kind }) => kind === 'picture')
  // A number before a picture belongs to the picture.
  const words = texts.filter((text) => !images.some(({ box }) => box.x >= text.box.right - 1 && text.box.width < 30
    && texts.some((other) => other.box.x >= box.right && other.box.x - box.right < 24)))
  if (words.length === 0) return {}
  const column = words.find(({ is }) => is === 'name')?.box.x ?? Math.min(...words.map(({ box }) => box.x))
  const name = words.filter(({ box }) => box.x <= column + 2).toSorted((a, b) => a.box.y - b.box.y)[0]
  // A picture with its name below it is no row.
  if (!largeLine && images.some(({ box }) => box.bottom <= name.box.y + 1 && box.x < name.box.right)) return {}
  const picture = images.filter(({ box }) => box.right <= column + 1 || (box.x <= column + 1 && box.bottom <= name.box.y + 1))
    .toSorted((a, b) => size(b.box) - size(a.box))[0]
  const arrow = all.findLast(({ kind }) => kind === 'arrow')
  const others = all.filter((one) => ![name, picture, arrow].includes(one) && one.box.right > column + 1)
    .toSorted((a, b) => a.box.x - b.box.x)
  const end = Math.max(name.box.right, ...others.map(({ box }) => box.right))
  const below = others.filter(({ box }) => box.x <= column + 2 || box.x < name.box.right - 1 || (largeLine && box.middle >= name.box.bottom))
  const atEnd = []
  for (const one of others.filter((one) => !below.includes(one))) {
    const { box } = one
    // The next word of a line below the name, such as what something was changed to.
    const goesOn = below.some((other) => Math.abs(other.box.middle - box.middle) < 1.5 && box.x - other.box.right < 12 && box.x >= other.box.right - 1)
    const isBeside = box.right >= end - 2 || (box.y < name.box.bottom && box.bottom > name.box.y)
    if (one.is ? one.is === 'note' : goesOn || !isBeside) below.push(one)
    else atEnd.push(one)
  }
  return { name, picture, arrow, atEnd, below }
}

// ── The rule ──────────────────────────────────────────────────────────────────────────────────────────────────────────

/** One line of `body`, the name in a row, and what the next one adds. */
const line = { height: 20.4, next: 22 }
/** Where the library does not say it: a supplement is smaller than the name, and a value of iOS as large. */
const isSupplement = ({ kind, is, box }) => is ? ['supplement', 'tag'].includes(is) : kind === 'tag' || (kind === 'text' && box.height < 19)
/** A picture as low as a line of words is a face, and read as well. */
const isRead = ({ kind, is, box }) => is === 'supplement' || ['text', 'tag', 'checkmark'].includes(kind)
  || (!is && kind === 'picture' && box.height < line.height * 1.5)

/** The middle of the first line of a text of any style. */
function firstLine({ y, height }, largeLine) {
  if (largeLine) return y + height / Math.max(1, Math.round(height / largeLine)) / 2
  for (const [one, next] of [[line.height, line.next], [18, 20], [15.7, 18], [14.3, 16], [19.3, 21], [23.7, 25]]) {
    const more = (height - one) / next
    if (more > -0.05 && Math.abs(more - Math.round(more)) < 0.05) return y + one / 2
  }
  return y + Math.min(height, line.height) / 2
}

function wordsOf({ name, below }) {
  const boxes = [name, ...below].map(({ box }) => box)
  const y = Math.min(...boxes.map((box) => box.y))
  const bottom = Math.max(...boxes.map((box) => box.bottom))
  return { y, height: bottom - y, middle: (y + bottom) / 2 }
}

/** Why this row, and with it its group, has to stand from the top, or nothing. */
function reasonOf(row) {
  const { height } = wordsOf(row)
  if (row.largeLine) return '最大的字'
  if (height > Math.max((row.picture?.box.height ?? 0) + seen, line.height * 2.5)) return '字比圖高'
  if (height > line.height * 1.5 && row.atEnd.some(isSupplement)) return '名字旁邊有補充，字不只一行'
  // Rows of this kind can have both, only this one has not. A row that stands alone, such as a notice, decides for itself.
  if (row.reason === 'row' && row.placement !== 'centered') return '這種列會有補充和說明'
}

const offBy = (label, by, most = seen) => Math.abs(by) > most ? [`${label}太${by > 0 ? '低' : '高'} ${Math.round(Math.abs(by) * 10) / 10}`] : []
const called = ({ kind, label }) => kind === 'line' ? '分隔線' : `「${label.slice(0, 12) || kind}」`

/** What does not stand where it should, when everything is in the middle. */
function offMiddle(row) {
  const { middle } = wordsOf(row)
  const { picture, arrow, atEnd, marks } = row
  const parts = [picture && ['圖', picture], arrow && ['箭頭', arrow], ...atEnd.map((one) => [called(one), one]), ...marks.map((one) => [one.label, one])]
  return parts.filter(Boolean).flatMap(([label, { box, isTarget }]) => offBy(label, box.middle - middle, isTarget ? seenOfTarget : seen))
}

/** The same when it stands from the top. */
function offTop(row) {
  const { name, picture, arrow, atEnd, marks, largeLine, contents } = row
  const content = contents.at(-1).box
  const first = firstLine(name.box, largeLine)
  const isSymbol = picture && picture.box.height < (largeLine ?? line.height) * 1.5
  const touch = picture && !isSymbol ? picture.box.middle : first
  return [
    ...(!picture ? [] : isSymbol ? offBy('圖', picture.box.middle - first) : offBy('圖', picture.box.y - wordsOf(row).y)),
    ...(arrow ? offBy('箭頭', arrow.box.middle - first) : []),
    ...marks.flatMap(({ label, box }) => offBy(label, box.middle - touch)),
    ...atEnd.flatMap((one) => {
      // Beside a row with the largest text, iOS keeps its own switch in the middle, as beside its own rows.
      if (largeLine && !one.is && one.box.x >= content.right) return []
      // A face has no lines: its middle stands there.
      if (isRead(one)) return offBy(called(one), (one.kind === 'picture' ? one.box.middle : firstLine(one.box, largeLine)) - first)
      // A button as low as a line of words stands on the line of the time beside it.
      const sharp = one.isTarget ? seenOfTarget : seen
      const isLow = one.isTarget || (isTouched(one) && one.box.height <= line.height + seen)
      if (isLow && atEnd.some(isRead) && Math.abs(one.box.middle - first) <= sharp) return []
      return offBy(called(one), one.box.middle - touch, sharp)
    }),
  ]
}

/** The dot of what is not read stands in its row, as far before the picture as in Messages, and on its line: `messages-unread`. */
function offDot({ start, dot, picture, name }) {
  if (!dot) return []
  const [before, after] = [dot.box.x - start, (picture ?? name).box.x - dot.box.right].map((free) => Math.round(free * 10) / 10)
  return [
    ...(Math.abs(after - 7.5) <= seen ? [] : [`未讀的點離${picture ? '圖' : '名字'} ${after}，不是 7.5`]),
    ...(before >= -seen ? [] : [`未讀的點超出這一列 ${-before}`]),
    ...(picture ? offBy('未讀的點', dot.box.middle - picture.box.middle) : []),
  ]
}

/**
 * Every line below the name begins where the name begins, and so does the line that iOS draws between two rows. The second
 * text of a line, or one behind a symbol, begins behind what stands before it.
 */
function offStart({ placement, name, atEnd, below, line }) {
  // iOS lays out its own rows, and the text somebody wrote with dots or columns is no row.
  if (!placement) return []
  const isBefore = (one, other) => other.box.right <= one.box.x + 1 && other.box.y < one.box.middle && other.box.bottom > one.box.middle
  const texts = below.filter((one) => ['text', 'tag'].includes(one.kind) && one.box.y >= name.box.bottom - 1)
    .filter((one) => ![...below, ...atEnd].some((other) => isBefore(one, other)))
  return [...texts, ...(line ? [{ kind: 'line', label: '', box: line }] : [])]
    .flatMap((one) => {
      const by = one.box.x - name.box.x
      return Math.abs(by) > seen ? [`${called(one)}沒有對齊名字的開頭，太${by > 0 ? '後面' : '前面'} ${Math.round(Math.abs(by) * 10) / 10}`] : []
    })
}

/** A Chinese character of the body is as wide as this. In other words nobody can count how wide they are. */
const character = 16.9
/** Room on both sides of the words in a tag: `Tag.side`. */
const sideOfTag = 4
/** A tag says how something is, and nothing else in the row does. It goes on in the next line, it does not end in 「…」. */
function cut({ atEnd, below, largeLine }) {
  if (largeLine) return []
  return [...atEnd, ...below].filter(({ kind, label, box }) =>
    kind === 'tag' && /^\p{Script=Han}+$/u.test(label) && box.height < line.height * 1.8 && box.width - 2 * sideOfTag < label.length * character - 2)
    .map((one) => `${called(one)}沒有寫完`)
}

/**
 * The words behind a symbol begin where those of the other rows with one do, as `Label` does it in iOS. A row that leaves
 * room for the dot of what is not read begins 6 later than a button below it. Farther apart are things of another size.
 */
function offColumn(rows, drawnAt) {
  const all = rows.filter(({ picture, name, largeLine }) => !largeLine && picture?.box.width < 34 && picture.box.right <= name.box.x)
  if (all.length === 0) return []
  const starts = all.map(({ name }) => Math.round(name.box.x))
  const count = (start) => starts.filter((one) => one === start).length
  const usual = starts.reduce((best, one) => (count(one) > count(best) ? one : best))
  // The tree says of the words of a `Label` in a button that they begin before its symbol. The picture knows better.
  const isLabel = ({ name, symbols = [], largeLine }) => !largeLine && symbols.some((one) => holds(name.box, one) && one.x < name.box.x + 12)
  const labels = rows.filter(isLabel).map((row) => {
    const { x } = drawnAt(toBox([usual - 12, row.name.box.y, row.name.box.right - usual, row.name.box.height]))
    // A letter begins a little behind its place.
    return { row, by: x > usual && x < usual + 4 ? 0 : x - usual }
  })
  return [...all.map((row) => ({ row, by: row.name.box.x - usual })), ...labels]
    .filter(({ by }) => Math.abs(by) > seen && Math.abs(by) < 11)
    .map(({ row, by }) => ({ row, fault: `字沒有對齊同一組的其他列，太${by > 0 ? '後面' : '前面'} ${Math.round(Math.abs(by) * 10) / 10}` }))
}

/** What lies on something else, or touches it. */
function covered({ name, picture, arrow, atEnd, below, marks }) {
  const text = [name, ...below].filter(({ kind }) => kind === 'text')
  const others = [picture, arrow, ...atEnd, ...marks].filter((one) => one && !one.isTarget)
  return others.flatMap((other) => text.filter(({ box }) => Math.min(box.right, other.box.right) - Math.max(box.x, other.box.x) > -1
    && Math.min(box.bottom, other.box.bottom) - Math.max(box.y, other.box.y) > 1).map((one) => `${called(one)}碰到${called(other)}`))
}

const isTouched = ({ is, kind }) => ['control', 'toggle'].includes(is) || ['button', 'control', 'toggle'].includes(kind)

/**
 * What reaches past the content of its row to the left or right, such as words that somebody made too wide. A button may
 * be larger for a finger than people see: there only what is drawn counts.
 */
function outside({ contents }, drawnAt) {
  const faults = contents.flatMap(({ box: row, parts }) => parts.flatMap((one) => {
    const past = (box) => Math.max(row.x - box.x, box.right - row.right)
    const by = isTouched(one) && past(one.box) > seen ? past(drawnAt(one.box)) : past(one.box)
    return by > seen ? [`${called({ kind: one.is ?? one.kind, label: one.label })}超出這一列 ${Math.round(by * 10) / 10}`] : []
  }))
  return [...new Set(faults)]
}

/** Stands alone and looks only at its own text, such as a part of a list that did not load. */
const isAlone = ({ placement, reason }) => placement === 'centered' && reason === 'row'
/** Who made the list says what belongs into it, and some of that can be longer than what is there now. */
const isTold = ({ placement, reason }) => placement === 'fromTop' && reason === 'list'

/** What is wrong in a group of rows: `{ row, fault }`. `drawnAt` gives the box of what is drawn in a box, or that box. */
export function faultsIn(rows, drawnAt = (box) => box) {
  if (rows.length > 1 && rows.some(isAlone)) {
    return [rows.filter((row) => !isAlone(row)), ...rows.filter(isAlone).map((row) => [row])].flatMap((some) => faultsIn(some, drawnAt))
  }
  const why = rows.find(reasonOf) ?? rows.find(isTold)
  const faults = rows.map((row) => {
    // The largest text of a row of iOS stands as iOS draws it. In a head the name and the picture begin at one height, also when
    // no button reaches down to the lower edge of the picture: ItemHeader.spec.md.
    if ((row.largeLine && !row.placement) || row.isHead) return []
    const [middle, top] = [offMiddle(row), offTop(row)]
    if (why) {
      const because = `${why === row ? '' : called(why.name)}${reasonOf(why) ?? '寫了 .rows(.fromTop)'}`
      if (top.length > 0) return [`${middle.length === 0 ? '在正中間，這一組要靠上' : '這一組靠上'}（${because}）：${top.join('、')}`]
      return row.placement === 'centered' ? [`寫成置中，只是這一次看不出來。這一組要靠上（${because}）`] : []
    }
    return middle.length > 0 ? [`${top.length === 0 ? '靠上，但是這一組沒有一列需要' : '這一組在正中間'}：${middle.join('、')}`] : []
  })
  const alone = rows.flatMap((row, index) => [...faults[index], ...offDot(row), ...offStart(row), ...cut(row), ...covered(row), ...outside(row, drawnAt)].map((fault) => ({ row, fault })))
  return [...alone, ...offColumn(rows, drawnAt)]
}

// ── The recordings ────────────────────────────────────────────────────────────────────────────────────────────────────

/** What is drawn at a place of a screen. Its picture is only read when somebody asks. */
function inkIn(file, recorded) {
  let ink
  return (box) => {
    ink ??= existsSync(file) ? inkOf(new Picture(file, recorded.system.frame[2]), recorded) : (all) => all
    return ink(box)
  }
}

/** Of the groups `{ page, place, rows }` those that a list puts at the top, although no screen of the whole page or app needs it. */
export function neverNeeded(groups) {
  const told = groups.filter(({ rows }) => rows.some(isTold))
  const needed = new Set(told.filter(({ rows }) => rows.some(reasonOf)).map(({ page }) => page))
  const first = new Map(told.filter(({ page }) => !needed.has(page)).toReversed().map((one) => [one.page, one]))
  return [...first.values()].map(({ place, rows: [row] }) => `${place}「${row.name.label.slice(0, 16)}」寫了 .rows(.fromTop)，但是整頁沒有一個畫面需要`)
}

const ask = keeper(import.meta.url)

/** The rows of a screen: what is wrong with them, how many there are, and the groups that a list puts at the top. */
function rowsOn(path, place) {
  const screen = JSON.parse(readFileSync(path, 'utf8'))
  // Nothing of ours: a page of iOS, such as the one for photos.
  if (!screen.own?.length) return undefined
  const recorded = { page: basename(dirname(path)), id: basename(path, '.json'), ...screen }
  const groups = groupsIn(recorded)
  const drawnAt = inkIn(path.replace(/json$/, 'png'), recorded)
  return {
    faults: groups.flatMap((rows) => faultsIn(rows, drawnAt)).map(({ row, fault }) => `${place}「${row.name.label.slice(0, 16)}」${fault}`),
    count: groups.flat().length, told: groups.filter((rows) => rows.some(isTold)),
  }
}

/** The rows of every recorded screen: what is wrong with them, what could not be read, and how many there are. */
export function recordedRows(recordings, folder, wanted = []) {
  const found = { faults: [], unreadable: [], rows: 0, screens: 0 }
  const toldGroups = []
  for (const { name, page, isOfIOS } of recordings) {
    if (isOfIOS || !existsSync(join(folder, name)) || (wanted.length > 0 && !wanted.some((one) => name.startsWith(one)))) continue
    for (const file of readdirSync(join(folder, name)).filter((one) => one.endsWith('.json') && one !== 'recording.json')) {
      const place = `${name}/${basename(file, '.json')}`
      try {
        const path = join(folder, name, file)
        const screen = file !== 'dark.json' && ask(path, 'rows', () => rowsOn(path, place))
        if (!screen) continue
        toldGroups.push(...screen.told.map((rows) => ({ page, place, rows })))
        found.screens += 1
        found.rows += screen.count
        found.faults.push(...screen.faults)
      } catch (error) {
        found.unreadable.push(`${place} ${error.message}`)
      }
    }
  }
  found.faults.push(...neverNeeded(toldGroups))
  return found
}
