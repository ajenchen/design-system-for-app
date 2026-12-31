#!/usr/bin/env node
// Checks the iOS app of a product: what it may not do in Swift, whether it calls the library in a way that compiles,
// whether plan.md says for every screen where iOS does the same, and whether everything that is not of iOS or of the
// library was asked for (custom.json). It needs neither a Mac nor a network. With a recording in build/recordings it looks
// at the recorded screens too.
//
//   app-design-system check               while somebody writes: what is not recorded yet is only listed
//   app-design-system check --release     before an app is uploaded: every flow is recorded as it is now
//   node scripts/ios/check-app.mjs        in the library itself: the Swift of the two products of its catalog, and every call in
//                                         its examples. With --apple also every name of iOS in them, which needs a network
//
// `npm run build` of the app runs it, so everything that builds the repository does: verify:consumer, the hook before a
// push, and any CI.
import { spawnSync } from 'node:child_process'
import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { dirname, join, relative } from 'node:path'
import { fileURLToPath } from 'node:url'
import { namesOfApple, unknownNames } from './apple-names.mjs'
import { faultsOfFlow, products, recordings } from './definitions.mjs'
import { inProject, notHeld, notWalked, onDuo, onScreens } from './duo.mjs'
import { outdated } from './flow-sources.mjs'
import { faultsInCalls } from './library-calls.mjs'
import { faultsOfPlan, takenByScreens } from './plan-of-app.mjs'
import { app, definitions, root, specs } from './project.mjs'
import { recordedRows } from './row-places.mjs'
import { missingStates } from './states.mjs'
import {
  barsWithoutDistance, barsWithoutMargins, buttonsInTheMiddle, byHand, choicesOfOurs, controlsInBars, itemsBesideUndo, linesNotForProducts, listStyles, lookNotTaught,
  madeAgain, notLast, openedByRows, rowsThatTell, taughtBy, typedByHand, valuesWithMoreThanWords, wrongAnywhere,
} from './swift-rules.mjs'
import { webReasonIn } from './web-names.mjs'

const library = specs ? dirname(specs) : join(root, 'node_modules/@qijenchen/app-design-system/Sources/AppDesignSystem')
const workflow = 'node_modules/@qijenchen/app-design-system/ios-workflow.md'
/** In the library itself the products of its catalog are checked. Its examples show what a product may not do. */
const isLibrary = Boolean(specs)
const swiftIn = (folder) => readdirSync(folder, { recursive: true }).filter((file) => file.endsWith('.swift'))
  .map((file) => ({ file: relative(root, join(folder, file)), text: readFileSync(join(folder, file), 'utf8') }))
