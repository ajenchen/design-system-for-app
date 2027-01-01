// Lists everything that can be seen in a part of a picture, without anybody naming it first: shapes (cards, fields,
// buttons, bubbles), words, symbols, pictures and lines. What is drawn comes from the picture alone, so nothing can be
// forgotten; a recording only says what it is called. All numbers are in points.
import { bottom, flat, holds, right, toRect } from './boxes.mjs'

/** Less is noise or the see-through edge of something. The faintest ground of iOS differs from white by 12. */
const faintest = 8
/** The same on glass, through which one sees faintly what lies below. */
const faintestOnGlass = 40
/** A shape that holds other things is at least so large. Smaller ones are symbols. */
const smallestShape = 25
/** How much of the rows of a shape has to be of one colour. A photo has less. */
const flatShare = 0.45
/** The rim and the edge of a shape, which belong to no thing in it. */
const rim = 2

const middle = (rect) => [rect.x + rect.width / 2, rect.y + rect.height / 2]
export const contains = (outer, [x, y], slack = 0) => x >= outer.x - slack && x <= right(outer) + slack && y >= outer.y - slack && y <= bottom(outer) + slack
const common = (a, b) => Math.max(0, Math.min(right(a), right(b)) - Math.max(a.x, b.x)) * Math.max(0, Math.min(bottom(a), bottom(b)) - Math.max(a.y, b.y))
const size = ({ width, height }) => width * height
const cut = (place, by) => {
  const [x, y] = [Math.max(place.x, by.x), Math.max(place.y, by.y)]
  return { x, y, width: Math.min(right(place), right(by)) - x, height: Math.min(bottom(place), bottom(by)) - y }
}
/** How much two places are the same, 0 to 1. */
const alike = (a, b) => common(a, b) / (size(a) + size(b) - common(a, b) || 1)

/** A button that is drawn smaller than a finger needs, about in the middle of its place for the finger: `.touchTarget()`. */
const isInTarget = (ink, { type, place, whole = place }) => type === 'Button' && Math.max(whole.width, whole.height) < 45 && holds(whole, ink, 0)
  && Math.min(ink.width, ink.height) >= 20 && middle(whole).every((one, axis) => Math.abs(one - middle(ink)[axis]) < 3)

/** Between two pixels of a ground there is no larger step, also where a shadow makes it slowly darker. */
const step = 1
/** On glass, where what lies below shines through. */
const stepOnGlass = 3

/** The most frequent colour. */
function usual(colours) {
  const counts = new Map()
  let [best, most] = [0, 0]
  for (let index = 0; index < colours.length;) {
    // The same colour mostly goes on, so it is counted once for all that lie beside each other.
    const [colour, start] = [colours[index], index]
    while (colours[index] === colour) index += 1
    const count = (counts.get(colour) ?? 0) + index - start
    counts.set(colour, count)
    if (count > most) [best, most] = [colour, count]
  }
  return best
}
const packed = ([red, green, blue]) => (red << 16) | (green << 8) | blue
const unpacked = (colour) => [colour >> 16, (colour >> 8) & 255, colour & 255]
const parted = (a, b) => Math.max(Math.abs((a >> 16) - (b >> 16)), Math.abs(((a >> 8) & 255) - ((b >> 8) & 255)), Math.abs((a & 255) - (b & 255)))

/**
 * The groups of pixels that lie beside each other. `isIn` has a 1 for every pixel that counts. With `colours`, two
 * neighbours belong together only when there is no larger step between them and neither `isEdge`; without them always,
 * and at the corners as well.
 */
function groupsOf(across, down, isIn, { colours, isEdge, step } = {}) {
  // From the top, every pixel takes the number of the one before it or above it. Numbers that meet are one group.
  const labels = new Int32Array(across * down)
  const same = [0]
  const first = (label) => {
    let one = label
    while (same[one] !== one) one = same[one] = same[same[one]]
    return one
  }
  const unite = (a, b) => {
    const [one, other] = [first(a), first(b)]
    if (one !== other) same[Math.max(one, other)] = Math.min(one, other)
    return a
  }
  for (let y = 0; y < down; y += 1) {
    for (let x = 0; x < across; x += 1) {
      const here = y * across + x
      if (isIn[here] === 0) continue
      let left = x > 0 ? labels[here - 1] : 0
      let above = y > 0 ? labels[here - across] : 0
      if (colours) {
        const colour = colours[here]
        if (left !== 0 && (isEdge[here] === 1 || isEdge[here - 1] === 1 || (colour !== colours[here - 1] && parted(colour, colours[here - 1]) > step))) left = 0
        if (above !== 0 && (isEdge[here] === 1 || isEdge[here - across] === 1 || (colour !== colours[here - across] && parted(colour, colours[here - across]) > step))) above = 0
      } else if (y > 0) {
        const [before, behind] = [x > 0 ? labels[here - across - 1] : 0, x < across - 1 ? labels[here - across + 1] : 0]
        if (above === 0) above = before !== 0 && behind !== 0 && before !== behind ? unite(before, behind) : before || behind
      }
      if (left !== 0 && above !== 0 && left !== above) unite(left, above)
      labels[here] = left || above || same.push(same.length) - 1
    }
  }
  const found = []
  const numbers = new Int32Array(same.length)
  for (let y = 0; y < down; y += 1) {
    for (let x = 0; x < across;) {
      const label = labels[y * across + x]
      if (label === 0) {
        x += 1
        continue
      }
      const start = x
      const one = first(label)
      if (numbers[one] === 0) numbers[one] = found.push({ label: found.length + 1, left: across, top: y, right: 0, bottom: 0, count: 0 })
      const group = found[numbers[one] - 1]
      for (; x < across && labels[y * across + x] === label; x += 1) labels[y * across + x] = group.label
      group.count += x - start
      if (start < group.left) group.left = start
      if (x > group.right) group.right = x
      group.bottom = y + 1
    }
  }
  return { found, labels }
}

