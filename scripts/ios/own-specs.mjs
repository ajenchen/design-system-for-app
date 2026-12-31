// Measures the components of our own in the recordings and cuts them out of the pictures, for their pages in the Storybook.
// Nothing here is typed: every number comes from the simulator. convert-recordings.mjs runs it.
import { createHash } from 'node:crypto'
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { exampleName, exampleStoryId } from '../../apps/template/src/ios/graph.ts'
import { own, ownFolder } from '../../apps/template/src/ios/own.ts'
import { components } from './definitions.mjs'

const right = (rect) => rect.x + rect.width
const bottom = (rect) => rect.y + rect.height
const toRect = ([x, y, width, height]) => ({ x, y, width, height })
const flat = (node) => [node, ...(node.children ?? []).flatMap(flat)]
const holds = (outer, inner, slack = 2) =>
  inner.x >= outer.x - slack && inner.y >= outer.y - slack &&
  right(inner) <= right(outer) + slack && bottom(inner) <= bottom(outer) + slack
/** How much of `a` lies in `b`, from 0 to 1. */
const share = (a, b) =>
  Math.max(0, Math.min(right(a), right(b)) - Math.max(a.x, b.x)) *
  Math.max(0, Math.min(bottom(a), bottom(b)) - Math.max(a.y, b.y)) / (a.width * a.height)
const isBeside = (a, b) => a.y < bottom(b) - 1 && b.y < bottom(a) - 1

/** What a component of the library is made of, as far as it reports it itself. The rest of what reports itself holds these. */
const pictures = new Set(['Avatar', 'Photo', 'Symbol', 'AttachmentThumbnail', 'Tag', 'Rating', 'Token'])
const buttons = new Set(['Button', 'Switch', 'TextField', 'TextView'])

/** The texts, pictures and buttons of a component, each of them once. */
function partsOf(element, { own: reported, system }, outer) {
  const parts = []
  const add = (kind, rect) => {
    if (rect.width < 1 || rect.height < 1 || !holds(outer, rect)) return
    // The area that a finger hits is around the button that is drawn, and is in the tree as a button as well.
    const others = kind === 'button' ? parts.filter((part) => part.kind === 'button') : []
    if (others.some((part) => share(part.rect, rect) > 0.9)) return
    for (const part of others) if (share(rect, part.rect) > 0.9) parts.splice(parts.indexOf(part), 1)
    if (parts.some((part) => (part.kind === kind || kind !== 'button') && share(rect, part.rect) > 0.5)) return
    parts.push({ kind, rect: { ...rect } })
  }
  const byId = new Map(reported.map((one) => [one.id, one]))
  /** A photo in an avatar is not a second picture. */
  const isInPicture = (one) => {
    for (let up = byId.get(one.facts.parent); up && up !== element; up = byId.get(up.facts.parent)) {
      if (pictures.has(up.facts.name)) return true
    }
    return false
  }
  /** What floats lies over rows, and what is in those is not a part of it. */
  const own = toRect(element.frame)
  const behind = flat(system).filter(({ type }) => type === 'Cell').map(({ frame }) => toRect(frame))
    .filter((cell) => !holds(cell, own) && !holds(own, cell))
  const isBehind = (rect) => behind.some((cell) => holds(cell, rect))
  const inside = reported.filter((one) => one !== element && holds(outer, toRect(one.frame)) && !isInPicture(one) && !isBehind(toRect(one.frame)))
  for (const { facts, frame } of inside) if (pictures.has(facts.name)) add('picture', toRect(frame))
  for (const { facts, frame } of inside) if (facts.name === 'Text') add('text', toRect(frame))

  const drawn = flat(system).map((node) => ({ ...node, rect: toRect(node.frame) }))
    .filter(({ type, rect }) => ['StaticText', 'Text', 'Image'].includes(type) || buttons.has(type) ? holds(outer, rect) && !isBehind(rect) : false)
  // VoiceOver reads some texts together with what stands around them.
  const isAround = (node) => drawn.some((other) => other.rect !== node.rect && other.type !== 'Button' &&
    share(other.rect, node.rect) > 0.9 && other.rect.width * other.rect.height < node.rect.width * node.rect.height * 0.95)
  // The symbol of a button can say that it is as large as the area that a finger hits.
  const isArea = (rect) => drawn.some((other) => other.type === 'Button' && share(other.rect, rect) > 0.9)
  for (const { rect } of drawn.filter(({ type }) => type === 'Image')) if (share(outer, rect) < 0.6 && !isArea(rect)) add('picture', rect)
  for (const node of drawn.filter(({ type }) => type.endsWith('Text'))) if (!isAround(node)) add('text', node.rect)
  // What a row is made of can be one large button.
  const isRow = (rect) => share(outer, rect) > 0.6 || parts.some((part) => part.kind === 'text' && share(part.rect, rect) > 0.9)
  for (const { type, rect } of drawn.filter(({ type }) => buttons.has(type))) {
    if (!isRow(rect)) add(type === 'Button' || type === 'Switch' ? 'button' : 'text', rect)
  }
  return parts
}

