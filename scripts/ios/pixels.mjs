// Finds what is drawn in a part of a recorded picture: things that iOS does not name, such as a checkmark, the round of a
// person or the corner of a shape. All numbers are in points; a pixel is a third or half of one.
import { closeSync, openSync, readFileSync, readSync } from 'node:fs'
import { inflateSync } from 'node:zlib'

/** The colours of a PNG as the simulator writes them: true colour, not interlaced, 8 or 16 bits. */
function decode(file, { width, height }) {
  const png = readFileSync(file)
  const [depth, type, , , interlace] = png.subarray(24, 29)
  const samples = { 2: 3, 6: 4 }[type]
  if (!samples || interlace || depth < 8) throw Error(`${file} is not a picture of the simulator`)
  const parts = []
  for (let at = 8; at < png.length;) {
    const size = png.readUInt32BE(at)
    if (png.toString('latin1', at + 4, at + 8) === 'IDAT') parts.push(png.subarray(at + 8, at + 8 + size))
    at += size + 12
  }
  const raw = inflateSync(Buffer.concat(parts))
  const bytes = (samples * depth) / 8
  const stride = width * bytes
  // Every byte of a line is written as the difference from the one before it, the one above it, or both: how, is the first
  // byte of the line. Of 16 bits the first 8 are enough, and how far one sees through a picture nobody asks.
  const row = width * 3
  // With an empty line above the first.
  const all = new Uint8Array(row * (height + 1))
  const nothing = Buffer.alloc(stride)
  for (let y = 0; y < height; y += 1) {
    const start = y * (stride + 1) + 1
    const filter = raw[start - 1]
    const [first, end] = [(y + 1) * row, (y + 2) * row]
    if (filter === 2 && nothing.equals(raw.subarray(start, start + stride))) {
      all.copyWithin(first, first - row, first)
      continue
    }
    for (let one = 0; one < 3; one += 1) {
      let from = start + (one * depth) / 8
      let left = 0
      if (filter === 0) for (let to = first + one; to < end; to += 3, from += bytes) all[to] = raw[from]
      else if (filter === 1) for (let to = first + one; to < end; to += 3, from += bytes) all[to] = left = (left + raw[from]) & 255
      else if (filter === 2) for (let to = first + one; to < end; to += 3, from += bytes) all[to] = all[to - row] + raw[from]
      else if (filter === 3) for (let to = first + one; to < end; to += 3, from += bytes) all[to] = left = (((left + all[to - row]) >> 1) + raw[from]) & 255
      else for (let to = first + one, before = 0; to < end; to += 3, from += bytes) {
        const up = all[to - row]
        const a = Math.abs(up - before)
        const b = Math.abs(left - before)
        const c = Math.abs(left + up - 2 * before)
        all[to] = left = ((a <= b && a <= c ? left : b <= c ? up : before) + raw[from]) & 255
        before = up
      }
    }
  }
  return all.subarray(row)
}

function sizeOf(file) {
  const [head, png] = [Buffer.alloc(24), openSync(file)]
  readSync(png, head, 0, 24, 0)
  closeSync(png)
  return { width: head.readUInt32BE(16), height: head.readUInt32BE(20) }
}

/** How far two colours are apart, 0 to 255. */
export const apart = (a, b) => Math.max(Math.abs(a[0] - b[0]), Math.abs(a[1] - b[1]), Math.abs(a[2] - b[2]))
/** Less is noise or the see-through edge of something. The faintest ground of iOS differs from white by 12. */
const least = 8
export const hex = (colour) => `#${colour.map((one) => one.toString(16).padStart(2, '0')).join('')}`

/** Whether a box is more than a pixel or two larger. */
export const isLarger = (box, place) => box.width - place.width > 1 || box.height - place.height > 1

function hueOf([red, green, blue]) {
  const [high, low] = [Math.max(red, green, blue), Math.min(red, green, blue)]
  const range = high - low
  if (range < 60) return undefined
  const sixth = high === red ? ((green - blue) / range + 6) % 6 : high === green ? (blue - red) / range + 2 : (red - green) / range + 4
  return sixth * 60
}
/** The blue of the accent colour and of iOS, in light and in dark. */
export function isTint(colour) {
  const hue = hueOf(colour)
  return hue !== undefined && hue > 195 && hue < 240
}

/** Those whose pixels are in memory: 10 MB each, so only the last few. */
const inMemory = []

export class Picture {
  /** @param size The width of the screen in points. @param prepare What is painted over each time it is read. */
  constructor(file, size, prepare) {
    Object.assign(this, { file, ...sizeOf(file), bytes: undefined, prepare })
    this.scale = this.width / size
  }

  /** Three bytes for every pixel, read when somebody asks for the first. */
  get colours() {
    if (!this.bytes) {
      this.bytes = decode(this.file, this)
      inMemory.push(this)
      if (inMemory.length > 6) inMemory.shift().bytes = undefined
      this.prepare?.(this)
    }
    return this.bytes
  }