/**
 * The pieces in a place, each with the pixels that it fills. `mask` says which pixels belong to the place. The ground is
 * the group of pixels without a step between two of them that reaches farthest, so a bubble that goes from light to dark is one, and a
 * shadow belongs to what it falls on.
 */
function piecesOf(picture, { left, top, across, down, mask, step, least }) {
  const colours = new Int32Array(across * down)
  const { colours: bytes } = picture
  for (let y = 0; y < down; y += 1) {
    for (let x = 0; x < across; x += 1) {
      const at = ((top + y) * picture.width + left + x) * 3
      colours[y * across + x] = (bytes[at] << 16) | (bytes[at + 1] << 8) | bytes[at + 2]
    }
  }
  // The edge of a shape is no way into it: along a round corner its pixels go from one colour to the other in small steps.
  const isEdge = new Uint8Array(across * down)
  for (let y = 0; y < down; y += 1) {
    for (let x = 0; x < across; x += 1) {
      const at = y * across + x
      if ((x > 0 && x < across - 1 && colours[at - 1] !== colours[at + 1] && parted(colours[at - 1], colours[at + 1]) > 2 * step)
        || (y > 0 && y < down - 1 && colours[at - across] !== colours[at + across] && parted(colours[at - across], colours[at + across]) > 2 * step)) isEdge[at] = 1
    }
  }
  const smooth = groupsOf(across, down, mask, { colours, isEdge, step })
  // A white card can be larger than what is left of the page around it.
  const reach = (one) => (one && one.count > across * down * 0.02 ? (one.right - one.left) * (one.bottom - one.top) : 0)
  const largest = smooth.found.reduce((best, one) => (reach(one) > reach(best) || (reach(one) === reach(best) && one.count > (best?.count ?? 0)) ? one : best), undefined)
  if (!largest) return { found: [], labels: smooth.labels, page: [255, 255, 255], share: 0 }
  const some = []
  for (let index = 0; index < colours.length; index += 5) if (smooth.labels[index] === largest.label) some.push(colours[index])
  const page = usual(some)
  // The holes in letters and the page on the other side of a line.
  const isGround = new Uint8Array(smooth.found.length + 1)
  const other = new Uint32Array(smooth.found.length + 1)
  for (let index = 0; index < colours.length; index += 1) if (colours[index] !== page && parted(colours[index], page) > least) other[smooth.labels[index]] += 1
  let [flatPixels, allPixels] = [0, 0]
  for (const one of smooth.found) {
    allPixels += one.count
    if (one !== largest && other[one.label] * 2 > one.count) continue
    isGround[one.label] = 1
    flatPixels += one.count
  }
  const isDrawn = new Uint8Array(across * down)
  for (let index = 0; index < isDrawn.length; index += 1) if (mask[index] === 1 && isGround[smooth.labels[index]] === 0) isDrawn[index] = 1
  const { found, labels } = groupsOf(across, down, isDrawn)
  return { found, labels, page: unpacked(page), share: flatPixels / allPixels }
}

/** What a piece encloses: everything that cannot be reached from outside without crossing it. */
function filled(piece, labels, across) {
  const [w, h] = [piece.right - piece.left, piece.bottom - piece.top]
  const mask = new Uint8Array(w * h).fill(1)
  const next = []
  const visit = (x, y) => {
    if (x < 0 || y < 0 || x >= w || y >= h || mask[y * w + x] === 0) return
    if (labels[(piece.top + y) * across + piece.left + x] === piece.label) return
    mask[y * w + x] = 0
    next.push(y * w + x)
  }
  for (let x = 0; x < w; x += 1) [0, h - 1].forEach((y) => visit(x, y))
  for (let y = 0; y < h; y += 1) [0, w - 1].forEach((x) => visit(x, y))
  while (next.length > 0) {
    const here = next.pop()
    const [x, y] = [here % w, Math.floor(here / w)]
    visit(x - 1, y)
    visit(x + 1, y)
    visit(x, y - 1)
    visit(x, y + 1)
  }
  return mask
}