/** The row of the list that the component fills: its edges are those of the row. */
function rowAround(rect, { system }) {
  const row = flat(system).filter(({ type }) => type === 'Cell').map(({ frame }) => toRect(frame))
    .filter((cell) => holds(cell, rect, 0.5)).sort((a, b) => a.width * a.height - b.width * b.height)[0]
  return row && rect.width > row.width * 0.6 && row.height < rect.height + 60 ? row : rect
}

/** Merges what overlaps, so that only free room is left between two of them. */
function merge(parts, start, end) {
  const merged = []
  for (const part of [...parts].sort((a, b) => start(a.rect) - start(b.rect))) {
    const last = merged.at(-1)
    if (last && start(part.rect) < last.to - 0.5) {
      last.to = Math.max(last.to, end(part.rect))
      last.parts.push(part)
    } else merged.push({ from: start(part.rect), to: end(part.rect), parts: [part] })
  }
  return merged
}

/** Room that is only what was left, such as after a short title, says nothing about the design. */
const mostRoom = 44
/** Less is the room that a symbol or a font has of its own. */
const least = 1.4

function measure(element, recording) {
  const frame = toRect(element.frame)
  const outer = rowAround(frame, recording)
  const content = element.content && toRect(element.content)
  let parts = partsOf(element, recording, outer)
  if (content && parts.every(({ kind }) => kind === 'text')) parts = [{ kind: 'text', rect: content, isAll: true }]
  if (['Avatar', 'AttachmentThumbnail'].includes(element.facts.name)) parts = parts.filter(({ kind }) => kind === 'button')

  // A button reaches further than its word or its symbol, so that a finger hits it, and a symbol has room of its own around
  // it. The content of the component, or the component in its row, says where the word ends and where the symbol begins.
  const inner = content && Math.abs(content.width - frame.width) > 0.5 ? content : outer === frame ? undefined : frame
  const edges = inner && { left: inner.x, right: right(inner) }
  const shrinkSides = (rect, by) => Object.assign(rect, { x: rect.x + by, width: rect.width - 2 * by })
  for (const { kind, rect } of edges ? parts : []) {
    const over = right(rect) - edges.right
    if (kind === 'button' && over > 0.5 && over < rect.width / 2 - 4) {
      // The others of a row of the same buttons, such as stars, are drawn like the last one.
      const { width } = rect
      for (const other of parts) if (other.kind === 'button' && Math.abs(other.rect.width - width) < 0.5) shrinkSides(other.rect, over)
    }
    const short = rect.x - edges.left
    if (kind === 'picture' && short > 0.5 && short < 4) shrinkSides(rect, -short)
  }

  const gaps = element.facts.tokens.filter(({ property }) => property === 'spacing').map(({ length }) => length)
  /** A pixel is a third of a point. */
  const nice = (length) => (Math.abs(Math.round(length) - length) < 0.35 ? Math.round(length) : Math.round(length * 10) / 10)
  /** A symbol has a little room of its own around it, so what is meant is the number in the code. */
  const gap = (length) => gaps.find((one) => Math.abs(one - length) < 1) ?? nice(length)

  const across = (line, reachFrom) => {
    const columns = merge(line, (rect) => rect.x, right)
    if (columns.length === 0) return []
    const highest = ({ parts: list }) => Math.min(...list.map(({ rect }) => reachFrom(rect)))
    const span = [Math.min(...line.map(({ rect }) => rect.y)) - outer.y, Math.max(...line.map(({ rect }) => bottom(rect))) - outer.y]
    const list = []
    const add = (from, to, reach, more) => list.push({ from: from - outer.x, to: to - outer.x, length: nice(to - from), reach, span, ...more })
    const first = edges && Math.abs(edges.left - columns[0].from) < 4 ? edges.left : columns[0].from
    const last = columns.at(-1)
    add(outer.x, first, highest(columns[0]))
    columns.forEach((column, index) => {
      const [only] = column.parts
      if (column.parts.length === 1 && only.kind === 'picture' && only.rect.width < outer.width - 1) add(column.from, column.to, highest(column), { isSize: true })
      const next = columns[index + 1]
      if (next) add(column.to, next.from, Math.max(highest(column), highest(next)), { length: gap(next.from - column.to) })
    })
    const end = edges && Math.abs(edges.right - last.to) < 8 ? edges.right : last.to
    if (last.parts.some(({ kind, isAll }) => kind !== 'text' || isAll) || end !== last.to) add(end, right(outer), highest(last))
    return list.filter(({ from, to, isSize }) => to - from > least && (isSize || to - from <= mostRoom))
  }

  const texts = parts.filter(({ kind }) => kind === 'text').sort((a, b) => a.rect.y - b.rect.y)
  const others = parts.filter(({ kind }) => kind !== 'text').sort((a, b) => a.rect.y - b.rect.y)
  const start = texts[0] && (!others[0] || isBeside(texts[0].rect, others[0].rect)) ? texts[0] : others[0]
  const topLine = parts.filter(({ rect }) => start && isBeside(rect, start.rect))
  const end = texts.at(-1)
  const bottomLine = end ? parts.filter((part) => isBeside(part.rect, end.rect)) : []

  // Beside the texts a picture does not say where a line begins, and a button is as high as a finger needs it.
  const stacked = parts.filter((part) => part.kind === 'text' ||
    (part.kind === 'picture' && !texts.some(({ rect }) => isBeside(part.rect, rect))))
  const lines = merge(stacked, (rect) => rect.y, bottom)
  const solid = parts.some(({ kind }) => kind !== 'button') ? parts.filter(({ kind }) => kind !== 'button') : parts
  const down = []
  if (solid.length > 0) {
    const ends = [Math.min(...solid.map(({ rect }) => rect.y)), Math.max(...solid.map(({ rect }) => bottom(rect)))]
    const add = (from, to, list) => down.push({
      from: from - outer.y, to: to - outer.y, length: nice(to - from),
      reach: Math.min(...parts.filter(({ rect }) => rect.y < to + 1 && bottom(rect) > from - 1).map(({ rect }) => rect.x)) - outer.x,
      span: [Math.min(...list.map(({ rect }) => rect.x)) - outer.x, Math.max(...list.map(({ rect }) => right(rect))) - outer.x],
    })
    add(outer.y, ends[0], solid.filter(({ rect }) => rect.y - ends[0] < 1))
    lines.slice(1).forEach((line, index) => add(lines[index].to, line.from, [...lines[index].parts, ...line.parts]))
    add(ends[1], bottom(outer), solid.filter(({ rect }) => ends[1] - bottom(rect) < 1))
  }
  const top = across(topLine, (rect) => rect.y - outer.y)
  const isSame = bottomLine.some((part) => topLine.includes(part))
  const below = isSame ? [] : across(bottomLine, (rect) => bottom(outer) - bottom(rect))
  const lineCount = merge(texts, (rect) => rect.y, bottom)
    .reduce((sum, { from, to }) => sum + Math.max(1, Math.round((to - from) / 20.5)), 0)
  return {
    outer, parts, lineCount, top, bottom: below,
    left: down.filter(({ from, to }) => to - from > least && to - from <= mostRoom),
    radius: element.facts.tokens.find(({ property }) => property === 'cornerRadius')?.length,
  }
}