  at(x, y) {
    const { colours } = this
    const start = (y * this.width + x) * 3
    return [colours[start], colours[start + 1], colours[start + 2]]
  }

  /** The colour of one point, or nothing beside the screen. */
  point(x, y) {
    const [left, top] = [Math.round(x * this.scale), Math.round(y * this.scale)]
    return left >= 0 && top >= 0 && left < this.width && top < this.height ? this.at(left, top) : undefined
  }

  paint(x, y, colour) {
    this.colours.set(colour, (y * this.width + x) * 3)
  }

  /** The pixels of a place in points, as far as they are on the screen. */
  pixels({ x, y, width, height }) {
    const [left, top] = [Math.max(0, Math.round(x * this.scale)), Math.max(0, Math.round(y * this.scale))]
    const right = Math.min(this.width, Math.round((x + width) * this.scale))
    const bottom = Math.min(this.height, Math.round((y + height) * this.scale))
    if (right - left < 1 || bottom - top < 1) throw Error('不在畫面上')
    return { left, top, right, bottom, across: right - left, down: bottom - top }
  }

  toPoints({ left, top, right, bottom }) {
    return { x: left / this.scale, y: top / this.scale, width: (right - left) / this.scale, height: (bottom - top) / this.scale }
  }

  /** The colour in the middle of a place, so far down as `share` of its height. For a colour that changes on the way. */
  colourAt(place, share) {
    const { left, top, across, down } = this.pixels(place)
    return this.at(left + Math.floor(across / 2), top + Math.floor(down * share))
  }

  /** The most frequent colour: what the rest is drawn on. */
  ground(place) {
    const { left, top, right, bottom } = this.pixels(place)
    const { colours, width } = this
    const counts = new Map()
    // The same colour mostly goes on, so it is counted once for all that lie beside each other.
    let [last, run] = [-1, 0]
    for (let y = top; y < bottom; y += 1) {
      for (let x = left, at = (y * width + left) * 3; x < right; x += 1, at += 3) {
        const key = (colours[at] << 16) | (colours[at + 1] << 8) | colours[at + 2]
        if (key !== last) {
          if (run > 0) counts.set(last, (counts.get(last) ?? 0) + run)
          ;[last, run] = [key, 0]
        }
        run += 1
      }
    }
    counts.set(last, (counts.get(last) ?? 0) + run)
    const [key] = [...counts].reduce((best, one) => (one[1] > best[1] ? one : best))
    return [key >> 16, (key >> 8) & 255, key & 255]
  }

  /**
   * What is drawn there, in pieces: everything that has another colour than the ground, or only what has the accent
   * colour. A line between rows is none. `isInside` leaves out what touches the edge of the place, so that the letters in
   * a round are left and not the corners around it. `onlyWhite` finds white letters on a colour that goes from light to
   * dark, which has no most frequent colour.
   */
  pieces(place, { onlyTint = false, onlyWhite = false, isInside = false } = {}) {
    const { left, top, across, down } = this.pixels(place)
    const ground = onlyWhite ? undefined : this.ground(place)
    const differs = (colour) => (onlyWhite ? Math.min(...colour) > 210 : apart(colour, ground) > least)
    const isDrawn = new Uint8Array(across * down)
    const { colours, width } = this
    let [last, isLast] = [-1, 0]
    for (let y = 0; y < down; y += 1) {
      for (let x = 0, at = ((top + y) * width + left) * 3; x < across; x += 1, at += 3) {
        const key = (colours[at] << 16) | (colours[at + 1] << 8) | colours[at + 2]
        if (key !== last) {
          const colour = [colours[at], colours[at + 1], colours[at + 2]]
          ;[last, isLast] = [key, differs(colour) && (!onlyTint || isTint(colour)) ? 1 : 0]
        }
        isDrawn[y * across + x] = isLast
      }
    }
    const found = []
    for (let start = 0; start < isDrawn.length; start += 1) {
      if (isDrawn[start] !== 1) continue
      const piece = { left: across, top: down, right: 0, bottom: 0 }
      const next = [start]
      isDrawn[start] = 2
      while (next.length > 0) {
        const here = next.pop()
        const x = here % across
        const y = (here - x) / across
        if (x < piece.left) piece.left = x
        if (x >= piece.right) piece.right = x + 1
        if (y < piece.top) piece.top = y
        if (y >= piece.bottom) piece.bottom = y + 1
        for (let ny = Math.max(0, y - 1); ny <= Math.min(down - 1, y + 1); ny += 1) {
          for (let nx = Math.max(0, x - 1); nx <= Math.min(across - 1, x + 1); nx += 1) {
            const at = ny * across + nx
            if (isDrawn[at] !== 1) continue
            isDrawn[at] = 2
            next.push(at)
          }
        }
      }
      const isLine = piece.bottom - piece.top <= this.scale && piece.right - piece.left > 20 * this.scale
      // The rim of glass is drawn over two pixels.
      const isAtEdge = piece.left < 2 || piece.top < 2 || piece.right > across - 2 || piece.bottom > down - 2
      if (!isLine && !(isInside && isAtEdge)) found.push(piece)
    }
    return found.map((one) => ({ left: one.left + left, right: one.right + left, top: one.top + top, bottom: one.bottom + top }))
  }