/** iOS draws the caret, and it blinks. It touches the letter before it, so it is painted over with what is behind it. */
export function paintCaret(picture, place) {
  const { scale } = picture
  const { left, top, right, bottom } = picture.pixels(place)
  const isBright = (one) => Math.max(...one) - Math.min(...one) > 90
  const isLike = (one, other) => one.every((value, channel) => Math.abs(value - other[channel]) <= 12)
  for (let x = left + 2; x < right - 4 * scale; x += 1) {
    let start = top
    for (let y = top; y <= bottom; y += 1) {
      // The left edge of a line two points wide: another colour before it, and another behind it.
      const here = y < bottom ? picture.at(x, y) : [0, 0, 0]
      const isPart = isBright(here) && (y === start || isLike(here, picture.at(x, start))) && !isLike(here, picture.at(x - 2, y)) && !isLike(here, picture.at(x + Math.round(3 * scale), y))
      if (isPart) continue
      if (y - start > 15 * scale) {
        const ground = picture.ground({ x: x / scale - 12, y: start / scale, width: 26, height: (y - start) / scale })
        // Its edge has another colour where a letter touches it, its middle has not.
        const isInside = (line) => isLike(picture.at(x + 2, line), picture.at(x + 2, Math.floor((start + y) / 2)))
        let [from, to] = [start, y]
        while (from > 0 && isInside(from - 1)) from -= 1
        while (to < picture.height && isInside(to)) to += 1
        for (let line = Math.max(0, from - 3); line < Math.min(picture.height, to + 3); line += 1) for (let column = x - 1; column < x + 3 * scale; column += 1) picture.paint(column, line, ground)
      }
      start = y + 1
    }
  }
}

/**
 * Where a shape is without the tail of a bubble, which hangs at one corner: its last lines lie far from the middle of the
 * others, those of a round corner do not.
 */
function withoutTail(mask, w, h) {
  const isAside = (list, long) => {
    const [first, last] = [list.indexOf(1), list.lastIndexOf(1)]
    return first < 0 || Math.abs((first + last) / 2 - long / 2) > long * 0.2
  }
  const line = (y) => mask.subarray(y * w, (y + 1) * w)
  const column = (x) => Uint8Array.from({ length: h }, (_, y) => mask[y * w + x])
  let [right, bottom] = [w, h]
  while (bottom > h / 2 && isAside(line(bottom - 1), w)) bottom -= 1
  while (right > w / 2 && isAside(column(right - 1), h)) right -= 1
  return { right, bottom }
}

/** The mask without its rim, as wide in the corners of a round as at its sides. */
function withoutRim(mask, w, h, by) {
  let now = mask
  for (let turn = 0; turn < by; turn += 1) {
    const then = new Uint8Array(now.length)
    for (let y = 1; y < h - 1; y += 1) {
      for (let x = 1; x < w - 1; x += 1) {
        const at = y * w + x
        const isInner = now[at] && now[at - 1] && now[at + 1] && now[at - w] && now[at + w]
        if (isInner && (turn % 2 === 0 || (now[at - w - 1] && now[at - w + 1] && now[at + w - 1] && now[at + w + 1]))) then[at] = 1
      }
    }
    now = then
  }
  return now
}

/**
 * On a light page the rim of a wide glass is only seen at its two ends: `(` and `)` at the same height are one shape.
 * What is between them stays what it is.
 */
function withEnds(list) {
  const isEnd = ({ kind, place, share }) => kind === '墨' && place.height >= smallestShape && place.width < place.height && share < 0.35
  const ends = list.filter(isEnd).sort((a, b) => a.place.x - b.place.x)
  const pairs = ends.flatMap((one, index) => {
    const other = ends.slice(index + 1).find(({ place }) => Math.abs(place.y - one.place.y) < 1 && Math.abs(place.height - one.place.height) < 1)
    return other ? [[one, other]] : []
  })
  const used = pairs.flat()
  return [
    ...pairs.map(([one, other]) => ({ kind: '底', place: { ...one.place, width: right(other.place) - one.place.x }, ground: one.ground, colour: one.ground })),
    ...list.filter((one) => !used.includes(one)),
  ]
}