const hex = ([red, green, blue, opacity]) => {
  const part = (value) => Math.round(Math.min(1, Math.max(0, value)) * 255).toString(16).padStart(2, '0')
  return `#${part(red)}${part(green)}${part(blue)}${opacity > 0.998 ? '' : ` ${Math.round(opacity * 100)}%`}`
}
const css = ([red, green, blue, opacity]) => `color(srgb ${red} ${green} ${blue} / ${opacity})`
const words = { font: '字', foreground: '顏色', background: '底色', cornerRadius: '圓角', spacing: '間距', size: '大小' }
const weights = { 400: '一般', 500: '中等', 600: '半粗', 700: '粗' }

/** Every font, colour and number that the drawn components say they use, once. What other components are in them have pages of their own. */
function usedIn(elements, recording, dark) {
  const night = new Map(dark.own.flatMap(({ facts }) => facts.tokens).filter(({ color }) => color).map(({ name, color }) => [name, color]))
  const used = new Map()
  for (const element of elements) {
    const outer = toRect(element.frame)
    for (const { facts } of [element, ...recording.own.filter((one) => one !== element &&
      ['Text', 'Symbol'].includes(one.facts.name) && holds(outer, toRect(one.frame)))]) {
      for (const { name, property, color, length, fontSize, lineHeight, fontWeight } of facts.tokens) {
        const isNative = /^(Font|Color\(\.)/.test(name)
        const key = property + name
        if (used.has(key)) continue
        used.set(key, {
          what: facts.name === 'Symbol' ? `圖示的${words[property]}` : words[property], name, isNative,
          value: color ? hex(color) : fontSize ? `${fontSize}，行高 ${Math.round(lineHeight)}，${weights[fontWeight] ?? fontWeight}` : String(Math.round(length * 10) / 10),
          ...(color ? { light: css(color), dark: css(night.get(name) ?? color) } : {}),
        })
      }
    }
  }
  return [...used.values()]
}

export async function convertOwn({ source, target, encode, converted }) {
  const folder = join(target, ownFolder)
  mkdirSync(folder, { recursive: true })
  const read = (name, screen) => JSON.parse(readFileSync(join(source, name, `${screen}.json`), 'utf8'))
  /** Cuts something out of the picture of a screen. `rect` is in points, `width` is how wide the result may be at most. */
  const cut = async (name, screen, rect, { screen: [, , screenWidth] }, most) => {
    const png = readFileSync(join(source, name, `${screen}.png`))
    const ratio = Math.round(png.readUInt32BE(16) / screenWidth)
    const [x, y, width, height] = [rect.x, rect.y, rect.width, rect.height].map((number) => Math.round(number * ratio))
    const picture = await encode(png, { x, y, width, height, scale: Math.min(1, most / width) })
    const file = createHash('sha256').update(picture).digest('hex').slice(0, 12) + '.webp'
    writeFileSync(join(folder, file), picture)
    return file
  }
  const all = {}
  for (const { component: name, drawn } of own.flatMap((group) => group.components)) {
    const component = components.find((one) => one.component === name)
    const has = (example, device) => converted[exampleStoryId(name, example.id, device)]
    const spec = { figures: [], used: [] }
    all[name] = spec
    for (const { shows, in: examples, most = 3 } of drawn) {
      const kinds = new Set()
      for (const id of examples) {
        const example = component.examples.find((one) => one.id === id)
        if (!example) throw Error(`own.ts: ${name} has no example ${id}`)
        if (!has(example)) continue
        const recorded = exampleName(name, id)
        const recording = read(recorded, 'standard')
        const screen = toRect(recording.screen)
        const shown = []
        const elements = recording.own
          .filter(({ facts, frame }) => facts.name === shows && holds(screen, toRect(frame), 0))
          .sort((a, b) => a.frame[1] - b.frame[1] || a.frame[0] - b.frame[0])
        for (const element of elements) {
          const { outer, parts, lineCount, ...measures } = measure(element, recording)
          // One of each kind is enough: as many lines, pictures and buttons.
          const kind = JSON.stringify([
            lineCount, parts.map(({ kind, rect }) => (kind === 'picture' ? Math.round(rect.width) : kind)).sort(),
            parts.length === 0 && [Math.round(outer.height), element.facts.tokens.find(({ property }) => property === 'cornerRadius')?.name],
          ])
          if (kinds.has(kind) || kinds.size === most) continue
          kinds.add(kind)
          shown.push(element)
          const room = 8
          const around = [
            Math.min(room, outer.x), Math.min(room, outer.y),
            Math.min(room, right(screen) - right(outer)), Math.min(room, bottom(screen) - bottom(outer)),
          ]
          const rect = {
            x: outer.x - around[0], y: outer.y - around[1],
            width: outer.width + around[0] + around[2], height: outer.height + around[1] + around[3],
          }
          spec.figures.push({
            story: exampleStoryId(name, id),
            title: lineCount > 0 ? `${example.title}，${lineCount} 行` : example.title,
            picture: await cut(recorded, 'standard', rect, recording, 1200),
            width: outer.width, height: outer.height, around, ...measures,
          })
        }
        for (const one of usedIn(shown, recording, read(recorded, 'dark'))) {
          if (!spec.used.some((other) => other.name === one.name && other.what === one.what)) spec.used.push(one)
        }
      }
    }
  }
  writeFileSync(join(folder, 'specs.json'), JSON.stringify(all))
  return all
}