  /** The box of what is drawn. `which` takes the first or the last thing beside others: at least 6 of free room are between two. */
  drawn(place, { which, ...options } = {}) {
    const pieces = this.pieces(place, options).sort((a, b) => a.left - b.left)
    if (pieces.length === 0) throw Error('那裡什麼都沒畫')
    const things = []
    for (const piece of pieces) {
      const last = things.at(-1)
      if (last && (!which || piece.left - last.right < 6 * this.scale)) {
        Object.assign(last, {
          right: Math.max(last.right, piece.right), top: Math.min(last.top, piece.top), bottom: Math.max(last.bottom, piece.bottom),
        })
      } else things.push({ ...piece })
    }
    return this.toPoints(things.at(which === 'last' ? -1 : 0))
  }

  /**
   * The box of the glass around something, as far as it is seen: the smallest thing that is drawn around it, or what fills
   * its frame when that is the glass itself. Inside, glass has nearly the colour of the page, but its rim has not.
   */
  around(place) {
    const region = { x: 0, y: place.y - 130, width: this.width / this.scale, height: place.height + 260 }
    const [edge, here, slack] = [this.pixels(region), this.pixels(place), 1.5 * this.scale]
    const page = this.ground(region)
    const around = this.pieces(region)
      .filter((one) => one.left <= here.left + slack && one.top <= here.top + slack && one.right >= here.right - slack && one.bottom >= here.bottom - slack)
      .filter((one) => one.left > edge.left && one.top > edge.top && one.right < edge.right && one.bottom < edge.bottom)
      .map((one) => this.toPoints(this.withoutLine(one, page)))
      .sort((a, b) => a.width * a.height - b.width * b.height)
    return around.find((one) => isLarger(one, place)) ?? around[0]
  }

  /**
   * The row right below something that lies over the page, as wide as it is: from both sides outward, as far as its colour
   * goes on in one of the pixels above each other. Beside them the shadow is faint, and a letter takes less than 6.
   */
  under({ x, y, width, height }) {
    const below = { x, y: y + height + 10, width, height: 12 }
    const row = this.ground({ ...below, x: x + width, width: 30 })
    const { left, top, right, bottom } = this.pixels(below)
    const isRow = (column) => Array.from({ length: bottom - top }, (_, step) => this.at(column, top + step)).some((one) => apart(one, row) <= least)
    const end = (from, step) => {
      let last = from
      for (let at = from; at >= 0 && at < this.width && Math.abs(at - last) < 6 * this.scale; at += step) if (isRow(at)) last = at
      return last
    }
    return this.toPoints({ left: end(left, -1), top, right: end(right - 1, 1) + 1, bottom })
  }

  isLine(x, y, page) {
    return y >= 0 && this.at(x, y).every((one, index) => one < page[index] - least)
  }

  /** On a light page, iOS draws a thin dark line around glass. It is not a part of the glass: it is not there in the dark. */
  withoutLine(glass, page) {
    const box = { ...glass }
    const middle = Math.round((box.left + box.right) / 2)
    const width = [0, 1, 2, 3].find((step) => !this.isLine(middle, box.top + step, page)) ?? 0
    return { left: box.left + width, top: box.top + width, right: box.right - width, bottom: box.bottom - width }
  }

  /** The colour of what is drawn: the one that is farthest from the ground. */
  colour(place, ground = this.ground(place)) {
    const { left, top, right, bottom } = this.pixels(place)
    const { colours, width } = this
    const [red, green, blue] = ground
    let [best, most] = [ground, 0]
    for (let y = top; y < bottom; y += 1) {
      for (let x = left, at = (y * width + left) * 3; x < right; x += 1, at += 3) {
        const far = Math.max(Math.abs(colours[at] - red), Math.abs(colours[at + 1] - green), Math.abs(colours[at + 2] - blue))
        if (far > most) [best, most] = [[colours[at], colours[at + 1], colours[at + 2]], far]
      }
    }
    return best
  }

  /** How many of a hundred pixels differ from those of another place, both counted from their corner at the top left. */
  unlike(one, other) {
    const [here, there] = [this.pixels(one), this.pixels(other)]
    let count = 0
    for (let y = 0; y < here.down; y += 1) {
      for (let x = 0; x < here.across; x += 1) if (apart(this.at(here.left + x, here.top + y), this.at(there.left + x, there.top + y)) > least) count += 1
    }
    return (count / (here.across * here.down)) * 100
  }

