// Reads `<Name>.measures.json` beside the specifications and measures what they name in the recordings: a thing that iOS
// draws, and the same of ours. How to write one: docs/ios-component.md「measures.json」.
import { existsSync } from 'node:fs'
import { join } from 'node:path'
import { isDeepStrictEqual } from 'node:util'
import { devices, faultSet, layoutSet } from '../../apps/template/src/ios/graph.ts'
import { bottom, flat, holds, right, toRect } from './boxes.mjs'
import { codeOf } from './definitions.mjs'
import { keeper } from './kept.mjs'
import { apart, hex, isLarger, Picture } from './pixels.mjs'
import { besideComponents, readJson } from './project.mjs'

const ending = '.measures.json'
/** Two pixels. A colour can be a step or two off, because what lies under glass is a little different. */
const most = 0.7
/** The same two pixels in percent of a page. */
const mostOfShare = 0.1
const mostOfColour = 3


/** What can be measured from one end to the other. An inset goes from the outer to the inner. */
const between = {
  'gap-x': (a, b) => b.x - right(a),
  'gap-y': (a, b) => b.y - bottom(a),
  'inset-left': (a, b) => b.x - a.x,
  'inset-right': (a, b) => right(a) - right(b),
  'inset-top': (a, b) => b.y - a.y,
  'inset-bottom': (a, b) => bottom(a) - bottom(b),
  'middle-x': (a, b) => b.x + b.width / 2 - a.x - a.width / 2,
  'middle-y': (a, b) => b.y + b.height / 2 - a.y - a.height / 2,
  // In percent of the height, for what iOS moves with the size of the page.
  'share-top': (a, b) => ((b.y - a.y) / a.height) * 100,
}
const ofOne = {
  width: ({ width }) => width,
  height: ({ height }) => height,
  lines: (place, picture) => picture().lines(place),
  corner: (place, picture) => picture().corner(place),
}
/** The colour of what is drawn, and of what it is drawn on. */
const colours = {
  colour: (place, picture) => hex(picture().colour(place)),
  ground: (place, picture) => hex(picture().ground(place)),
  'colour-top': (place, picture) => hex(picture().colourAt(place, 0.1)),
  'colour-bottom': (place, picture) => hex(picture().colourAt(place, 0.9)),
  // Right above it. What iOS calls the frame of a button can end inside its glass.
  'colour-around': (place, picture) => hex(picture().colourAt(place, -0.08)),
}
const kinds = { ...between, ...ofOne, ...colours }
/** Whether it says how far one thing is from another. */
export const isDistance = ({ what }) => what in between
export const isColour = ({ what }) => what in colours

// ── What is written ────────────────────────────────────────────────────────────────────────────────────────────────────

const only = (what, object, known) => {
  const more = Object.keys(object ?? {}).filter((key) => !known.includes(key))
  if (more.length > 0) throw Error(`${what}：不認得 ${more.join('、')}`)
}

function check(measure) {
  const { id, pair, what, at, ios, ours, except = {} } = measure
  only('量法', measure, ['id', 'pair', 'what', 'at', 'ios', 'ours', 'except'])
  if (!/^[a-z0-9]+(-[a-z0-9]+)*$/.test(id ?? '')) throw Error('id 要是小寫英文、數字和「-」')
  if (!pair) throw Error('沒寫 pair：從什麼到什麼')
  if (!(what in kinds)) throw Error(`what 只能是 ${Object.keys(kinds).join('、')}`)
  if (at && (!Array.isArray(at) || at.length === 0)) throw Error('at 是一串畫面，例如 ["standard", "largest"]')
  for (const [device, why] of Object.entries(except)) if (!(device in devices) || !why) throw Error(`except：${device} 不是一種裝置，或沒寫為什麼`)
  for (const [name, side] of Object.entries({ ios, ours })) {
    if (!side) throw Error(`沒寫 ${name}`)
    only(name, side, ['example', 'screen', 'from', 'to'])
    if (!side.example || !side.from) throw Error(`${name} 要有 example 和 from`)
    if (Boolean(side.to) !== what in between) throw Error(`${name}：${what} ${what in between ? '要有 to' : '只要 from'}`)
  }
  // iOS is always the same as iOS.
  const isOfIOS = [faultSet, layoutSet].some((set) => ours.example.startsWith(`${set.toLowerCase()}-`))
  if (isOfIOS || isDeepStrictEqual(ios, ours)) throw Error('ours 量的也是 iOS，不是我們的')
}