/** Everything that is drawn there, the shapes with what lies in them. */
function drawn(picture, place, isGlyph, depth = 0) {
  const { scale } = picture
  const { found, labels, page, share } = piecesOf(picture, place)
  const list = []
  const shapes = []
  for (const piece of found.sort((a, b) => (b.right - b.left) * (b.bottom - b.top) - (a.right - a.left) * (a.bottom - a.top))) {
    const [w, h] = [piece.right - piece.left, piece.bottom - piece.top]
    const rect = picture.toPoints({ left: place.left + piece.left, top: place.top + piece.top, right: place.left + piece.right, bottom: place.top + piece.bottom })
    if (piece.count < 3) continue
    // What lies in a shape is found again when that shape is looked at.
    const inShape = shapes.find((one) => piece.left >= one.left && piece.right <= one.right && piece.top >= one.top && piece.bottom <= one.bottom
      && one.mask[(Math.floor((piece.top + piece.bottom) / 2) - one.top) * (one.right - one.left) + Math.floor((piece.left + piece.right) / 2) - one.left])
    if (inShape) continue
    if (h <= 1.4 * scale && w > 20 * scale) {
      // The light on the rim of a glass.
      if (depth > 0 && h < scale / 2 && Math.min(piece.top, place.down - piece.bottom) < 4 * scale) continue
      list.push({ kind: '線', place: rect, ground: page, colour: picture.colour({ ...rect, y: rect.y - 1, height: rect.height + 2 }) })
      continue
    }
    const isLarge = Math.min(rect.width, rect.height) >= smallestShape && !isGlyph(rect)
    if (isLarge) {
      const mask = filled(piece, labels, place.across)
      const covered = mask.reduce((sum, one) => sum + one, 0)
      if (covered > w * h * 0.6) {
        const inner = { left: place.left + piece.left, top: place.top + piece.top, across: w, down: h, mask: withoutRim(mask, w, h, Math.round(rim * scale)), step: place.step, least: place.least }
        const inside = depth < 5 ? drawn(picture, inner, isGlyph, depth + 1) : { list: [], share: 0 }
        const photo = inside.list.find((one) => one.kind === '圖' && alike(one.place, rect) > 0.85)
        if (photo) {
          const { x, y, width, height } = photo.place
          shapes.push({ ...piece, mask })
          list.push({ ...photo, ground: page, place: { x: x - rim, y: y - rim, width: width + 2 * rim, height: height + 2 * rim } })
          continue
        }
        const isPicture = inside.share < flatShare
        shapes.push({ ...piece, mask })
        const end = withoutTail(mask, w, h)
        const body = { ...rect, width: end.right / scale, height: end.bottom / scale }
        list.push({ kind: isPicture ? '圖' : '底', place: body, ground: page, colour: inside.page })
        if (!isPicture) list.push(...inside.list)
        continue
      }
    }
    list.push({ kind: '墨', place: rect, ground: page, share: piece.count / (w * h) })
  }
  return { list: withEnds(list), page, share }
}

const kinds = new Set([
  'Text', 'Button', 'Image', 'Toggle', 'TextField', 'SearchField', 'SecureField', 'TextEditor', 'ProgressView', 'SegmentedControl', 'DatePicker',
  'Link', 'Stepper', 'Slider', 'Picker', 'MenuItem', 'PageControl',
])
const writing = new Set(['Text', 'TextField', 'SearchField', 'SecureField', 'TextEditor'])
/** Pictures: what is in them are no parts of the screen. */
const isPicture = (node) => node && (['Avatar', 'Photo', 'AttachmentThumbnail'].includes(node.type)
  // A symbol is an image as well.
  || (node.type === 'Image' && Math.min(node.place.width, node.place.height) >= 32))
const drawings = new Set(['Avatar', 'Photo', 'Symbol', 'AttachmentThumbnail', 'Tag', 'Rating', 'Token'])

/** What a recording says is there: by its kind and its name, the smallest first. */
function namedIn({ system, own = [] }) {
  const nodes = []
  const add = (type, label, frame, more) => {
    const place = toRect(frame)
    if (place.width < 1 || place.height < 1) return
    // A space gives a row the height of a line. Nothing is drawn there.
    if (type === 'Text' && label && !label.trim()) return
    const same = nodes.find((one) => one.type === type && one.isInCell === more?.isInCell && alike(one.place, place) > 0.95)
    // A name that we gave a text can be cut to the height of its words. The text itself is as high as its line.
    const line = type === 'Text' && label && nodes.find((one) => one.type === type && one.label === label && holds(place, one.place, 0.5) && Math.abs(one.place.width - place.width) < 1)
    if (same) same.label ||= label
    else if (line) Object.assign(line, more, { place })
    else nodes.push({ type, label, place, ...more })
  }
  for (const { facts, frame } of own) {
    const font = facts.tokens?.find(({ property }) => property === 'font')
    if (facts.name === 'Text' || drawings.has(facts.name)) add(facts.name, facts.label ?? '', frame, font && { font: font.name.replace('Font.', '') })
  }
  // A button can hold another, a text without a name, and a text as large as itself, which is the name of its symbol: all are
  // the button. The bar of a progress view is one again.
  const visit = ({ type, label, value, identifier, frame, children = [] }, button, isInCell = false) => {
    const name = label || (writing.has(type) && value) || identifier || ''
    const isOfButton = button && (button.type === type || (button.type !== 'ProgressView' && ['Text', 'Image'].includes(type)))
      && (!name || ((name !== button.name || frame[3] > 30) && alike(toRect(frame), button.place) > 0.95))
    if (kinds.has(type) && !isOfButton) add(type, name, frame, { isInCell, ...(writing.has(type) && value && { words: value }) })
    // In a row of iOS the text reaches over the symbol before it.
    for (const { frame: symbol } of children.filter((one) => one.type === 'Image' && !one.label && children.some((other) => other.type === 'Text' && holds(toRect(other.frame), toRect(one.frame))))) add('Image', '', symbol, { isInCell })
    for (const child of children) visit(child, ['Button', 'Toggle', 'ProgressView'].includes(type) && name ? { type, name, place: toRect(frame) } : button, isInCell || type === 'Cell')
  }
  visit(system)
  return nodes.sort((a, b) => size(a.place) - size(b.place))
}