const libraryViews = new Set(swiftIn(library).flatMap(({ text }) => [...text.matchAll(/^public struct (\w+)[^{]*: View\b/gm)].map(([, name]) => name)))

// ── Swift ─────────────────────────────────────────────────────────────────────────────────────────────────────────────

/** Apple's own page, directly above. Whoever looks at the change can open it. */
function hasPageOfApple(lines, index) {
  let at = index
  while (/^\s*\/\//.test(lines[at - 1] ?? '')) at -= 1
  return /https:\/\/(?:developer|support|apps)\.apple\.com\//.test(lines.slice(at, index).join(' '))
}

/** A fault of iOS that a page of the library shows. */
const repairsIOS = (lines, index) => isLibrary && [...(lines[index - 1]?.matchAll(/\/\/.*?\b(iosfaults-[\w-]+)/g) ?? [])].some(([, fault]) => recordings.some(({ name }) => name === fault))
/** The user of the library allowed colours for states and categories everywhere. */
const mayColour = (lines, index) => hasPageOfApple(lines, index) || repairsIOS(lines, index) || /\.tint\((?:ColorToken|Hue)\b/.test(lines[index])

const looksOfApple = JSON.parse(readFileSync(new URL('./look.json', import.meta.url), 'utf8'))
const taught = taughtBy([
  ...readdirSync(library, { recursive: true }).filter((file) => file.endsWith('.spec.md')).map((file) => join(library, file)),
  // In the package it stands beside `Sources`.
  ...['../../ios-workflow.md', '../../packaging/ios-workflow.md'].map((file) => join(library, file)).filter((file) => existsSync(file)),
].map((file) => readFileSync(file, 'utf8')))

function faultsInSwift(sources) {
  const styles = readFileSync(join(library, 'Components/Button/Button.spec.md'), 'utf8').matchAll(/`\.(glass\w*|border\w*)`/g)
  const stylesOfButton = new Set([...styles].map(([, style]) => style))
  const rows = rowsThatTell(sources)
  const ofLines = sources.flatMap(({ file, text }) =>
    [...byHand(text, hasPageOfApple), ...notLast(text, rows, hasPageOfApple)].map((one) => ({ file, ...one })))
  return [
    // ios:duo looks at the products of the library.
    ...(isLibrary ? [] : onDuo(sources, hasPageOfApple)),
    ...linesNotForProducts(sources), ...wrongAnywhere(sources, mayColour), ...lookNotTaught(sources, { look: looksOfApple, taught, hasReason: hasPageOfApple }), ...madeAgain(sources, libraryViews), ...ofLines, ...itemsBesideUndo(sources, hasPageOfApple),
    ...barsWithoutDistance(sources), ...barsWithoutMargins(sources), ...buttonsInTheMiddle(sources), ...controlsInBars(sources, libraryViews), ...valuesWithMoreThanWords(sources), ...openedByRows(sources),
    ...listStyles(sources, hasPageOfApple), ...choicesOfOurs(sources, { hasReason: mayColour, stylesOfButton }),
  ]
}

/** A comment that gives the web as the reason. It has no way out: what somebody asked for stands in custom.json. */
const webReasons = (sources) => sources.flatMap(({ file, text }) => text.split('\n').flatMap((line, index) => {
  const comment = /^\s*\/\/+(.*)|\s\/\/ (.*)$/.exec(line)
  const says = comment?.[1] ?? comment?.[2] ?? ''
  // That both read one file is about the data, and that is how it has to be.
  const found = !/\.json\b/.test(says) && webReasonIn(says, libraryViews)
  return found ? [`${file}:${index + 1}｜網頁不是 iOS app 長這樣的理由：${found}`] : []
}))

// ── What somebody asked for ───────────────────────────────────────────────────────────────────────────────────────────

const custom = join(root, app, 'custom.json')
const isDay = (text) => /^\d{4}-\d{2}-\d{2}$/.test(text) && !Number.isNaN(Date.parse(text))

/** The faults that nobody asked for, and what is wrong with the file that says what somebody asked for. */
function withoutCustom(faults, sources) {
  let asked = []
  try {
    if (existsSync(custom)) asked = JSON.parse(readFileSync(custom, 'utf8'))
    if (!Array.isArray(asked)) throw Error('它要是 [ … ]')
  } catch (error) {
    return { left: faults, wrong: [`${relative(root, custom)}｜讀不到：${error.message}`], used: 0 }
  }
  const lineOf = ({ file, index }) => sources.find((one) => one.file === file).text.split('\n')[index].trim()
  const isFor = ({ file, code }, fault) => join(app, file ?? '') === fault.file && code === lineOf(fault)
  const wrong = asked.flatMap((one, index) => {
    const place = `${relative(root, custom)}，第 ${index + 1} 項`
    const missing = ['what', 'file', 'code', 'words', 'date'].filter((field) => typeof one[field] !== 'string' || !one[field].trim())
    if (missing.length > 0) return [`${place}｜少了 ${missing.join('、')}`]
    if (!isDay(one.date) || Date.parse(one.date) > Date.now() + 864e5) return [`${place}｜date 是說的那一天，例如 2027-01-04`]
    if (!faults.some((fault) => isFor(one, fault))) return [`${place}｜${one.file} 裡沒有這一行，或是它不用寫在這裡，拿掉：${one.code}`]
    return []
  })
  const left = faults.filter((fault) => !asked.some((one) => isFor(one, fault)))
  return { left, wrong, used: faults.length - left.length }
}

// ── The recorded screens ──────────────────────────────────────────────────────────────────────────────────────────────

function look() {
  const folder = join(root, 'build/recordings')
  const notRecorded = outdated().map(({ name }) => name)
  // What has changed since may be right by now.
  const current = recordings.filter(({ name }) => !notRecorded.includes(name))
  const { faults, unreadable } = recordedRows(current, folder)
  const tool = (address, ...more) => {
    const { status, stdout, stderr } = spawnSync(process.execPath, [fileURLToPath(address), ...more], { cwd: root, encoding: 'utf8', maxBuffer: 1e9 })
    if (status !== 0) throw Error(stderr)
    return stdout
  }
  const places = current.length > 0 ? JSON.parse(tool(new URL('./look.mjs', import.meta.url), '--json')).filter(({ example }) => current.some(({ name }) => name === example)) : []
  const say = ({ kind, example, state, a, b, by }) => `${example}/${state}｜${kind}：${a} ↔ ${b}，${by}`
  return {
    notRecorded,
    missing: missingStates(folder),
    faults: [...faults, ...unreadable, ...onScreens(folder, current).faults, ...new Set(places.map(say))],
  }
}

// ── iPhone Duo ──────────────────────────────────────────────────────────────────────────────────────────────────────────

const projects = isLibrary ? [] : readdirSync(join(root, app), { recursive: true }).filter((file) => file.endsWith('project.pbxproj'))
  .map((file) => readFileSync(join(root, app, file), 'utf8'))
/** The project and the flows. What stands in Swift is a fault like the others, and `look` has the screens. */
const duo = () => [...projects.flatMap(inProject), ...notWalked(products)]

/** The packages that the project reads from this computer. An app that moved to another folder still points from the old one. */
const notFound = projects.flatMap((project) => [...project.matchAll(/^\s*relativePath = "?([^";]+)"?;/gm)]).map(([, path]) => path)
  .filter((path) => !existsSync(join(root, app, path)))
  .map((path) => `${app}｜Xcode 專案的 relativePath 指到 ${path}，那裡沒有東西。要從 ${app} 走到 node_modules/@qijenchen/app-design-system`)

// ── What it says ──────────────────────────────────────────────────────────────────────────────────────────────────────

const sources = swiftIn(isLibrary ? join(definitions, 'Products') : definitions)
const print = (title, lines) => lines.length > 0 && console.log(`\n${title}：${lines.length}\n${lines.map((line) => `  ${line}`).join('\n')}`)
const tests = !isLibrary && existsSync(`${definitions}UITests`) ? swiftIn(`${definitions}UITests`) : []
const { left, wrong, used } = withoutCustom([...faultsInSwift(sources), ...typedByHand(tests)], sources)
// The library checks its own recordings in ios:rows, ios:states and ios:look, and its products have a specification each.
const plan = isLibrary ? { faults: [], says: '元件庫自己的產品' } : faultsOfPlan({ file: join(app, 'plan.md'), products, libraryViews, workflow })
const reasons = webReasons(sources)
const onPhone = isLibrary ? [] : duo()
// All of the library compiles, so everything in it is looked at. No push of it waits for Apple's server.
const everything = isLibrary ? ['Catalog', 'packaging/template/apps'].flatMap((folder) => swiftIn(join(root, folder))) : sources
const readsApple = !isLibrary || process.argv.includes('--apple')
const names = readsApple ? await namesOfApple() : undefined
const calls = [...faultsInCalls(everything, library), ...(names ? unknownNames(everything, library, names) : [])].map(({ file, index, fault }) => `${file}:${index + 1}｜${fault}`)
if (isLibrary && readsApple && !names) calls.push('讀不到 Apple 的目錄，沒有比對')
print('程式。改用 iOS 或元件庫的；使用者親口要求的才寫進 custom.json', left.map(({ file, index, fault }) => `${file}:${index + 1}｜${fault}`))
print('拿網頁當理由', reasons)
print('到 Mac 上建置不起來。元件庫的寫法在那個元件的規格', [...notFound, ...calls])
if (!names && !isLibrary) console.log('連不到 Apple 的目錄，所以沒有比對 iOS 的名稱。寫錯的，到 Mac 建置時才知道。')
print('iPhone Duo', onPhone)
const flows = [...products.flatMap(faultsOfFlow), ...(products.some(({ flow }) => flow.settingsOf) ? [] : ['沒有一條流程也錄深色和最大的字：settingsOf'])]
print('flow.json', flows)
print('custom.json', wrong)
print('plan.md', plan.faults)
const { notRecorded, missing, faults } = isLibrary ? { notRecorded: [], missing: [], faults: [] } : look()
print('錄到的畫面', faults)
const unseen = isLibrary ? [] : notHeld(products)
/** What the plan takes for a screen and no line of the app uses. */
const notUsed = isLibrary ? [] : Object.entries(takenByScreens(join(app, 'plan.md'))).flatMap(([screen, taken]) => [...taken.matchAll(/`([A-Z]\w+)/g)]
  .filter(([, name]) => !sources.some(({ text }) => new RegExp(`\\b${name}\\b`).test(text))).map(([, name]) => `${screen}：${name}`))
let isRight = left.length + reasons.length + onPhone.length + flows.length + notFound.length + calls.length + wrong.length + plan.faults.length + faults.length === 0

if (process.argv.includes('--release')) {
  print('還沒錄，或錄了以後程式改過。在 Mac 上 npm run ios:record -- --changed', notRecorded)
  if (notRecorded.length === 0) print('流程沒有走到的狀態', missing)
  print('iPhone Duo 每一種拿法都要看過', unseen)
  print('plan.md 說要用，程式裡沒有', notUsed)
  if (plan.isSample) print('plan.md', ['還是套件裡的範例'])
  isRight &&= notRecorded.length + missing.length + unseen.length + notUsed.length === 0 && !plan.isSample
} else {
  const notDone = [...unseen, ...notUsed.map((one) => `plan.md 說要用，程式裡沒有 ${one}`)]
  if (!plan.isSample && notDone.length > 0) console.log(`送到 Mac 以前還要有：${notDone.join('；')}`)
  if (notRecorded.length > 0) console.log(`還沒錄，或錄了以後程式改過的：${notRecorded.join('、')}。寫完再到 Mac 上錄。`)
}
console.log(`\n${sources.length} 個 Swift 檔，${plan.says}，使用者要求的 ${used} 處。${isRight ? (plan.isSample ? '範例沒有問題，你的功能還沒開始' : '沒有問題') : `有問題。怎麼做：${workflow}`}`)
if (!isRight) process.exitCode = 1