/** All that is written. A wrong one has `fault` instead of being left out. */
export function readMeasures() {
  const known = new Map()
  return besideComponents(ending).flatMap(([component, file]) => {
    const { measures, ...more } = readJson(file)
    if (!Array.isArray(measures) || Object.keys(more).length > 0) throw Error(`${file} 要是 { "measures": [ … ] }`)
    return measures.map((measure) => {
      const result = { component, ...measure }
      try {
        check(measure)
        if (known.has(measure.id)) throw Error(`${known.get(measure.id)} 也有這個 id`)
        known.set(measure.id, component)
      } catch (error) {
        result.fault = error.message
      }
      return result
    })
  })
}

// ── What is on a screen ────────────────────────────────────────────────────────────────────────────────────────────────

/** What another process draws, as the sheet to share, says where it is in its own window: that begins at 0, 0. */
function inPlace(node, [x, y] = [0, 0]) {
  const frame = [node.frame[0] + x, node.frame[1] + y, node.frame[2], node.frame[3]]
  const isRemote = (child) => (node.frame[0] !== 0 || node.frame[1] !== 0) && String(child.frame) === String([0, 0, ...node.frame.slice(2)])
  return { ...node, frame, children: node.children?.map((child) => inPlace(child, isRemote(child) ? frame : [x, y])) }
}
/** XCUITest gives the app of an open iPhone Duo with its width as its height. The screen of a recording is right. */
const upright = (app, screen) =>
  app.type === 'Application' && String(app.frame) === String([0, 0, screen[3], screen[2]]) ? { ...app, frame: screen } : app
/** A column of a wheel has no label, only a value. */
const isNamed = (name) => {
  const [start, end] = name.split('…')
  return ({ label, identifier, value }) => end === undefined
    ? label === name || identifier === name || (!label && !identifier && value === name)
    : [label, identifier].some((one) => one?.startsWith(start) && one.endsWith(end))
}
const says = ({ type, name, label, identifier, frame }) =>
  `${type ?? name}(${label || identifier || ''}) 在 ${frame.map((one) => Math.round(one * 10) / 10).join(', ')}`

/** Only the innermost of what lies in each other, and the same place once. */
function inner(nodes) {
  const places = new Map()
  for (const node of nodes) if (!nodes.some((other) => other !== node && flat(node).includes(other))) places.set(String(node.frame), node)
  return [...places.values()]
}

/**
 * The element that `end` names, and where it is.
 *
 * `到期前收到提醒` is the text that says this, `…` in it stands for the rest. `Button(關閉)` has a type and its label or
 * identifier; for `Cell(投影機)`, that has none, it is the smallest that holds something with that name. `Tag(可借用)` is a
 * component of ours. `Cell(投影機) > Image` is the picture in that cell. Exactly one has to fit.
 */
function find(end, screen) {
  let scope = { children: [screen.system] }
  let found
  for (const step of end.split(' > ')) {
    const [, type, name] = /^([A-Z]\w*)\((.+)\)$/.exec(step) ?? []
    const inside = (scope.children ?? []).flatMap(flat)
    const wantedType = type ?? (inside.some((one) => one.type === step) ? step : 'Text')
    const wantedName = name ?? (wantedType === step ? undefined : step)
    const ofType = inside.filter((one) => one.type === wantedType && one.frame[2] > 0 && one.frame[3] > 0)
    let fitting = wantedName ? inner(ofType.filter(isNamed(wantedName))) : inner(ofType)
    if (fitting.length === 0 && wantedName) {
      fitting = inner(ofType.filter((one) => flat(one).some((other) => other !== one && isNamed(wantedName)(other))))
    }
    if (fitting.length === 0) {
      fitting = screen.own.filter(({ facts, frame }) => facts.name === wantedType && (!wantedName || isNamed(wantedName)(facts)) && isIn(scope, frame))
        .map(({ facts, frame }) => ({ name: facts.name, label: facts.label, frame, isOurs: true }))
    }
    if (fitting.length !== 1) {
      const others = fitting.length > 0 ? fitting : ofType
      const list = others.slice(0, 6).map((one) => `\n      ${says(one)}`).join('')
      throw Error(`「${step}」${fitting.length === 0 ? '找不到' : `有 ${fitting.length} 個`}${list && `${fitting.length === 0 ? `，有的 ${wantedType}` : ''}：${list}`}`)
    }
    ;[found] = fitting
    scope = found
  }
  return found
}

