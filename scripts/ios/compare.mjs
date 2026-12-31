#!/usr/bin/env node
// What a change did to the screens: every distance, size and picture that differs between two recordings of the same
// examples, with its value before and after. Whoever changes a distance, a size or a limit runs it over all states of
// the component and says why each difference is right. What is the same is not named.
//
//   node scripts/ios/compare.mjs <before> <after> [component or recording …]
//   node scripts/ios/compare.mjs --selftest                 checks that it names what moved, and only that
//
// `before` and `after` are folders with recordings, such as build/previous and build/recordings. What only moved along
// with something above it keeps its distances and is not named either. At the end it says which states of these
// components nobody has recorded: about those the comparison knows nothing.
import assert from 'node:assert/strict'
import { existsSync, readFileSync, readdirSync } from 'node:fs'
import { basename, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { recordings } from './definitions.mjs'
import { Picture, apart } from './pixels.mjs'
import { missingStates } from './states.mjs'

/** Less than a pixel and a half is the rounding of two places. */
const least = 0.6
/** Less is noise of the picture. */
const leastColour = 8

/** The lower edge of the bar above a list. */
const edge = '標題列的下緣'
const kinds = new Set([
  'NavigationBar', 'Toolbar', 'TabBar', 'Cell', 'Button', 'Toggle', 'TextField', 'SecureField', 'SearchField', 'TextEditor',
  'SegmentedControl', 'DatePicker', 'Stepper', 'Picker', 'Slider', 'ProgressView', 'Text', 'Image', 'Link', 'PageControl',
])

const box = ([x, y, width, height]) => ({ x, y, width, height, right: x + width, bottom: y + height })
const isSame = (a, b) => ['x', 'y', 'width', 'height'].every((side) => Math.abs(a[side] - b[side]) < least)
const holds = (a, b) => a.x <= b.x + 1 && a.y <= b.y + 1 && a.right >= b.right - 1 && a.bottom >= b.bottom - 1
const size = ({ width, height }) => width * height
const round = (number) => Math.round(number * 10) / 10 || 0

const flat = (node) => [node, ...(node.children ?? []).flatMap(flat)]

/** Everything on a screen, each once: by its kind, its words and the how manieth it is. */
function elementsOf({ system, own = [], screen }) {
  const found = []
  const page = box(screen)
  const keyboard = flat(system).find(({ type, frame }) => type === 'Keyboard' && frame[3] > 0)
  const add = (type, label, frame, inside = {}) => {
    const place = box(frame)
    const isSeen = place.width > 0 && (place.height > 0 || type === edge) && place.right > page.x && place.x < page.right && place.bottom > page.y - 1 && place.y < page.bottom
    // What the keyboard offers changes from word to word.
    if (!isSeen || (keyboard && type !== 'Keyboard' && place.y >= keyboard.frame[1] - 60 && place.bottom > keyboard.frame[1] - 1)) return
    // A row and what fills it are one thing.
    if (found.some((other) => (other.type === 'Cell' || (other.type === type && other.label === label)) && isSame(other, place))) return
    found.push({ type, label, ...place, ...inside })
  }
  const visit = (node, inside) => {
    const { type, frame, children = [] } = node
    // A row is called what stands first in it.
    const label = node.label || (type === 'Cell' && flat(node).find((one) => one.label && !/捲軸/.test(one.label))?.label) || ''
    // How a list lies below a bar shows at its scroll bar.
    if (/^垂直捲軸/.test(label) && inside.list) add(edge, '', [inside.list[0], frame[1], inside.list[2], 0])
    if (kinds.has(type) || type === 'Keyboard') add(type, label, frame, inside)
    if (type === 'Keyboard') return
    const next = { ...inside }
    if (type === 'Cell') next.row = label
    if (type === 'List' || type === 'ScrollView') {
      next.list = frame
      const bar = children.find((one) => /^垂直捲軸/.test(one.label ?? ''))
      if (bar) next.scrolled = bar.value ?? ''
    }
    for (const child of children) visit(child, next)
  }
  visit(system, {})
  const named = [...found]
  const isNamed = ({ facts, frame }) => facts.label && named.some((other) => other.label.includes(facts.label) && holds(other, box(frame)))
  const placed = own.filter(({ frame }) => frame)
  const texts = placed.filter(({ facts }) => facts.name === 'Text' && facts.label)
  // iOS does not name what a sheet or a menu covers.
  const isCovered = texts.filter((one) => !isNamed(one)).length > texts.length / 4
  for (const one of placed.filter((one) => !isCovered || isNamed(one))) {
    const row = named.find((other) => other.type === 'Cell' && holds(other, box(one.frame)))
    add(one.facts.name, one.facts.label ?? '', one.frame, row ? { row: row.label, scrolled: row.scrolled } : {})
  }
  const counts = new Map()
  // Which comes first in the recording is chance.
  for (const one of found.sort((a, b) => a.y - b.y || a.x - b.x)) {
    const name = `${one.type}「${one.label || (one.row ?? '')}」`
    counts.set(name, (counts.get(name) ?? 0) + 1)
    one.id = `${name}${counts.get(name)}`
  }
  return new Map(found.map((one) => [one.id, one]))
}

/** Their frame is that of the page. */
const pages = new Set(['Toolbar', 'Sheet', 'NavigationBar', 'TabBar'])

/** How far something is from what is above it, before it and around it. */
function neighbours(one, all) {
  const others = all.filter((other) => other !== one && !holds(one, other))
  const around = one.height === 0 ? undefined
    : others.filter((other) => holds(other, one) && !pages.has(other.type)).sort((a, b) => size(a) - size(b))[0]
  const beside = others.filter((other) => !holds(other, one) && (!around || holds(around, other)))
  const near = (gap, isNextTo) => beside.filter((other) => isNextTo(other) && gap(other) > -4).sort((a, b) => gap(a) - gap(b))[0]
  const above = near((other) => one.y - other.bottom, (other) => other.x < one.right && other.right > one.x)
  const before = near((other) => one.x - other.right, (other) => other.y < one.bottom && other.bottom > one.y)
  return { above, before, around }
}
const distances = {
  above: { 上下: (one, other) => one.y - other.bottom },
  before: { 左右: (one, other) => one.x - other.right },
  around: { 離左緣: (one, other) => one.x - other.x, 離上緣: (one, other) => one.y - other.y, 離下緣: (one, other) => other.bottom - one.bottom },
}

const says = ({ type, label }) => `${type}${label ? `「${label.slice(0, 14)}」` : ''}`

/** What scrolls has no fixed distance to what stands, unless nobody has scrolled. */
const canBeMeasured = (one, other) => one.scrolled === other.scrolled || [one, other].every(({ scrolled }) => !scrolled || parseInt(scrolled, 10) === 0)

/** The differences between two recordings of one screen: `{ what, text, was, is, count }`. */
function differences(before, after) {
  const [old, now] = [elementsOf(before), elementsOf(after)]
  const found = new Map()
  const add = (what, types, line) => {
    const key = [what, types, line.was, line.is].join()
    found.set(key, { ...line, what, key, count: (found.get(key)?.count ?? 0) + 1 })
  }
  for (const [id, one] of now) {
    const earlier = old.get(id)
    if (!earlier) { add('多了', one.type, { text: says(one), was: '', is: '' }); continue }
    if (Math.abs(one.width - earlier.width) >= least || Math.abs(one.height - earlier.height) >= least) {
      const [was, is] = [earlier, one].map(({ width, height }) => `${round(width)}×${round(height)}`)
      add('大小', one.type, { text: says(one), was, is })
    }
    const pairs = [neighbours(one, [...now.values()]), neighbours(earlier, [...old.values()])]
    for (const [side, measures] of Object.entries(distances)) {
      const others = new Set(pairs.map((pair) => pair[side]?.id).filter((other) => other && old.has(other) && now.has(other)))
      for (const other of others) {
        for (const [what, measure] of Object.entries(measures)) {
          if (!canBeMeasured(one, now.get(other)) || !canBeMeasured(earlier, old.get(other))) continue
          const [was, is] = [measure(earlier, old.get(other)), measure(one, now.get(other))]
          if (Math.abs(was - is) < least) continue
          add(what, `${now.get(other).type} ${one.type}`, { text: `${says(now.get(other))} 到 ${says(one)}`, was: round(was), is: round(is) })
        }
      }
    }
  }
  for (const [id, one] of old) if (!now.has(id)) add('不見了', one.type, { text: says(one), was: '', is: '' })
  // The far side of something that only became higher or wider is no second difference.
  const all = [...found.values()].sort((a, b) => b.count - a.count)
  return all.filter((one) => one.what !== '離下緣' || !all.some((other) => other.what === '離上緣' && other.text === one.text))
}

/** The part of the picture that differs, in points. */
function differingPart(before, after, width) {
  const [old, now] = [new Picture(before, width), new Picture(after, width)]
  if (old.width !== now.width || old.height !== now.height) return { x: 0, y: 0, width, height: now.height / now.scale }
  const part = { left: Infinity, top: Infinity, right: -1, bottom: -1 }
  const [was, is] = [old.colours, now.colours]
  for (let at = 0; at < is.length; at += 3) {
    if (is[at] === was[at] && is[at + 1] === was[at + 1] && is[at + 2] === was[at + 2]) continue
    if (apart([...is.subarray(at, at + 3)], [...was.subarray(at, at + 3)]) <= leastColour) continue
    const [x, y] = [(at / 3) % now.width, Math.floor(at / 3 / now.width)]
    Object.assign(part, { left: Math.min(part.left, x), top: Math.min(part.top, y), right: Math.max(part.right, x + 1), bottom: Math.max(part.bottom, y + 1) })
  }
  return part.right < 0 ? undefined : now.toPoints(part)
}

function compareScreen(before, after, state) {
  const [old, now] = [before, after].map((folder) => JSON.parse(readFileSync(join(folder, `${state}.json`), 'utf8')))
  if (!old.system || !now.system) return []
  const found = differences(old, now)
  const [oldPicture, picture] = [before, after].map((folder) => join(folder, `${state}.png`))
  if (found.length > 0 || !existsSync(oldPicture) || !existsSync(picture) || readFileSync(oldPicture).equals(readFileSync(picture))) return found
  const part = differingPart(oldPicture, picture, now.screen[2])
  // A cursor blinks.
  if (!part || (part.width < 4 && part.height < 60)) return []
  const place = { ...part, right: part.x + part.width, bottom: part.y + part.height }
  const [around] = [...elementsOf(now).values()].filter((one) => holds(one, place)).sort((a, b) => size(a) - size(b))
  const where = [part.x, part.y, part.width, part.height].map(round).join(' ')
  return [{ what: '圖', key: `圖 ${around?.type}`, text: `每個位置都一樣，${around ? `${says(around)} 裡面` : '頁面上'}的顏色或圖不一樣（${where}）`, was: '', is: '', count: 1 }]
}

const screensIn = (folder) => readdirSync(folder).filter((file) => file.endsWith('.json') && file !== 'recording.json').map((file) => basename(file, '.json'))
const foldersIn = (folder) => readdirSync(folder, { withFileTypes: true }).filter((one) => one.isDirectory()).map(({ name }) => name)

/** All differences: one line for the same difference in several states and examples. */
function compare(before, after, isWanted) {
  const components = new Map(recordings.map(({ name, component }) => [name, component ?? name]))
  const [old, now] = [foldersIn(before), foldersIn(after)].map((names) => names.filter((name) => isWanted(name, components.get(name))))
  const lines = new Map()
  const add = (name, state, { key, ...one }) => {
    const component = components.get(name) ?? name
    const line = lines.get(`${component} ${key}`) ?? { component, ...one, count: 0, where: new Map() }
    line.count += one.count
    line.where.set(name, [...(line.where.get(name) ?? []), state])
    lines.set(`${component} ${key}`, line)
  }
  let screens = 0
  for (const name of now) {
    if (!old.includes(name)) { add(name, '', { key: `new ${name}`, what: '新的', text: '以前沒有這個錄影', was: '', is: '', count: 1 }); continue }
    const [states, earlier] = [screensIn(join(after, name)), screensIn(join(before, name))]
    for (const state of states.filter((one) => earlier.includes(one))) {
      screens += 1
      for (const one of compareScreen(join(before, name), join(after, name), state)) add(name, state, one)
    }
    for (const state of earlier.filter((one) => !states.includes(one))) add(name, state, { key: `gone ${state}`, what: '沒錄', text: '以前有這張圖，現在沒有', was: '', is: '', count: 1 })
  }
  return { lines: [...lines.values()], screens, components: [...new Set(now.map((name) => components.get(name)).filter(Boolean))] }
}

const print = ({ what, text, was, is, count, where }) => {
  const places = [...where].map(([name, states]) => [name, states.join('、')].filter(Boolean).join('/'))
  const shown = places.length > 4 ? `${places.slice(0, 4).join('；')}；還有 ${places.length - 4} 個` : places.join('；')
  return `  ${what}  ${text}${was === '' ? '' : `：${was} → ${is}`}${count > 1 ? `（${count} 處）` : ''}  ${shown}`
}

function selftest() {
  const page = ({ gap = 10, row = 52, words = '一般' } = {}) => {
    const top = 148 + gap
    return {
      screen: [0, 0, 402, 874],
      system: { type: 'Application', frame: [0, 0, 402, 874], children: [
        { type: 'SegmentedControl', label: '範圍', frame: [16, 116, 370, 32] },
        { type: 'List', frame: [0, 0, 402, 874], children: [
          ...[0, 1, 2].map((index) => ({ type: 'Cell', frame: [16, top + 35 + index * row, 370, row], children: [{ type: 'Text', label: index === 0 ? words : `第${index}列`, frame: [32, top + 35 + index * row + 15, 60, 22] }] })),
          { type: 'Other', label: '垂直捲軸, 2頁', frame: [369, top, 30, 600] },
        ] },
      ] },
    }
  }
  const lines = (after) => differences(page(), page(after)).map(({ what, text, was, is, count }) => `${what} ${text} ${was}→${is} ${count}`)
  assert.deepEqual(lines(), [])
  // The rows moved along; the distance to the edge is what changed.
  assert.deepEqual(lines({ gap: 0 }), ['上下 SegmentedControl「範圍」 到 標題列的下緣 10→0 1', '上下 SegmentedControl「範圍」 到 Cell「一般」 45→35 1'])
  assert.deepEqual(lines({ row: 60 }), ['大小 Cell「第2列」 370×52→370×60 3', '離下緣 Cell「第2列」 到 Text「第2列」 15→23 3'])
  assert.deepEqual(lines({ words: '全部' }), ['多了 Cell「全部」 → 1', '多了 Text「全部」 → 1', '不見了 Cell「一般」 → 1', '不見了 Text「一般」 → 1'])
  console.log('自我檢查：距離、大小和換掉的字都說得出來，一樣的不說')
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const [before, after, ...wanted] = process.argv.slice(2)
  if (before === '--selftest') selftest()
  else if (!before || !after) {
    console.error('要兩個錄影的資料夾：改之前的和改之後的')
    process.exitCode = 1
  } else {
    const isWanted = (name, component) => wanted.length === 0 || wanted.some((one) => one === component || name === one || name.startsWith(`${one}-`))
    const { lines, screens, components } = compare(resolve(before), resolve(after), isWanted)
    for (const component of [...new Set(lines.map((line) => line.component))].sort()) {
      console.log(component)
      for (const line of lines.filter((one) => one.component === component)) console.log(print(line))
    }
    console.log(`比了 ${screens} 張圖，${lines.length} 個地方不一樣`)
    const changed = components.filter((component) => lines.some((line) => line.component === component))
    for (const line of missingStates(resolve(after), changed)) console.log(`沒有比到：${line}`)
  }
}
