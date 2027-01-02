#!/usr/bin/env node
// Turns what the UI tests recorded in the simulator into the files that the flow canvas of
// @qijenchen/storybook-config reads: <story>/anchors.json, <screen>.png and <screen>.spec.bin.
//
//   node scripts/ios/convert-recordings.mjs [--complete] [recordings folder]      (default: build/recordings)
//
// All numbers stay in points. A recording that lacks a screen or a step of its definition is an error. A definition that
// nobody recorded yet is an error on main and with --complete, and only listed on a work branch.
import { createHash } from 'node:crypto'
import { existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'
import { gzipSync } from 'node:zlib'
import { spacing } from '@qijenchen/storybook-config/dist/addons/ds-devmode/utils/spacing.js'
import { isFromTest, walkOf } from '../../apps/template/src/ios/graph.ts'
import { bottom, flat, holds, right, toRect } from './boxes.mjs'
import { needsAll, recordings, reportMissing } from './definitions.mjs'
import { shrink } from './pictures.mjs'
import { isTint, Picture } from './pixels.mjs'
import { build, specs as specsOfLibrary, storybook } from './project.mjs'

const source = resolve(process.argv.slice(2).find((one) => !one.startsWith('--')) ?? join(build, 'recordings'))
const target = join(storybook, 'ui-flow')

const readJson = (path) => JSON.parse(readFileSync(path, 'utf8'))
const sha256 = (bytes) => createHash('sha256').update(bytes).digest('hex')
const round = (number) => Math.round(number * 100) / 100
const area = (rect) => rect.width * rect.height
const sameRect = (a, b) => holds(a, b, 1) && holds(b, a, 1)
const meets = (a, b) => a.x < right(b) && b.x < right(a) && a.y < bottom(b) && b.y < bottom(a)
const px = (number) => `${round(number)}px`

// ── What is on the screen ──────────────────────────────────────────────────────────────────────────────────────────────

/** What a first click selects as a whole; a second click goes to the text or the symbol inside. */
const controls = new Set([
  'NavigationBar', 'TabBar', 'Toolbar', 'Keyboard', 'Button', 'SearchField', 'TextField', 'SecureField', 'TextEditor',
  'Toggle', 'Slider', 'Stepper', 'DatePicker', 'Picker', 'SegmentedControl', 'Menu', 'MenuItem', 'Link', 'Alert',
  'ConfirmationDialog', 'PageControl', 'ProgressView', 'Row',
])
/** What only holds other things. A text straight on one of them is selected by itself. */
const containers = new Set(['Screen', 'Sheet', 'List', 'ScrollView', 'Popover', 'QuickLookPreview'])
const bars = new Set(['NavigationBar', 'TabBar', 'Toolbar'])
/** What floats above the app. While one of them is open, nothing else is in the tree of XCUITest. */
const floats = new Set(['Menu', 'Alert', 'Popover', 'ConfirmationDialog', 'QuickLookPreview'])
/** The names of XCUITest that say something else in SwiftUI. */
const swiftNames = { Cell: 'Row', Sheet: 'ConfirmationDialog' }
const isPart = ({ name }) => name === 'Text' || name === 'Image'

const typing = (node) =>
  node.type === 'Keyboard' || ['inputView', 'SystemInputAssistantView'].includes(node.identifier)
const union = (rects) => {
  const x = Math.min(...rects.map((rect) => rect.x))
  const y = Math.min(...rects.map((rect) => rect.y))
  return { x, y, width: Math.max(...rects.map(right)) - x, height: Math.max(...rects.map(bottom)) - y }
}
/** XCUITest knows the tab bar of an iPhone. On an iPad and an iPhone Duo there are only its buttons. */
const isTabBar = ({ type, children = [] }) =>
  type === 'Other' && children.length > 1 && children.every((child) => child.type === 'Button') &&
  children.filter((child) => child.isSelected).length === 1
const isOn = (screen) => (rect) =>
  rect.width > 0 && rect.height > 0 &&
  rect.x < screen.width && rect.y < screen.height && right(rect) > 0 && bottom(rect) > 0

/**
 * The controls iOS drew, from the tree of XCUITest, without the many wrappers that say nothing. `spoken` has the wrappers
 * of the app with a label, which tell what is on the screen.
 * @param sheets The sheets that the app reported. On an iPad one can be a popover.
 */
function systemElements(tree, screen, sheets) {
  const isVisible = isOn(screen)
  const hasNavigation = flat(tree).some(({ type }) => type === 'NavigationBar')
  const elements = []
  const spoken = []
  /** What scrolls the page, or one of its columns. */
  const pages = []
  const add = (name, label, rect, parent, more) => {
    // Some controls are in the tree twice. A button that VoiceOver finds over one that it leaves out is larger by the
    // edge of the row: `SelectionRow`.
    const isOver = (one) => name === 'Button' && label && one.parent === parent && holds(one.rect, rect, 1)
    const known = elements.find((one) => one.name === name && one.label === label && (sameRect(one.rect, rect) || isOver(one)))
    if (known) return known
    const element = { kind: 'system', name, label, rect, parent, level: 0, ...more }
    elements.push(element)
    return element
  }
  const visit = (node, parent, outer, isFloating, isScrolled) => {
    const children = node.children ?? []
    const isTabs = isTabBar(node)
    const rect = isTabs ? union(children.map((child) => toRect(child.frame))) : toRect(node.frame)
    const name = isTabs ? 'TabBar' : node.identifier === 'QLPreviewControllerView' ? 'QuickLookPreview' : swiftNames[node.type] ?? node.type
    if (name === 'Window') {
      // The keyboard is in windows of its own, in many pieces.
      const pieces = flat(node).filter(typing).map((piece) => toRect(piece.frame)).filter(isVisible)
      if (pieces.length > 0) {
        const keyboard = elements.find(({ name }) => name === 'Keyboard')
        if (keyboard) keyboard.rect = union([keyboard.rect, ...pieces])
        else add('Keyboard', '', union(pieces), undefined)
        return
      }
    }
    // The list of a menu is much longer than the menu, and nothing else is in the tree while a menu is open.
    const isMenu = name === 'List' && rect.height > outer.height + 1 && outer.height < screen.height && !hasNavigation
    const isSheet = name === 'Popover' && sheets.some((sheet) => holds(rect, sheet.rect, 20))
    const floating = isFloating || isMenu || (floats.has(name) && !isSheet)
    const says = !['Other', 'Application', 'Window'].includes(name) &&
      // All of the screen around what is open. A tap there closes it.
      node.identifier !== 'PopoverDismissRegion' &&
      // One text around several texts is how VoiceOver reads them, not something on the screen.
      !(name === 'Text' && children.length > 0) &&
      // The container of a bar can be as large as the screen. What is in it is still found.
      !(bars.has(name) && !isTabs && rect.height > screen.height / 3) &&
      // An alert scrolls when its text is long. A dialog is in a popover.
      !(name === 'ScrollView' && ['Alert', 'ConfirmationDialog'].includes(parent?.name)) &&
      !(name === 'Popover' && flat(node).some(({ type }) => type === 'Sheet'))
    if (name === 'Other' && node.label && !floating) spoken.push({ label: node.label, rect })
    const own = says && isVisible(rect)
      ? add(isMenu ? 'Menu' : name, node.label ?? '', isMenu ? outer : rect, parent, { isFloating: floating, isPinned: !isScrolled && !floating })
      : parent
    const scrolls = ['List', 'ScrollView'].includes(name)
    if (scrolls && own !== parent) own.isPinned = false
    // A long text scrolls in its bar, and the bar lies still over the page.
    const isInBar = scrolls && pages.some((page) => holds(page, rect) && area(page) > 2 * area(rect))
    if (scrolls && !isScrolled && !isInBar) pages.push(rect)
    for (const child of children) visit(child, own, rect, floating, isScrolled || (scrolls && !isInBar))
  }
  visit(tree, undefined, screen, false, false)
  // A long menu scrolls.
  for (const menu of elements.filter(({ name }) => name === 'Menu')) {
    const isInside = ({ parent }) => parent === menu || (parent && isInside(parent))
    for (const element of elements.filter(isInside)) {
      if (meets(menu.rect, element.rect)) element.visible = menu.rect
      else elements.splice(elements.indexOf(element), 1)
    }
  }
  // A row that is nothing but one button is that button.
  for (const row of elements.filter(({ name }) => name === 'Row')) {
    const inside = elements.filter(({ parent }) => parent === row)
    if (inside.length !== 1 || !sameRect(row.rect, inside[0].rect)) continue
    inside[0].parent = row.parent
    elements.splice(elements.indexOf(row), 1)
  }
  return { elements, spoken, all: flat(tree).map(({ type, frame }) => ({ type, rect: toRect(frame) })) }
}

/**
 * The components of the library, as they reported themselves. iOS also builds pages that it does not show, such as the column
 * beside a list on a phone. What fills the screen without one of its words in the tree of iOS is such a page.
 * @param words What the tree says.
 */
function ownElements(nodes, screen, words) {
  const byId = new Map(nodes.map((node) => [
    node.id,
    {
      kind: 'own',
      name: node.facts.name,
      label: node.facts.label,
      usage: node.facts.usage,
      tokens: node.facts.tokens,
      level: node.facts.level,
      rect: toRect(node.frame),
      content: node.content && toRect(node.content),
      // iOS draws a sheet of partial height smaller than its views are.
      scale: node.size?.[0] > 0 ? node.frame[2] / node.size[0] : 1,
      parentId: node.facts.parent,
    },
  ]))
  const isVisible = isOn(screen)
  const elements = []
  const isIn = (element, outer) => element !== undefined && (element === outer || isIn(byId.get(element.parentId), outer))
  const notShown = [...byId.values()].filter(({ label, rect }) =>
    label && area(rect) > area(screen) / 2 && !words.some((said) => said.includes(label)))
  for (const [id, element] of byId) {
    if (!isVisible(element.rect) || notShown.some((page) => isIn(element, page))) continue
    // What `accessibilityRepresentation` builds for VoiceOver reports itself as well, in the same place.
    const known = elements.find((one) => one.name === element.name && one.label === element.label && one.level === element.level
      && sameRect(one.rect, element.rect) && !isIn(one, element) && !isIn(element, one))
    if (known) byId.set(id, known)
    else elements.push(element)
  }
  for (const element of elements) element.parent = byId.get(element.parentId)
  return elements
}

/** Above every level that a view of the app can have. */
const overlay = 90

/**
 * Says for each control of the system whether it lies on the screen, on a sheet or above everything. iOS takes a screen
 * out of the tree while something covers it.
 */
function sortIntoLevels({ elements: theirs, spoken, all }, mine) {
  const app = theirs.filter(({ name, isFloating }) => !isFloating && name !== 'Keyboard')
  const middle = ({ x, y, width, height }) => ({ x: x + width / 2, y: y + height / 2, width: 0, height: 0 })
  // A symbol has other words for VoiceOver than its name, and is in the middle of its avatar. Other views are in the tree
  // without a word, but in their place.
  const says = (element) => app.some((other) => other.label === element.label || isSame(other, element)) ||
    spoken.some((other) => other.label.includes(element.label) && meets(other.rect, element.rect)) ||
    all.some(({ type, rect }) => sameRect(rect, element.rect) || (type === 'Image' && holds(middle(element.rect), middle(rect), 1)))
  /** Its components say something, and nothing of that is in the tree. */
  const isCovered = (level) => {
    const here = mine.filter((element) => element.level === level && element.label)
    return app.length === 0 || (here.length > 0 && !here.some(says))
  }
  const levels = [...new Set(mine.map(({ level }) => level))].sort((a, b) => b - a)
  const front = levels.find((level) => !isCovered(level)) ?? (mine.length > 0 ? overlay : 0)
  const sheet = mine.find(({ name, level }) => name === 'Sheet' && level === front)
  if (sheet) {
    // On an iPhone Duo the bar is beside the content of a sheet. The content reports itself, the list goes under the bar.
    const whole = app.find(({ rect, name }) => ['List', 'ScrollView'].includes(name) && holds(rect, sheet.rect, 1) &&
      Math.abs(rect.x - sheet.rect.x) < 20 && Math.abs(rect.y - sheet.rect.y) < 20)
    if (whole) sheet.rect = whole.rect
  }
  for (const element of theirs) {
    element.level = element.name === 'Keyboard' ? overlay + 1
      : element.isFloating ? overlay
        : sheet && !holds(sheet.rect, element.rect, 60) ? 0 : front
  }
  return sheet ? [sheet] : []
}

/** A control of the system and a component of the library that are the same thing on the screen. */
const isSame = (theirs, mine) => sameRect(theirs.rect, mine.rect) ||
  (mine.label && theirs.label.includes(mine.label) && meets(theirs.rect, mine.rect))

/** Whether a component lies above what scrolls, such as a bar at the bottom. Only the system tells what scrolls. */
function findPinned(theirs, mine) {
  for (const element of mine) {
    const near = theirs.filter(({ level, name }) => level === element.level && !containers.has(name))
    const family = mine.filter((other) => {
      let up = other
      while (up && up !== element) up = up.parent
      return up
    })
    const same = near.filter((other) => isSame(other, element))
    const known =
      same.find(({ label, rect }) => label === element.label || sameRect(rect, element.rect)) ?? same[0] ??
      near.find((other) => family.some((one) => isSame(other, one))) ??
      near.filter((other) => holds(other.rect, element.rect, 1)).sort((a, b) => area(a.rect) - area(b.rect))[0] ??
      near.find(({ rect, isPinned }) => isPinned && holds(element.rect, rect, 1))
    element.isPinned = element.name !== 'Sheet' && Boolean(known?.isPinned)
  }
}

function assemble({ own, system, screen: frame }) {
  const screen = toRect(frame)
  const base = { kind: 'system', name: 'Screen', label: '', rect: screen, level: 0 }
  const mine = ownElements(own, screen, flat(system).map(({ label }) => label ?? ''))
  const tree = systemElements(system, screen, mine.filter(({ name }) => name === 'Sheet'))
  const { elements: theirs } = tree
  const sheets = sortIntoLevels(tree, mine)
  findPinned(theirs, mine)
  const isLevel = (a, b) => a.level === b.level && a.isPinned === b.isPinned

  // A component of the library already tells more about its own text and symbols than the system does. What is in the rows of
  // a whole column is not its own.
  const isOfRow = (other, { parent }) => parent?.name === 'Row' && holds(other.rect, parent.rect)
  const kept = theirs.filter((element) => !isPart(element) || !mine.some((other) => other.name !== 'Sheet' &&
    isLevel(other, element) && holds(other.rect, element.rect, 3) && !isOfRow(other, element)))
  for (const element of kept) while (element.parent && !kept.includes(element.parent)) element.parent = element.parent.parent
  /** What holds all of it is nearer than what it scrolls in. */
  const nearest = (list, { rect }) => list.sort((a, b) => holds(b.rect, rect) - holds(a.rect, rect) || area(a.rect) - area(b.rect))[0]
  /** What scrolls reaches beyond the view in which it does, down or to the side. */
  const scrollsIn = ({ name, rect: outer }, { rect: inner }) => ['List', 'ScrollView'].includes(name) && meets(outer, inner) &&
    ((outer.x <= inner.x && right(inner) <= right(outer)) || (outer.y <= inner.y && bottom(inner) <= bottom(outer)))
  const fits = (outer, inner) => outer !== inner && isLevel(outer, inner) && !isPart(outer) &&
    (holds(outer.rect, inner.rect, 1) || scrollsIn(outer, inner))

  // A component inside a control of the system: the row in a list, the avatar in a button.
  for (const element of mine) {
    if (element.name === 'Sheet') continue
    const { parent } = element
    element.parent = nearest(kept.filter((other) =>
      fits(other, element) && (!parent || parent.name === 'Sheet' ||
        (fits(parent, other) && !sameRect(parent.rect, other.rect)))), element) ?? parent
  }
  // A control of the system inside a component: the buttons in a bar of the library.
  for (const element of kept) {
    const { parent } = element
    const above = new Set()
    for (let up = parent; up; up = up.parent) above.add(up)
    element.parent = nearest(mine.filter((other) =>
      other.name !== 'Sheet' && fits(other, element) && !sameRect(other.rect, element.rect) &&
      (!other.parent || above.has(other.parent) || other.parent.name === 'Sheet') &&
      (!parent || fits(parent, other))), element) ?? parent ??
      nearest(sheets.filter((sheet) => sheet.level === element.level && holds(sheet.rect, element.rect, 60)), element)
  }
  for (const sheet of sheets) {
    for (const element of [...kept, ...mine]) {
      if (element.level === sheet.level) Object.assign(element, { scale: sheet.scale, visible: sheet.rect })
    }
  }
  const elements = [base, ...kept, ...mine]
  for (const element of elements) if (element !== base) element.parent ??= base
  // A picture that fills a button is larger than that, and cut at its edge.
  for (const element of elements) if (element.name === 'Image' && !containers.has(element.parent.name)) element.visible ??= element.parent.rect
  return elements
}

/** What a first click on an element selects. */
function hostOf(element) {
  const isHost = (one) =>
    containers.has(one.name) || (one.kind === 'own' ? !isPart(one) : controls.has(one.name))
  let host = element
  while (!isHost(host)) host = host.parent
  return containers.has(host.name) ? element : host
}

// ── What Dev Mode shows ────────────────────────────────────────────────────────────────────────────────────────────────

const cssColor = ([red, green, blue, opacity]) => {
  const inside = [red, green, blue].every((part) => part >= -0.002 && part <= 1.002)
  if (!inside) return `color(srgb ${[red, green, blue].map((part) => part.toFixed(3)).join(' ')} / ${round(opacity)})`
  const [r, g, b] = [red, green, blue].map((part) => Math.round(Math.min(1, Math.max(0, part)) * 255))
  return opacity > 0.998 ? `rgb(${r}, ${g}, ${b})` : `rgba(${r}, ${g}, ${b}, ${round(opacity)})`
}

const properties = {
  background: (token) => [['background-color', cssColor(token.color)]],
  foreground: (token) => [['color', cssColor(token.color)]],
  cornerRadius: (token) => [['border-radius', px(token.length)]],
  spacing: (token) => [['gap', px(token.length)]],
  // Of the component itself, or of what it is made of.
  size: (token, sides) => [
    [Object.keys(sides).find((side) => Math.abs(sides[side] - token.length) < 1) ?? '尺寸', px(token.length)],
  ],
  font: (token) => [
    ['font-size', px(token.fontSize)],
    ['line-height', px(token.lineHeight)],
    ['font-weight', String(token.fontWeight)],
  ],
}

/** What Dev Mode calls these properties, for a component that has two of them. */
const words = {
  'background-color': '背景', color: '文字色', 'border-radius': '圓角', gap: '間距', width: '寬度', height: '高度', 'font-size': '字級',
}

const zero = { top: 0, right: 0, bottom: 0, left: 0 }

function inspect(element, siblings) {
  const { rect, scale = 1 } = element
  const parentRect = element.parent?.rect ?? null
  const real = (number) => round(number / scale)
  // The content of a row that scrolls sideways is longer than the row.
  const inset = (length) => Math.max(0, real(length))
  const padding = element.content
    ? {
        top: inset(element.content.y - rect.y),
        right: inset(right(rect) - right(element.content)),
        bottom: inset(bottom(rect) - bottom(element.content)),
        left: inset(element.content.x - rect.x),
      }
    : zero
  const [width, height] = [real(rect.width), real(rect.height)]
  const computed = { width: px(width), height: px(height) }
  if (Math.abs(scale - 1) > 0.001) computed['iOS 縮小顯示'] = `${round(scale * 100)}%，原本 ${width} × ${height}`
  if (element.content) computed.padding = [padding.top, padding.right, padding.bottom, padding.left].map(px).join(' ')
  const tokenUsage = []
  for (const token of element.tokens ?? []) {
    const values = properties[token.property](token, { width, height })
    const count = tokenUsage.filter(({ kind }) => kind === values[0][0]).length
    const known = values.map(([property, value]) => [count ? `${words[property] ?? property} ${count + 1}` : property, value])
    Object.assign(computed, Object.fromEntries(known))
    const [property, resolved] = known[0]
    tokenUsage.push({ property, kind: values[0][0], raw: token.name, tokens: [token.name], resolved, source: 'author' })
  }
  if (element.usage) computed.SwiftUI = element.usage
  return {
    tag: element.kind === 'own' ? 'view' : element.name.toLowerCase(),
    className: '',
    id: '',
    recorded: [element.name, element.label.split('\n')[0]].filter(Boolean).join(' · '),
    ...(element.kind === 'own' && element.name !== 'Text' ? { component: element.name } : {}),
    rect,
    contentRect: { width: round(width - padding.left - padding.right), height: round(height - padding.top - padding.bottom) },
    parentRect,
    distancesToParent: parentRect && {
      top: round(rect.y - parentRect.y),
      right: round(right(parentRect) - right(rect)),
      bottom: round(bottom(parentRect) - bottom(rect)),
      left: round(rect.x - parentRect.x),
    },
    padding,
    margin: zero,
    border: zero,
    position: { type: 'static', top: 'auto', right: 'auto', bottom: 'auto', left: 'auto' },
    computed,
    tokenUsage: tokenUsage.map(({ kind, ...one }) => one),
    guides: spacing(rect, parentRect, siblings.map((other) => other.rect)),
    autoLayout: null,
  }
}

/**
 * In a row that is chosen and filled with the accent colour, iOS makes words and symbols white, and the recorder only hears the
 * colour that they have in the other rows. The picture says how white they are: a name is, and what stands below it only by half.
 */
function readChosenRows({ own, system, screen }, file) {
  const rows = flat(system).filter(({ type, isSelected }) => type === 'Cell' && isSelected).map(({ frame }) => toRect(frame))
  if (rows.length === 0) return
  const picture = new Picture(file, screen[2])
  const isSeen = ({ x, y, width, height }) => picture.point(x + width / 2, y + height / 2) !== undefined
  for (const row of rows.filter(isSeen)) {
    const ground = picture.ground(row)
    if (!isTint(ground)) continue
    for (const { frame, facts: { tokens } } of own) {
      const place = toRect(frame)
      const token = tokens.find(({ property }) => property === 'foreground')
      // A tag or a picture with a ground of its own keeps its colours.
      if (!token || tokens.some(({ property }) => property === 'background') || !holds(row, place) || !isSeen(place)) continue
      const [red, green] = picture.colour(place, ground).map((one, index) => (one - ground[index]) / (255 - ground[index]))
      if (Math.abs(red - green) < 0.1) token.color = [1, 1, 1, red]
    }
  }
}

/** @param canvas What the picture has around it: one flow has pictures of one size, and a phone that folds has two. */
function convertScreen(story, id, recording, canvas) {
  const elements = assemble(recording)
  const [, , width, height] = recording.screen
  const move = (rect) => rect && { ...rect, x: rect.x + (canvas.width - width) / 2, y: rect.y + (canvas.height - height) / 2 }
  for (const element of elements) {
    for (const part of ['rect', 'content', 'visible']) if (element[part]) element[part] = move(element[part])
  }
  const index = new Map(elements.map((element, position) => [element, position]))
  const nodes = elements.map((element) => {
    const siblings = elements.filter((other) => other !== element && other.parent === element.parent)
    return {
      host: index.get(hostOf(element)),
      ...(element.parent ? { parent: index.get(element.parent) } : {}),
      spec: inspect(element, siblings),
    }
  })
  const { rect: screen } = elements[0]
  const depth = (element) => (element.parent ? depth(element.parent) + 1 : 0)
  /** What is in something else counts as no larger than that, also when it scrolls there or iOS rounds them differently. */
  const size = ({ rect, parent }) => Math.min(area(rect), parent ? size(parent) : Infinity)
  // The first area that contains the pointer wins: what lies on top, then what is smaller, then what is deeper. Of equals that lie
  // over each other, as the photos of several people do, SwiftUI draws the next one over the one before.
  const hits = elements
    .map((element, position) => ({ element, position }))
    .sort((a, b) =>
      b.element.level - a.element.level || Boolean(b.element.isPinned) - Boolean(a.element.isPinned) || size(a.element) - size(b.element) || depth(b.element) - depth(a.element) ||
      a.element.kind.localeCompare(b.element.kind) || b.element.rect.x - a.element.rect.x)
    .map(({ element: { rect, visible = screen }, position }) => [
      Math.max(screen.x, visible.x, rect.x), Math.max(screen.y, visible.y, rect.y),
      Math.min(right(screen), right(visible), right(rect)), Math.min(bottom(screen), bottom(visible), bottom(rect)), position,
    ])
    .filter(([left, top, right, bottom]) => right > left && bottom > top)
  return { v: 1, id, story, width: canvas.width, height: canvas.height, hits, nodes }
}

// ── One folder for each story ──────────────────────────────────────────────────────────────────────────────────────────

/** Where a 4:3 picture of the screen starts so that it shows the component: one of the pictures on the overview pages. */
function topOfPicture({ nodes, width, height }, component) {
  const shown = Math.min(width * 0.75, height)
  const all = nodes.map(({ spec }) => spec)
  const bar = all.find(({ tag }) => tag === 'navigationbar')
  const below = bar ? bottom(bar.rect) : 0
  const nameOf = ({ spec }) => spec.recorded.split(' · ')[0]
  /** With the row or the bar that it is in. */
  const whole = (node) => {
    const parent = nodes[node.parent]
    return parent && !containers.has(nameOf(parent)) ? whole(parent) : node
  }
  // By its own name, then by iOS's longer one (`SearchField`, `ProgressView`), then what iOS has put on top of the screen.
  const [wanted = []] = [
    (node) => node.spec.component === component || (node.spec.tag !== 'view' && nameOf(node) === component),
    (node) => nameOf(node).startsWith(component),
    ({ spec }) => ['alert', 'confirmationdialog', 'menu'].includes(spec.tag),
  ].map((isIt) => nodes.filter(isIt)).filter((found) => found.length > 0)
  if (!component || wanted.length === 0) return round(Math.min(component ? below : 0, height - shown))
  // Of one that fills the screen what is in it.
  const parts = nodes.filter(({ parent }) => wanted.includes(nodes[parent]))
  const outside = union(wanted.map((node) => whole(node).spec.rect))
  const area = outside.height > shown && parts.length > 0 ? union(parts.map(({ spec }) => spec.rect)) : outside
  const top = area.y - Math.max(16, (shown - area.height) / 2)
  // No title that is cut in half.
  return round(Math.min(Math.max(0, area.y >= below && top < below ? below : top), height - shown))
}

/** An iPhone Duo has two displays. The picture can be of the one that the app is not on; then it is black. */
function isOfScreen(png, { width, height }) {
  // The size stands at the start of the file. A picture on its side says so further on.
  const sides = [png.readUInt32BE(16), png.readUInt32BE(20)].sort((a, b) => a - b)
  const scales = [Math.min(width, height), Math.max(width, height)].map((side, index) => sides[index] / side)
  return scales.every((scale) => Math.abs(scale - Math.round(scale)) < 0.02) && Math.round(scales[0]) === Math.round(scales[1])
}

async function convertFlow({ name, story, graph, component }, encode) {
  const folder = join(source, name)
  const recorded = readJson(join(folder, 'recording.json'))
  const output = join(target, story)
  mkdirSync(output, { recursive: true })
  const images = {}
  const specs = {}
  const screens = {}
  const taken = Object.fromEntries(Object.keys(graph.nodes).map((id) => {
    const file = join(folder, id + '.json')
    if (!existsSync(file)) throw Error(`${name}: the screen ${id} was not recorded`)
    return [id, readJson(file)]
  }))
  const sizes = Object.fromEntries(Object.entries(taken).map(([id, { screen }]) => [id, toRect(screen)]))
  const size = {
    width: Math.max(...Object.values(sizes).map(({ width }) => width)),
    height: Math.max(...Object.values(sizes).map(({ height }) => height)),
  }
  const around = ({ width, height }) => ({ x: (size.width - width) / 2, y: (size.height - height) / 2 })
  for (const [id, recording] of Object.entries(taken)) {
    const other = origins?.otherApp(recording)
    if (other) throw Error(`${name}: ${id} shows ${other}. Only screens of our own app are handed out`)
    const file = join(folder, id)
    const png = readFileSync(file + '.png')
    const own = sizes[id]
    if (!isOfScreen(png, own)) throw Error(`${name}: the picture of ${id} is not of the screen that the app was on`)
    readChosenRows(recording, file + '.png')
    const frame = convertScreen(story, id, recording, size)
    const isSmaller = own.width < size.width || own.height < size.height
    if (isSmaller && !recorded.folds) throw Error(`${name}: ${id} has another size`)
    const pixels = png.readUInt32BE(16) / own.width
    const { x, y } = around(own)
    const picture = await encode(png, isSmaller
      ? { x: -x * pixels, y: -y * pixels, width: size.width * pixels, height: size.height * pixels, scale: 1 }
      : undefined)
    const spec = gzipSync(JSON.stringify(frame))
    writeFileSync(join(output, id + '.png'), picture)
    writeFileSync(join(output, id + '.spec.bin'), spec)
    images[id] = sha256(picture)
    specs[id] = sha256(spec)
    screens[id] = { version: images[id].slice(0, 12), top: topOfPicture(frame, component) }
  }
  const edges = Object.entries(graph.nodes).filter(([, node]) => node.from).map(([to, { from, action }]) => {
    const edge = recorded.edges.find((one) => one.from === from && one.to === to)
    if (!edge) throw Error(`${name}: the step from ${from} to ${to} was not recorded`)
    const { x, y, width, height } = toRect(edge.frame)
    const own = sizes[from]
    const corner = around(own)
    const place = (left, top, width, height) =>
      ({ from, to, action, x: round(corner.x + left), y: round(corner.y + top), width, height })
    // The recorder gives the whole status bar for a step that nothing on the screen starts. A line from there would run
    // across the picture, so it leaves the screen at the side.
    if (y === 0 && width >= own.width) return place(own.width - 24, round(own.height / 2) - 12, 24, 24)
    const left = Math.max(0, x)
    const top = Math.max(0, y)
    // The canvas would only say that it cannot use the recording.
    if (left >= Math.min(own.width, x + width) || top >= Math.min(own.height, y + height)) throw Error(`${name}: what starts the step from ${from} to ${to} is not on the picture of ${from}. Scroll to it before that picture`)
    return place(left, top, Math.min(own.width - left, width), Math.min(own.height - top, height))
  })
  writeFileSync(join(output, 'anchors.json'), JSON.stringify({ width: size.width, height: size.height, edges, images, specs }))
  return { width: size.width, height: size.height, screens }
}

// What plan-recordings.mjs left for a later run has the pictures of an earlier definition, so a new screen can be missing.
const plan = join(build, 'plan.json')
const sources = join(source, 'sources.json')
const [now, then] = [plan, sources].every(existsSync) ? [plan, sources].map(readJson) : [{}, {}]
const isOutdated = ({ name }) => now[name] && now[name].all !== then[name]?.all

// Only the library has pictures of its own to explain, and components, so neither this nor own-specs is in the npm package.
const origins = specsOfLibrary && await import('./origins.mjs')

const missing = recordings.filter(({ name }) => !existsSync(join(source, name, 'recording.json')))
const present = recordings.filter((one) => !missing.includes(one))
/** What only the test of a fault shows: `look` in graph.ts. */
const walks = present.filter(({ look }) => isFromTest(look))
  .map((one) => ({ ...one, name: walkOf(one.name, one.device), story: walkOf(one.story, one.device), graph: { nodes: { [one.look]: {} } } }))
  .filter(({ name, look }) => existsSync(join(source, name, `${look}.json`)))
rmSync(target, { recursive: true, force: true })
mkdirSync(target, { recursive: true })
const converted = {}
const problems = origins?.withoutSource() ?? []
await shrink(async (encode) => {
  await Promise.all([...present, ...walks].map(async (recording) => {
    try {
      converted[recording.story] = await convertFlow(recording, encode)
    } catch (error) {
      // Show the other stories anyway: one broken screen should not hide all the rest while people work on it.
      rmSync(join(target, recording.story), { recursive: true, force: true })
      if (isOutdated(recording)) missing.push(recording)
      else problems.push(error.message)
    }
  }))
  if (!specsOfLibrary) return
  await (await import('./own-specs.mjs')).convertOwn({ source, target, encode, converted })
  const { measureAll, readMeasures } = await import('./measures.mjs')
  const measures = measureAll(readMeasures(), source).map(({ id, pair, ios, ours, results, state }) =>
    [id, { pair, ios: ios?.example, ours: ours?.example, results, state }])
  writeFileSync(join(target, 'measures.json'), JSON.stringify(Object.fromEntries(measures)))
})
// For the pages that show one picture of many recordings.
writeFileSync(join(target, 'recordings.json'), JSON.stringify(converted))
const count = Object.values(converted).reduce((sum, { screens }) => sum + Object.keys(screens).length, 0)
console.log(`${Object.keys(converted).length} of ${recordings.length} stories with ${count} screens in ${target}`)
reportMissing(missing)
if (problems.length > 0) console.error(problems.join('\n'))
if (problems.length > 0 || (needsAll && missing.length > 0)) process.exitCode = 1