/** What we draw ourselves is not in the tree of iOS, so its place says in which cell it is. */
function isIn({ frame }, [x, y, width, height]) {
  return !frame || (x + width / 2 >= frame[0] && x + width / 2 <= frame[0] + frame[2] && y + height / 2 >= frame[1] && y + height / 2 <= frame[1] + frame[3])
}

const ancestors = (tree, node) =>
  tree === node ? [] : (tree.children ?? []).flatMap((one) => (one === node || flat(one).includes(node) ? [tree, ...ancestors(one, node)] : []))

/**
 * The glass around a control: the frame that iOS gives it, which is an element without a name and a little larger than the
 * control, or what is drawn around it. A bar over the whole width is none.
 */
function glassAround({ node, place }, screen, picture) {
  const named = ancestors(screen.system, node).filter(({ type }) => type === 'Other').map(({ frame }) => toRect(frame))
    .findLast((one) => isLarger(one, place) && one.height - place.height <= 34 && one.width < screen.screen[2])
  const glass = named ?? picture().around(place)
  if (!glass) throw Error('外面沒有一圈玻璃')
  return glass
}

/**
 * The place of an end. Before an element, `ink:` is the box of what is drawn in it and `tint:` only of what has the accent
 * colour; `first` and `last` before them take the first or last thing in a row. `inside:` is what lies in a shape,
 * `white:` what is white in one whose colour goes from light to dark, `around:` the glass that iOS draws around it, and
 * `under:` the row right below it, for what lies over the page: then XCUITest gives nothing of the page.
 */
function locate(end, screen, picture) {
  const [, which, how, rest] = /^(?:(first|last) )?(ink|tint|inside|white|around|under): (.+)$/.exec(end) ?? []
  if (!how) {
    const node = find(end, screen)
    return { node, place: toRect(node.frame) }
  }
  const { node, place } = locate(rest, screen, picture)
  // The corners of the card and the lines between rows lie in the frame of a cell as well.
  const isInside = how === 'inside' || how === 'white' || rest.startsWith('Cell(')
  try {
    if (how === 'under') return { node, place: picture().under(place) }
    return { node, place: how === 'around' ? glassAround({ node, place }, screen, picture) : picture().drawn(place, { which, onlyTint: how === 'tint', onlyWhite: how === 'white', isInside }) }
  } catch (error) {
    throw Error(`「${end}」${error.message}`)
  }
}

// ── What iOS draws ─────────────────────────────────────────────────────────────────────────────────────────────────────


/** A native control in a component of ours is no longer only iOS. */
function refuseOurs(node, screen) {
  const around = node.isOurs ? node : screen.own.map(({ facts, frame }) => ({ ...facts, frame })).find((one) => holds(toRect(one.frame), toRect(node.frame)))
  if (around) throw Error(`${says(node)} 不是 iOS 自己畫的，在我們的 ${around.name}${around.label ? `（${around.label}）` : ''} 裡面`)
}