/**
 * Glass that floats over a list, and an open menu. Below it something else is drawn, so it is looked at by itself, and what
 * the recording says of the rows below it is not seen there.
 */
function layersIn({ system, own = [] }) {
  const nodes = flat(system).filter(({ frame }) => frame[2] > 0 && frame[3] > 0)
  const wide = system.frame[2] * 0.95
  // iOS hides everything below an open menu from the recording: its list is the only one, and narrow.
  const menus = nodes.flatMap((node) => (node.children ?? []).filter((one) => one.type === 'List' && one.frame[2] < wide && one.frame[3] > node.frame[3])
    .map(() => ({ type: 'Menu', label: '', place: toRect(node.frame) })))
  const rows = menus.length > 0 ? [] : nodes.filter(({ type }) => type === 'Cell').map(({ frame }) => toRect(frame))
  const isInRow = (place) => rows.some((row) => holds(row, place, 3))
  const floating = [
    ...own.filter(isBody).map(bodyOf),
    ...nodes.filter(({ type, label }) => type === 'Button' && label).map(({ type, label, frame }) => ({ type, label, place: glassIn(system, frame) ?? toRect(frame) })),
  ].filter(({ place }) => place.width < wide && size(place) > 0 && !isInRow(place) && rows.some((row) => common(row, place) > 0))
  const all = [...menus, ...floating].sort((a, b) => size(b.place) - size(a.place))
  // The place for a finger reaches over the edge of the glass on which its button lies.
  const isOn = (one, { place }) => holds(place, one.place, 2) || (one.type === 'Button' && contains(place, middle(one.place)))
  return { layers: all.filter((one, index) => !all.slice(0, index).some((larger) => isOn(one, larger))), isInRow }
}

/**
 * iOS gives a button of a bar without the glass that it draws around it. That is an element without a name, a little larger
 * than the button and as high as the bar in which it stands.
 */
function glassIn(system, frame) {
  const place = toRect(frame)
  const around = flat(system).filter(({ type, frame: one }) => type === 'Other' && holds(toRect(one), place, 0)).map(({ frame: one }) => toRect(one))
  const bars = around.filter(({ width }) => width >= system.frame[2] * 0.9)
  return around.find((one) => one.width - place.width > 2 && one.height - place.height > 2 && Math.max(one.width - place.width, one.height - place.height) <= 34
    && bars.some((bar) => Math.abs(bar.height - one.height) < 1 && Math.abs(bar.y - one.y) < 1))
}

/** A component of ours that is more than a text or a drawing. */
const isBody = ({ facts }) => facts.name !== 'Text' && !drawings.has(facts.name)
const bodyOf = ({ facts, frame }) => ({ type: facts.name, label: facts.label ?? '', place: toRect(frame) })

/**
 * Pieces that belong together: the letters of a word, the words of a line. `widest` is the room between two of them, as a
 * part of their height.
 */
function together(pieces, widest) {
  const groups = pieces.map((piece) => ({ ...piece, ink: { ...piece.ink }, count: 1 }))
  const isOne = (a, b) => {
    const [p, q] = [a.ink, b.ink]
    const across = Math.max(p.x, q.x) - Math.min(right(p), right(q))
    const down = Math.max(p.y, q.y) - Math.min(bottom(p), bottom(q))
    const high = Math.max(p.height, q.height)
    // The lines in the symbol of a document lie in its outline.
    if (high < 60 && (holds(p, q, 0.5) || holds(q, p, 0.5))) return true
    return high <= 34 && down < 0 && across < Math.max(4, high * widest)
  }
  for (let index = 0; index < groups.length; index += 1) {
    const other = groups.findIndex((one, at) => at > index && isOne(groups[index], one))
    if (other < 0) continue
    const [{ ink: q, count }] = groups.splice(other, 1)
    groups[index].count += count
    const { ink: p } = groups[index]
    const [x, y] = [Math.min(p.x, q.x), Math.min(p.y, q.y)]
    groups[index].ink = { x, y, width: Math.max(right(p), right(q)) - x, height: Math.max(bottom(p), bottom(q)) - y }
    index = -1
  }
  return groups
}
const around = (places) => {
  const [x, y] = [Math.min(...places.map((one) => one.x)), Math.min(...places.map((one) => one.y))]
  return { x, y, width: Math.max(...places.map(right)) - x, height: Math.max(...places.map(bottom)) - y }
}

