// Reads the rows of the lists out of a recorded screen, and says where each part of a row should stand by the rule
// 「一列的排法」 in Layout.spec.md. The places come from the accessibility tree of the test and not from the library, so a
// row of iOS and one that somebody built by hand are read as well. The library only adds how it decided (`rows`).
import assert from 'node:assert/strict'
import { box as boxOf, flat, holds, isMirrored } from './boxes.mjs'

const toBox = (frame) => ({ ...boxOf(frame), middle: frame[1] + frame[3] / 2 })
const size = ({ width, height }) => width * height

/** What people can see: two pixels, and the rounding of both places. */
const seen = 1.2
/** And what they cannot see of a button that is larger for a finger. */
const seenOfTarget = 3

// ── What is in a cell ─────────────────────────────────────────────────────────────────────────────────────────────────

const arrows = ['chevron.forward', 'chevron.right', 'collapsed', 'expanded']
const marks = { circle: '圓圈', 'checkmark.circle.fill': '圓圈', 'minus.circle.fill': '減號', 'line.horizontal.3': '把手' }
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
  const add = (kind, more) => found.push({ kind, box, label, isTarget, ...more })
  const goOn = () => children.forEach((child) => drawnIn(child, cell, found))
  if (size(box) <= 0 || (node.type === 'Text' && !label.trim())) return found
  if (node.type === 'Image') {
    add(arrows.includes(node.identifier) ? 'arrow' : node.identifier === 'checkmark' ? 'checkmark' : 'picture')
  } else if (node.type === 'Text') {
    const [inner, ...more] = children
    const room = inner ? [toBox(inner.frame).x - box.x, box.right - toBox(inner.frame).right] : []
    const isTag = more.length === 0 && inner?.type === 'Text' && saysTheSame(inner, node) && room.every((one) => one > 1 && one < 10)
    if (children.length === 0 || isTag) add(isTag ? 'tag' : 'text', isTag && { hasSymbol: inner.label !== node.label })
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
function groupsIn(recorded) {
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
    box: toBox(frame), largeLine: largeLineOf(id, placement, name), end: toBox(frame).right, placement, reason, marks: [], name, picture: of('picture')[0],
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
  // A row leads to one place. Two arrows are what the row shows: icon-mirrored.
  const ends = drawn.filter(({ kind }) => kind === 'arrow')
  if (ends.length > 1) for (const one of ends) one.kind = 'picture'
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
  const whole = rows.filter((one) => !one.outer && isHere(one) && isOfPage(one)).toSorted((a, b) => b.parts.length - a.parts.length)[0]
  // A person to choose looks only at their own text, and the circle before them stands as they do.
  const decided = rows.find((one) => whole?.id && one.outer === whole.id && one.reason === 'row') ?? whole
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
  return {
    box, largeLine, end: (decided ? toBox(decided.frame) : box).right, isHead: own.some((one) => one.facts.name === 'ItemHeader' && isHere(one)), placement: decided?.placement, reason: decided?.reason, marks: beside, contents: [{ box, parts: all }, ...contents],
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
  // Words in the middle of the cell with nothing before them, such as 「無法載入更多」: no row, and no measure for the others.
  const [before, behind] = [name.box.x - cell.x, cell.right - name.box.right]
  if (!name.is && before > 60 && Math.abs(before - behind) < 1.5 && !images.some(({ box }) => box.right <= name.box.x)) return {}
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

/** One line of `body` in the five largest sizes. */
const largestLines = [33.7, 39.7, 48, 56.3, 63.3]
/** A row of iOS that has one of them on a page of the usual size: its one line is high, and iOS draws everything in the middle. */
const isOneLargeLine = ({ placement, largeLine, name, below }) => !placement && !largeLine && below.length === 0
  && largestLines.some((one) => Math.abs(name.box.height - one) < 0.6)

/** Why this row, and with it its group, has to stand from the top, or nothing. */
function reasonOf(row) {
  if (isOneLargeLine(row)) return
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
  const { box, name, picture, arrow, atEnd, marks, largeLine, end } = row
  const first = firstLine(name.box, largeLine)
  const isSymbol = picture && picture.box.height < (largeLine ?? line.height) * 1.5
  const touch = picture && !isSymbol ? picture.box.middle : first
  return [
    ...(!picture ? [] : isSymbol ? offBy('圖', picture.box.middle - first) : offBy('圖', picture.box.y - wordsOf(row).y)),
    ...(arrow ? offBy('箭頭', arrow.box.middle - first) : []),
    ...marks.flatMap(({ label, box }) => offBy(label, box.middle - touch)),
    ...atEnd.flatMap((one) => {
      // Beside a row with the largest text, iOS keeps its own switch in the middle, as beside its own rows.
      if (largeLine && !one.is && one.box.x >= end) return offBy(called(one), one.box.middle - box.middle)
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

const isTouched = ({ is, kind }) => ['control', 'toggle'].includes(is) || ['button', 'control', 'toggle'].includes(kind)

/** What reaches past the content of its row to the left or right, such as words that somebody made too wide. A button may be larger for a finger than people see. */
const outside = ({ contents }) => [...new Set(contents.flatMap(({ box: row, parts }) => parts.filter((one) => !isTouched(one)).flatMap((one) => {
  const by = Math.max(row.x - one.box.x, one.box.right - row.right)
  return by > seen ? [`${called({ kind: one.is ?? one.kind, label: one.label })}超出這一列 ${Math.round(by * 10) / 10}`] : []
})))]

/**
 * A tag says how something is, and nothing else in the row does, so it goes on in the next line and does not end in 「…」. The tree has
 * all of its words also then, but a Chinese character is as wide as its font is large, a little less in a large one, and a symbol with
 * its space at least half as wide.
 */
const tag = { side: 4, above: 2, line: 20.3 }
function cut({ atEnd, below, largeLine = tag.line }) {
  const character = largeLine > 30 ? largeLine * 0.79 : 16.9
  return [...atEnd, ...below].filter(({ kind, label, box, hasSymbol }) => kind === 'tag' && /^\p{Script=Han}+$/u.test(label)
    && Math.max(1, Math.round((box.height - 2 * tag.above) / largeLine)) * (box.width - 2 * tag.side + 2) < (label.length + (hasSymbol ? 0.6 : 0)) * character)
    .map((one) => `${called(one)}沒有寫完`)
}

/** Words that touch the switch or the checkmark behind them. iOS leaves 8 there. */
const behindWords = { toggle: '開關', checkmark: '勾號' }
const touching = ({ contents: [{ parts }] }) => parts.filter(({ kind }) => kind in behindWords).flatMap((mark) => parts
  .filter(({ kind, box }) => ['text', 'tag'].includes(kind) && box.y < mark.box.bottom && box.bottom > mark.box.y && box.right <= mark.box.x + 2)
  .filter(({ box }) => mark.box.x - box.right < 8 - seen)
  .map((one) => `${called(one)}貼著${behindWords[mark.kind]}，只離 ${Math.round((mark.box.x - one.box.right) * 10) / 10}，iOS 是 8`))

/** Stands alone and looks only at its own text, such as a part of a list that did not load. */
const isAlone = ({ placement, reason }) => placement === 'centered' && reason === 'row'
/** Who made the list says what belongs into it, and some of that can be longer than what is there now. */
const isTold = ({ placement, reason }) => placement === 'fromTop' && reason === 'list'

/** What is wrong in a group of rows: `{ row, fault }`. */
function faultsIn(rows) {
  if (rows.length > 1 && rows.some(isAlone)) {
    return [rows.filter((row) => !isAlone(row)), ...rows.filter(isAlone).map((row) => [row])].flatMap(faultsIn)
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
  return rows.flatMap((row, index) => [...faults[index], ...offStart(row), ...outside(row), ...cut(row), ...touching(row)].map((fault) => ({ row, fault })))
}

/** What is wrong with the rows of a recorded screen: the name of the row and what. Pages with nothing of ours, such as the one for photos, have none. */
export const faultsOfRows = (screen, page, id) => (!screen.own?.length || id === 'dark' ? [] : groupsIn({ page, id, ...screen }).flatMap((rows) => faultsIn(rows)))
  .map(({ row, fault }) => ({ row: row.name.label, fault }))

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
  // The line below begins at the name.
  'a line below': screen([
    cell(156.3, 75, [image('', 42, 171.3, 45, 45), text('林以澄', 103, 171.3, 50.7, 20.3), text('9:12', 336.7, 173.3, 29.3, 18), text('望遠鏡可以多借兩天嗎？', 103, 195.7, 160.3, 18)]),
    node('Other', 103, 230.3, 263, 1),
  ], { rows: [{ frame: [42, 171.3, 324, 45], placement: 'fromTop', reason: 'row', parts: [] }] }),
  'the largest text': screen([
    cell(100, 320, [text('三腳架', 36, 115, 185, 62.7), text('攝影棚', 36, 182, 170, 58.3), arrow(146.4)]),
    cell(420, 158, [image('', 36, 435, 64, 64), text('投影機', 116, 435.6, 185, 62.7), text('圖書室', 116, 502.3, 170, 58.3)]),
    // Where nobody wrote `.rows(.fromTop)`, the switch is the one of iOS: layout-rows-library beside layout-rows-ios.
    cell(578, 166.7, [text('把燈放回櫃子', 36, 593, 245, 136.7), node('Toggle', 305, 647.3, 63, 28)]),
  ], { id: 'largest', rows: [
    { frame: [36, 593, 261, 136.7], placement: 'stacked', reason: 'size', parts: [] },
    { frame: [36, 115, 308, 200], placement: 'stacked', reason: 'size', parts: [] },
    { frame: [36, 435, 330, 126], placement: 'stacked', reason: 'size', parts: [] },
  ] }),
  // Every row in a size of its own: iosfaults-date-too-wide-ours-ipad.
  'large text on a page of the usual size': screen([
    cell(245, 77.7, [text('輔助一', 36, 267, 80, 33.7), node('DatePicker', 123.7, 260, 242.3, 47.7)]),
    cell(322.7, 100.3, [text('輔助四', 36, 344.7, 133.3, 56.3), node('DatePicker', 200, 337.7, 166, 70.3)]),
  ]),
  // A reply begins further in than the comment above it.
  'a reply': screen([
    cell(100, 107.3, [image('', 97, 113, 24, 24), text('周以恩', 137, 115, 51, 20.3), text('昨天 上午9:20', 280, 117, 86, 18), text('在攝影棚的櫃子裡，最下面一層。', 137, 139.3, 229, 38)]),
  ], { rows: [{ frame: [97, 115, 269, 62.3], placement: 'fromTop', reason: 'row', parts: [
    { kind: 'name', frame: [137, 115, 51, 20.3] }, { kind: 'note', frame: [137, 139.3, 229, 38] },
  ] }] }),
  // What did not load stands alone below rows from the top.
  'the end did not load': screen([
    cell(100, 92.3, [image('', 36, 115, 45, 45), text('驗證碼沒有收到', 97, 115, 118, 20.3), text('MEM-128', 97, 139.3, 66.3, 18), text('後天', 97, 161.3, 30, 18), arrow(125.2)]),
    cell(192.3, 52.3, [image('exclamationmark.triangle', 38, 208.4, 20, 20.3), text('無法載入', 76, 208.3, 68, 20.3), node('Button', 298, 208.3, 68, 20.3, { label: '再試一次' })]),
  ], { rows: [{ frame: [36, 208.3, 330, 20.3], placement: 'centered', reason: 'row', parts: [{ kind: 'content', frame: [76, 208.3, 68, 20.3] }] }] }),
  // Only who has more words than fit beside the picture stands from the top.
  'people to choose': screen([
    cell(100, 77, [image('', 56, 116, 45, 45), text('林以澄', 117, 118.2, 50.7, 20.3), text('星空觀察社', 117, 138.5, 84.3, 20.3)], [
      node('Other', 17.3, 127.7, 21.7, 21.7, { children: [image('circle', 17.3, 127.7, 21.7, 21.7)] }),
    ]),
    cell(177, 113.3, [image('', 56, 193, 45, 45), text('瑪克西米利安娜．費瑟斯通豪', 117, 193, 261.7, 40.7), text('週六上午的親子木工班', 117, 233.7, 253, 40.7)], [
      node('Other', 17.3, 204.7, 21.7, 21.7, { children: [image('circle', 17.3, 204.7, 21.7, 21.7)] }),
    ]),
  ], { rows: [
    { id: 'a', frame: [16, 116, 370, 45], placement: 'centered', parts: [{ kind: 'content', frame: [56, 116, 330, 45] }] },
    { id: 'b', outer: 'a', frame: [56, 116, 330, 45], placement: 'centered', reason: 'row', parts: [{ kind: 'name', frame: [117, 118.2, 50.7, 20.3] }] },
    { id: 'c', frame: [16, 193, 370, 81.3], placement: 'centered', parts: [{ kind: 'content', frame: [56, 193, 330, 81.3] }] },
    { id: 'd', outer: 'c', frame: [56, 193, 330, 81.3], placement: 'fromTop', reason: 'row', parts: [{ kind: 'name', frame: [117, 193, 261.7, 40.7] }] },
  ] }),
  'a tag that goes on in the next line': screen([
    cell(100, 98, [text('集塵機', 36, 115, 50.7, 20.3), node('Text', 36, 137.3, 330, 44.7, { label: '東館二樓木工教室和陶藝教室一起用的大型器材', children: [text('東館二樓木工教室和陶藝教室一起用的大型器材', 40, 139.3, 322, 40.7)] })]),
  ], { rows: [{ frame: [36, 115, 330, 67], placement: 'fromTop', reason: 'row', parts: [
    { kind: 'name', frame: [36, 115, 50.7, 20.3] }, { kind: 'tag', frame: [36, 137.3, 330, 44.7] },
  ] }] }),
  'a tag at the largest size': screen([
    cell(100, 160, [text('集塵機', 36, 115, 150.3, 63.3), node('Text', 36, 180.3, 158.3, 67.3, { label: '可借用', children: [text('可借用', 40, 182.3, 150.3, 63.3)] })]),
  ], { id: 'largest', rows: [{ frame: [36, 115, 330, 132.6], placement: 'stacked', reason: 'size', parts: [
    { kind: 'name', frame: [36, 115, 150.3, 63.3] }, { kind: 'tag', frame: [36, 180.3, 158.3, 67.3] },
  ] }] }),
  // A number, and below it a line of two texts.
  'three lines': screen([
    cell(100, 98.7, [image('', 36, 115, 45, 45), text('驗證碼沒有收到', 97, 115, 118, 20.3), text('MEM-128', 97, 139.3, 66.3, 18), text('2人', 97, 159.7, 25, 18), text('後天', 130, 159.7, 30, 18)]),
  ], { rows: [{ frame: [36, 115, 330, 62.7], placement: 'fromTop', reason: 'row', parts: [
    { kind: 'picture', frame: [36, 115, 45, 45] }, { kind: 'name', frame: [97, 115, 118, 20.3] }, { kind: 'note', frame: [97, 139.3, 66.3, 38.4] },
  ] }] }),
  'outside of a list': { id: 'standard', own: [], system: node('Window', 0, 0, 402, 874), rows: [{
    frame: [36, 600, 330, 63], placement: 'fromTop', reason: 'row', parts: [
      { kind: 'picture', frame: [36, 600, 22, 20.3] }, { kind: 'name', frame: [76, 600, 200, 20.3] }, { kind: 'note', frame: [76, 624.3, 260, 38] },
    ],
  }] },
}

/** A page that did not come says so in the middle, higher than the pictures above it. */
const notLoaded = screen([
  cell(156.3, 75, [image('', 36, 171.3, 45, 45), text('三腳架', 97, 183.7, 50.7, 20.3), text('可借用', 311, 185.7, 52, 18)]),
  cell(231.3, 81.7, [text('無法載入更多', 150.3, 246.3, 101.3, 20.3), node('Button', 167.3, 265.7, 67.7, 44.3, { label: '再試一次' })]),
], { rows: [{ frame: [36, 171.3, 330, 45], placement: 'centered', parts: [{ kind: 'name', frame: [97, 183.7, 50.7, 20.3] }] }] })

/** A row of the largest text that shows two arrows below its name, as icon-mirrored. */
const showsArrows = screen([
  cell(261.3, 147.7, [text('下一個', 36, 276.3, 150.3, 63.3), image('chevron.forward', 46, 344.3, 25.3, 45), image('chevron.forward', 86, 344.3, 25.3, 45)]),
], { id: 'largest', rows: [{ frame: [36, 276.3, 330, 117.7], placement: 'stacked', reason: 'size', parts: [{ kind: 'name', frame: [36, 276.3, 150.3, 63.3] }, { kind: 'control', frame: [36, 339.7, 85.3, 54.3] }] }] })

const found = (one) => groupsIn(one).flatMap((rows) => faultsIn(rows)).map(({ row, fault }) => ({ y: Math.round(row.box.y * 10) / 10, fault }))
const all = (one) => [one, ...(one.children ?? []).flatMap(all)]
const move = (one, by) => all(one).forEach((each) => { each.frame = [each.frame[0], each.frame[1] + by, ...each.frame.slice(2)] })

const mirror = (one) => all(one).forEach((each) => { each.frame = [402 - each.frame[0] - each.frame[2], ...each.frame.slice(1)] })

/** Moves every part of every row down once: exactly this row has to be red. */
function breakPlaces(problems) {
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
    }
  }
}

/** Whole rows that are wrong. */
function breakGroups(problems) {
  const cases = [
    ['a row in the middle in a group from the top', 'from the top', ({ system }) => { system.children[1] = structuredClone(right['in the middle'].system.children[1]); move(system.children[1], 114.3) }, 214.3, '在正中間，這一組要靠上'],
    ['a row from the top without a reason', 'in the middle', ({ system }) => { system.children[1] = structuredClone(right['from the top'].system.children[1]); move(system.children[1], -114.3) }, 100, '靠上，但是這一組沒有一列需要'],
    ['an arrow on another line', 'from the top', ({ system }) => { system.children[0].children[0].children[0].children.at(-1).frame = [356.7, 151.2, 7, 12] }, 100, '這一組靠上（字比圖高）：箭頭太低 32'],
    ['a text past the edge of the list', 'from the top', ({ system }) => { system.children[0].children[0].children[0].children.at(-2).frame = [94, 161.3, 300, 38] }, 100, '「星期六的雲很多。」超出這一列 8'],
    ['a reply as wide as if it had an arrow', 'a reply', ({ rows }) => { rows[0].parts[1].frame = [137, 139.3, 270, 38] }, 100, '「note」超出這一列 41'],
    ['a line in the middle of another', 'three lines', ({ system }) => { system.children[0].children[0].children[0].children[2].frame[0] = 113.4 }, 100, '「MEM-128」沒有對齊名字的開頭，太後面 16.4'],
    ['the same from right to left', 'a reply', (one) => { const { system, rows } = one; one.page = 'rows-rtl'; mirror(system); mirror(rows[0]); rows[0].parts.forEach(mirror); rows[0].parts[1].frame[0] -= 41 }, 100, '「note」超出這一列 41'],
    ['a line before its row', 'outside of a list', ({ rows }) => { rows[0].parts[2].frame[0] = 30 }, 600, '「note」超出這一列 6', '「text」沒有對齊名字的開頭，太前面 46'],
    ['a line that begins behind the name', 'a line below', ({ system }) => { system.children.at(-1).frame[0] = 123 }, 156.3, '分隔線沒有對齊名字的開頭，太後面 20'],
    ['a time right beside a switch', 'something to touch', ({ system }) => { system.children[0].children[0].children[0].children[0].frame[2] = 266 }, 100, '「歸還提醒」貼著開關，只離 1，iOS 是 8'],
    ['a tag that ends in …', 'a tag that goes on in the next line', ({ system }) => { system.children[0].children[0].children[0].children[1].frame[3] = 24.3 }, 100, '「東館二樓木工教室和陶藝教」沒有寫完'],
    ['a large tag that ends in …', 'a tag at the largest size', ({ system }) => { all(system).filter(({ label }) => label === '可借用').forEach(({ frame }) => { frame[2] -= 30 }) }, 100, '「可借用」沒有寫完'],
    ['a row that says the other thing', 'from the top', (one) => { one.rows = [{ frame: [36, 229, 308, 43], placement: 'centered', parts: [] }] }, 214.3, '寫成置中'],
  ]
  for (const [what, name, change, y, ...wanted] of cases) {
    const copy = structuredClone(right[name])
    change(copy)
    const faults = found(copy)
    const isFound = faults.length === wanted.length && wanted.every((fault) => faults.some((one) => one.y === y && one.fault.startsWith(fault)))
    if (!isFound) problems.push(`${what}: wanted ${wanted} at ${y}, found ${JSON.stringify(faults)}`)
  }
}

export function selftest() {
  const problems = []
  breakPlaces(problems)
  breakGroups(problems)
  assert.deepEqual(problems, [])
  assert.deepEqual([found(notLoaded), found(showsArrows)], [[], []])
  const names = [['icon-mirrored', 'largest'], ['layout-rows-top-rtl', 'dark'], ['layout-margins', 'mirrored']]
  assert.deepEqual(names.map((one) => isMirrored(...one)), [false, true, true])
}