const numbers = [
  /\bspacing:\s*-?[\d.]*\d/, /\.(padding|frame|offset|listRowInsets|contentMargins|safeAreaPadding|lineSpacing|kerning)\([^)]*\d/,
  /cornerRadius:?\s*\(?\d/, /\bRowMetrics\b|\bPageMargins\b|\.pageMargins\(|\.columnMargins\(|\.rowHead\(|\bRowStack\b/,
]

/** The numbers of ours in the code of an example that has to show iOS alone. */
const ownNumbers = (example) => codeOf(example).split('\n')
  .filter((line) => numbers.some((one) => one.test(line.replace(/\/\/.*/, '')))).map((line) => line.trim())

// ── Measuring ──────────────────────────────────────────────────────────────────────────────────────────────────────────

const partsOf = (colour) => [1, 3, 5].map((start) => parseInt(colour.slice(start, start + 2), 16))

/** Whether it is as in iOS everywhere, or somebody has to change or record something first. */
const stateOf = ({ faults, missing }) => (faults.length > 0 ? 'different' : missing.length > 0 ? 'waiting' : 'same')

const ask = keeper(import.meta.url)

/** @param source The folder of the recordings. */
export function measureAll(measures, source) {
  const pages = new Map()
  /** What is on a screen, and its picture, which is only read when a measure needs it. */
  const read = (path) => {
    if (!pages.has(path)) {
      const { system, ...screen } = readJson(path)
      let picture
      const show = () => (picture ??= new Picture(path.replace(/json$/, 'png'), screen.screen[2]))
      pages.set(path, [{ own: [], ...screen, system: system && inPlace(upright(system, screen.screen)) }, show])
    }
    return pages.get(path)
  }
  /** How long it is, or `undefined` when nobody recorded that screen yet. */
  const measureOne = ({ example, screen, from, to }, what, device, at, isIOS) => {
    const name = !screen ? at : at === 'standard' ? screen : `${screen}-${at}`
    const path = join(source, example + devices[device].suffix, `${name}.json`)
    if (!existsSync(path)) return undefined
    return ask(path, [from, to, what, isIOS], () => {
      const [shown, picture] = read(path)
      const ends = [from, to].filter(Boolean).map((end) => locate(end, shown, picture))
      if (isIOS) for (const { node } of ends) refuseOurs(node, shown)
      const places = ends.map(({ place }) => place)
      const result = what in between ? between[what](...places) : kinds[what](...places, picture)
      return typeof result === 'number' ? Math.round(result * 100) / 100 : result
    })
  }
  return measures.map(measureThis).map((one) => ({ ...one, state: stateOf(one) }))

  function measureThis(measure) {
    const { ios, ours, what, at = ['standard'], except = {}, fault } = measure
    const result = { ...measure, results: [], faults: fault ? [fault] : [], missing: [] }
    if (fault) return result
    try {
      const lines = ownNumbers(ios.example)
      if (lines.length > 0) result.faults.push(`${ios.example} 不是只有 iOS，裡面有我們的數字：${lines.slice(0, 3).join('　')}`)
    } catch (error) {
      result.faults.push(error.message)
    }
    const recorded = ({ example }) => Object.keys(devices).filter((device) => existsSync(join(source, example + devices[device].suffix)))
    const [there, here] = [recorded(ios), recorded(ours)]
    const both = here.filter((device) => there.includes(device) && !except[device])
    if (both.length === 0) result.missing.push(there.length === 0 ? ios.example : here.length === 0 ? ours.example : `${ios.example} 和 ${ours.example} 沒有錄在同一種裝置上`)
    for (const device of both) for (const look of at) {
      const place = `${devices[device].title}${look === 'standard' ? '' : `，${{ largest: '最大字級', dark: '深色模式' }[look] ?? look}`}`
      try {
        const [theirs, own] = [measureOne(ios, what, device, look, true), measureOne(ours, what, device, look, false)]
        if (theirs === undefined || own === undefined) {
          result.missing.push(`${(theirs === undefined ? ios : ours).example}${devices[device].suffix}/${look}`)
          continue
        }
        const isColour = what in colours
        const difference = isColour ? apart(...[theirs, own].map(partsOf)) : Math.round(Math.abs(own - theirs) * 100) / 100
        const isShare = what === 'share-top'
        const isSame = difference <= (isColour ? mostOfColour : isShare ? mostOfShare : what === 'lines' ? 0 : most)
        const [shown, shownOfOurs] = isShare ? [theirs, own].map((one) => `${Math.round(one * 10) / 10}%`) : [theirs, own]
        result.results.push({ place, ios: shown, ours: shownOfOurs, isSame })
        if (!isSame) result.faults.push(`${place}：iOS ${shown}，我們 ${shownOfOurs}，差 ${difference}`)
      } catch (error) {
        result.faults.push(`${place}：${error.message}`)
      }
    }
    return result
  }
}