/**
 * The parts of a place on a screen. `ink` is what is drawn. `place` is the frame of a text, because a letter can be lower
 * than its line; of everything else it is the same as `ink`.
 */
export function partsIn(picture, region, screen) {
  const { layers, isInRow } = screen?.system ? layersIn(screen) : { layers: [] }
  // iOS draws an open menu and dims the page, which has no names then.
  const menus = layers.filter(({ type }) => type === 'Menu')
  if (menus.length > 0) return { page: picture.ground(region), parts: menus.map((is) => ({ kind: '底', ink: is.place, place: is.place, is, colour: picture.ground(is.place) })) }
  const named = screen?.system ? namedIn(screen) : []
  const carets = named.filter((one) => writing.has(one.type) && one.type !== 'Text' && common(one.place, region) > 0).map(({ place }) => place)
  for (const place of carets) paintCaret(picture, place)
  const parts = []
  for (const { place, ...is } of layers.filter((one) => holds(region, one.place, 1))) {
    const isBelow = (one) => one.isInCell ?? isInRow(one.place)
    // What does not fit is scrolled sideways, and cut at the edge.
    const inside = named.filter((one) => common(one.place, place) > size(one.place) / 2 && alike(one.place, place) < 0.95 && !isBelow(one))
      .map((one) => ({ ...one, place: cut(one.place, place), whole: one.place }))
    const seen = look(picture, place, inside, { step: stepOnGlass, least: faintestOnGlass, isRound: true })
    parts.push({ kind: '底', ink: place, place, is: { ...is, place }, colour: seen.page, isFrame: true }, ...seen.parts)
  }
  // What is half below a layer cannot be measured.
  const isBelow = ({ place }) => layers.some((layer) => common(layer.place, place) > size(place) * 0.1)
  const rest = look(picture, region, named.filter((one) => !isBelow(one)), {
    step, least: faintest, bodies: (screen?.own ?? []).filter(isBody).map(bodyOf),
    without: [...layers, ...named.filter(isBelow)].map(({ place }) => place),
  })
  return { page: rest.page, parts: [...rest.parts, ...parts], carets }
}

/** iOS says where a thing is without the rim of its glass. A frame that is larger than the glass is the place for a finger. */
function placeOf({ kind, is, ink }) {
  const isIts = is && (kind === '字' || (alike(is.place, ink) > 0.9 && (kind !== '底' || holds(ink, is.place, 0.5))))
  return isIts ? is.place : ink
}

/**
 * The edge of a glass is not found when something lies below it: `isFrame`. The same glass on another screen, in `known`,
 * says how far its edge is from its frame.
 */
export function withEdges(parts, known) {
  if (!parts.some(({ isFrame }) => isFrame)) return parts
  const isSameGlass = (a, b) => a.is.type === b.is?.type && a.is.label === b.is.label
  const drawn = known.filter((one) => one.kind === '底' && one.is && !one.isFrame && alike(one.is.place, one.ink) > 0.8)
  return nested(withNames(parts.map((part) => {
    const other = part.isFrame && drawn.find((one) => isSameGlass(part, one))
    if (!other) return part
    const [frame, { x, y, width, height }] = [part.is.place, other.is.place]
    const ink = { x: frame.x + other.ink.x - x, y: frame.y + other.ink.y - y, width: frame.width + other.ink.width - width, height: frame.height + other.ink.height - height }
    return { ...part, ink, place: placeOf({ ...part, ink }), isFrame: false }
  })))
}