  /** The number of lines of a text: groups of rows of pixels that have something, with at least 2 of free room between them. */
  lines(place) {
    let [count, end] = [0, -Infinity]
    for (const { top, bottom } of this.pieces(place).sort((a, b) => a.top - b.top)) {
      if (top - end >= 2 * this.scale) count += 1
      end = Math.max(end, bottom)
    }
    return count
  }

  /** In the corners of the shape is no page: what is just above and below them has another colour. */
  isSquare({ left, top, right, bottom }) {
    const corners = [[left + 2, top, -1], [right - 3, top, -1], [left + 2, bottom - 1, 1], [right - 3, bottom - 1, 1]]
      .filter(([, y, out]) => y + 3 * out >= 0 && y + 3 * out < this.height)
    return corners.length > 1 && corners.every(([x, y, out]) => apart(this.at(x, y - 2 * out), this.at(x, y + 3 * out)) > 20)
  }

  /**
   * The radius of the corners of a shape that fills the place: from the room that is missing in its corners. That is
   * 1 − π/4 of the square of the radius.
   */
  corner(place) {
    const box = this.pixels(place)
    if (this.isSquare(box)) return 0
    const shape = this.ground(place)
    const outside = this.at(box.left, box.top)
    // Glass has nearly the colour of the page. There its rim ends the corner.
    const isGlass = apart(shape, outside) <= least
    /** How much of a pixel belongs to the page. Glass below a shape shines through it, a step or two of a colour. */
    const share = (x, y, page = outside) => {
      if (!isGlass && apart(this.at(x, y), shape) <= 2) return 0
      const far = apart(this.at(x, y), page)
      return far <= least ? 1 : isGlass ? 0 : Math.max(0, 1 - far / apart(shape, page))
    }
    const middle = { x: Math.round((box.left + box.right) / 2), y: Math.round((box.top + box.bottom) / 2) }
    // The thin line around glass is where the colour changes, so it is measured with the line.
    const line = isGlass ? [0, 1, 2, 3].findLast((step) => step === 0 || this.isLine(middle.x, box.top - step, outside)) : 0
    Object.assign(box, { left: box.left - line, top: box.top - line, right: box.right + line, bottom: box.bottom + line })
    // The frame of an element can be larger than what it draws, and what comes next can reach into it. The rim of glass is its edge.
    const free = (isFree, size) => line > 0 ? 0 : Math.max(0, Array.from({ length: Math.floor(size / 2) }, (_, step) => step).findIndex((step) => !isFree(step)))
    const [height, width] = [box.bottom - box.top, box.right - box.left]
    const [above, below] = [free((step) => share(middle.x, box.top + step) === 1, height), free((step) => share(middle.x, box.bottom - 1 - step) === 1, height)]
    const [before, after] = [free((step) => share(box.left + step, middle.y) === 1, width), free((step) => share(box.right - 1 - step, middle.y) === 1, width)]
    Object.assign(box, { left: box.left + before, top: box.top + above, right: box.right - after, bottom: box.bottom - below })
    if (this.isSquare(box)) return 0
    // The edge of a shape can lie within a pixel, which then has only a part of its colour.
    if (share(middle.x, box.top) > 0) box.top += 1
    if (share(middle.x, box.bottom - 1) > 0) box.bottom -= 1
    if (share(box.left, middle.y) > 0) box.left += 1
    if (share(box.right - 1, middle.y) > 0) box.right -= 1

    const half = Math.floor(Math.min(box.right - box.left, box.bottom - box.top) / 2)
    const corners = [[box.left, box.top, 1, 1], [box.right - 1, box.top, -1, 1], [box.left, box.bottom - 1, 1, -1], [box.right - 1, box.bottom - 1, -1, -1]]
    const missing = corners.map(([x, y, dx, dy]) => {
      // A photo or the shadow of a menu gives the page another colour at every corner.
      const own = this.at(x, y)
      let sum = 0
      for (let row = 0; row < half; row += 1) {
        // A card can end below glass, and then the page has two colours around it.
        const page = !isGlass ? own : x - 2 * dx >= 0 && x - 2 * dx < this.width ? this.at(x - 2 * dx, y + dy * row) : outside
        for (let column = 0; column < half; column += 1) {
          const part = share(x + dx * column, y + dy * row, page)
          if (part === 0) break
          sum += part
        }
      }
      return sum
    }).sort((a, b) => a - b)
    const [, one, other] = missing.map((room) => (Math.sqrt(room / (1 - Math.PI / 4)) - line) / this.scale)
    if (other - one > 1.5) throw Error('四個角不一樣')
    return (one + other) / 2
  }
}