/** What is drawn in a place, with the names in `named`. `bodies` name only whole shapes. */
function look(picture, region, named, { step, least, isRound = false, without = [], bodies = [], of }) {
  const texts = named.filter(({ type }) => type === 'Text')
  const symbols = named.filter(({ type, place }) => type === 'Image' && texts.some((text) => holds(text.place, place)))
  const isGlyph = (rect) => of || texts.some(({ place }) => holds(place, rect) && rect.height < 40) && !symbols.some(({ place }) => holds(place, rect, 2))
  const { left, top, across, down } = picture.pixels(region)
  // A component of ours says where its pictures are. What lies on one is listed by its frame, because on a photo everything
  // is drawn on something else.
  const shown = named.filter((one) => ['Avatar', 'Photo', 'AttachmentThumbnail', 'Tag'].includes(one.type) && one !== of && common(one.place, region) > size(one.place) * 0.05)
  const mask = new Uint8Array(across * down).fill(1)
  if (isRound) {
    // The corners of its box show what lies below it.
    const [edge, corner] = [rim * picture.scale, Math.min(across, down, 64 * picture.scale) / 2]
    for (let y = 0; y < down; y += 1) {
      for (let x = 0; x < across; x += 1) {
        const [dx, dy] = [Math.max(corner - x, x - across + corner, 0), Math.max(corner - y, y - down + corner, 0)]
        if (Math.hypot(dx, dy) > corner - edge) mask[y * across + x] = 0
      }
    }
  }
  const cuts = [...shown.map(({ place }) => place), ...without.map(({ x, y, width, height }) => ({ x: x - rim, y: y - rim, width: width + 2 * rim, height: height + 2 * rim }))]
  for (const place of cuts.filter((one) => common(one, region) > 0)) {
    const cut = picture.pixels(place)
    for (let y = Math.max(cut.top, top); y < Math.min(cut.bottom, top + down); y += 1) mask.fill(0, (y - top) * across + Math.max(0, cut.left - left), (y - top) * across + Math.min(across, cut.right - left))
  }
  const { list, page } = drawn(picture, { left, top, across, down, mask, step, least }, isGlyph)
  const parts = []
  const loose = new Map()
  const add = (part) => parts.push({ ...part, place: placeOf(part) })
  const pictures = shown.filter(({ type }) => type !== 'Tag').map(({ place }) => place)
  const lookedInto = new Set()
  for (const is of shown) {
    const inside = insideOf(picture, is, named)
    add({ kind: is.type === 'Tag' ? '底' : '圖', ink: is.place, is, ground: page, colour: is.type === 'Tag' ? inside.page : undefined })
    parts.push(...inside.parts)
    for (const one of inside.parts) lookedInto.add(one.is)
  }
  for (const { kind, place: ink, ...one } of list) {
    if ([...pictures, ...shown.map(({ place }) => place)].some((one) => holds(one, ink, 1))) continue
    if (kind === '墨') {
      const centre = middle(ink)
      const owner = symbols.find(({ place }) => holds(place, ink, 2)) ?? named.find(({ type, place }) => type === 'Text' && contains(place, centre, 1))
        ?? named.find(({ type, place }) => !['Text', 'SegmentedControl'].includes(type) && contains(place, centre) && holds(place, ink, 3))
      if (!loose.has(owner)) loose.set(owner, [])
      loose.get(owner).push({ ...one, ink })
      continue
    }
    const known = kind === '線' ? undefined : named.filter(({ type, place }) => type !== 'Text' && alike(place, ink) > 0.6)
      .sort((a, b) => alike(b.place, ink) - alike(a.place, ink))[0] ?? (kind === '底' ? named.find((one) => isInTarget(ink, one)) ?? bodies.find(({ place }) => alike(place, ink) > 0.8) : undefined)
    if (kind === '圖' || isPicture(known)) pictures.push(ink)
    add({ ...one, kind: isPicture(known) ? '圖' : kind, ink, is: known })
  }
  for (const [owner, all] of loose) {
    // A ground that goes from light to dark leaves single pixels.
    const pieces = all.some(({ ink }) => size(ink) > 20) ? all.filter(({ ink }) => size(ink) >= 1) : all
    if (pieces.some(({ ink }) => pictures.some((picture) => holds(picture, ink, 1)))) continue
    // The name of a whole row is read as one text. What is drawn in it is its picture, its words and its symbols.
    const isRow = owner?.type === 'Text' && named.some((one) => one !== owner && one.type === 'Text' && holds(owner.place, one.place) && size(one.place) < size(owner.place) * 0.7)
    const isWriting = writing.has(owner?.type) && !isRow
    for (const { ink, ground, count = 1 } of isWriting || owner?.type === 'Image' ? [{ ...pieces[0], ink: around(pieces.map(({ ink }) => ink)) }] : together(pieces, isRow ? 0.6 : 0.35)) {
      if (size(ink) < 2) continue
      const colour = picture.colour({ x: ink.x - 0.4, y: ink.y - 0.4, width: ink.width + 0.8, height: ink.height + 0.8 }, ground)
      // The end of a round corner, or of a shadow.
      if (Math.max(ink.width, ink.height) < 6 && ground && parted(packed(colour), packed(ground)) < faintestOnGlass) continue
      const isWords = isWriting || (owner?.type !== 'Image' && count > 1 && ink.height > 7 && ink.width > ink.height * 1.2)
      const kind = isPicture(owner) ? '圖' : isWords ? '字' : '符號'
      add({ kind, ink: kind === '符號' && owner ? withRest(picture, ink, owner.place, shown.map(({ place }) => place), page) : ink, is: isRow ? { ...owner, type: '列' } : owner, ground, colour })
    }
  }
  for (const on of pictures) {
    const inner = named.filter((one) => ['Button', 'Text', 'ProgressView'].includes(one.type) && one.label && holds(on, one.place, 0) && size(one.place) < size(on) * 0.6 && !lookedInto.has(one))
    for (const is of inner) if (!isPicture(named.find(({ place }) => alike(place, on) > 0.9)) || !/^.$/.test(is.label)) add({ kind: is.type === 'Text' ? '字' : Math.min(is.place.width, is.place.height) >= 80 ? '圖' : '符號', ink: is.place, is, ground: undefined, colour: undefined })
  }
  return { page, parts }
}

/**
 * The × of a photo lies half on it. The part on the photo has not been looked at: it is where the colour at the edge of the
 * photo goes on. A colour that reaches the end of the button is that of the photo.
 */
function withRest(picture, ink, place, photos, page) {
  const [own, end] = [picture.pixels(ink), picture.pixels(place)]
  const colourAt = (x, y) => packed(picture.at(x, y))
  let whole = own
  for (const photo of photos.filter((one) => common(one, place) > 0 && !holds(one, ink, 0)).map((one) => picture.pixels(one))) {
    const isIn = (box, x, y) => x >= box.left && x < box.right && y >= box.top && y < box.bottom
    const around = (x, y) => [[x - 1, y], [x + 1, y], [x, y - 1], [x, y + 1]]
    const next = []
    const seen = new Set()
    const visit = (x, y, colour) => {
      const key = y * picture.width + x
      if (seen.has(key) || !isIn(photo, x, y) || !isIn(end, x, y) || parted(colourAt(x, y), colour) > step) return
      seen.add(key)
      next.push([x, y, colour])
    }
    for (let y = own.top; y < own.bottom; y += 1) {
      for (let x = own.left; x < own.right; x += 1) {
        const colour = colourAt(x, y)
        if (!isIn(photo, x, y) && parted(colour, packed(page)) > faintest) for (const [column, row] of around(x, y)) visit(column, row, colour)
      }
    }
    let rest = whole
    while (next.length > 0) {
      const [x, y, colour] = next.pop()
      rest = { left: Math.min(rest.left, x), top: Math.min(rest.top, y), right: Math.max(rest.right, x + 1), bottom: Math.max(rest.bottom, y + 1) }
      for (const [column, row] of around(x, y)) visit(column, row, colour)
    }
    if (rest.left > end.left && rest.top > end.top && rest.right < end.right && rest.bottom < end.bottom) whole = rest
  }
  return whole === own ? ink : picture.toPoints(whole)
}

/** The letters or the symbol of an avatar as one part, and what stands on a tag. A photo has no parts. */
function insideOf(picture, is, named) {
  if (!['Avatar', 'Tag'].includes(is.type)) return { parts: [] }
  const texts = named.filter(({ type, place }) => type === 'Text' && holds(is.place, place, 3) && alike(place, is.place) < 0.95)
  const { page, parts } = look(picture, is.place, texts, { step, least: is.type === 'Tag' ? faintest : faintestOnGlass, isRound: true, of: is })
  if (is.type === 'Tag') return { page, parts: parts.map((one) => ({ ...one, is: one.is ?? is })) }
  const ink = parts.length > 0 && around(parts.map((one) => one.ink))
  if (!ink || parts.length > 8 || parts.some(({ kind }) => !['字', '符號'].includes(kind)) || Math.max(ink.width, ink.height) > is.place.width * 0.75) return { parts: [] }
  return { page, parts: [{ ...parts[0], kind: texts.length > 0 ? '字' : '符號', ink, place: ink, is: texts[0] ?? is, inside: is }] }
}

/** The smallest shape around every part, and what is in every shape. */
export function nested(parts) {
  const shapes = parts.filter(({ kind }) => kind === '底')
  return parts.map((part) => ({ ...part, in: shapes.filter((one) => one !== part && holds(one.ink, part.ink, 1) && size(one.ink) > size(part.ink) * 1.05)
    .sort((a, b) => size(a.ink) - size(b.ink))[0] }))
}

/**
 * What a part is called: by the recording, a shape without a name by the first words in it, everything else by its kind.
 * In their order from the top and the left.
 */
export function withNames(parts) {
  const sorted = [...parts].sort((a, b) => (Math.abs(a.ink.y - b.ink.y) > 4 ? a.ink.y - b.ink.y : a.ink.x - b.ink.x))
  const short = (label) => label.split('\n')[0].slice(0, 24)
  const nameOf = (part) => {
    const { kind, is, ink } = part
    if (!is) {
      const first = kind === '底' && sorted.find((one) => one.kind === '字' && one.is?.label && holds(ink, one.ink))
      return first ? `底(${short(first.is.label)})` : kind
    }
    const own = is.label ? `${is.type}(${short(is.label)})` : is.type
    // The words in a field and the symbol in a button are something else than its shape.
    return is.type === 'Text' || (isPicture(is) && kind === '圖') || kind === '底' ? own : `${own} 的${kind}`
  }
  const names = numbered(sorted.map(nameOf))
  return sorted.map((one, index) => ({ ...one, name: names[index] }))
}

/** The same name again gets a number. */
export function numbered(names) {
  const used = new Map()
  return names.map((name) => {
    used.set(name, (used.get(name) ?? 0) + 1)
    return names.filter((other) => other === name).length > 1 ? `${name} ${used.get(name)}` : name
  })
}
