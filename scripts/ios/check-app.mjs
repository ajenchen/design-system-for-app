#!/usr/bin/env node
// Checks the iOS app of a product: what it may not do in Swift, whether it calls the library in a way that compiles,
// whether plan.md says for every screen where iOS does the same, and whether everything that is not of iOS or of the
// library was asked for (custom.json). It needs neither a Mac nor a network. With a recording it looks
// at the recorded screens too.
//
//   app-design-system check               while somebody writes: what is not recorded yet is only listed
//   app-design-system check --release     before an app is uploaded: every flow is recorded as it is now
//   app-design-system check --ask         what somebody who did not make the app has to look at, and --read what they found: reading.mjs
//   node scripts/ios/check-app.mjs        in the library itself: the Swift of the product in its catalog, and every call in
//                                         its examples. With --apple also every name of iOS in them, which needs a network
//
// `npm run build` of the app runs it, so everything that builds the repository does: verify:consumer, the hook before a
// push, and any CI.
import { spawnSync } from 'node:child_process'
import { existsSync, globSync, readdirSync, readFileSync } from 'node:fs'
import { dirname, join, relative } from 'node:path'
import { fileURLToPath } from 'node:url'
import { namesOfApple, namesOfAssets, unknownNames } from './apple-names.mjs'
import { changedOnTheWeb, notOfOneVersion, unknownHues } from './copies.mjs'
import { faultsOfFlow, notHeld, products, recordings } from './definitions.mjs'
import { outdated } from './flow-sources.mjs'
import { faultsInCalls } from './library-calls.mjs'
import { drawnByApp, faultsOfPlan, takenByScreens } from './plan-of-app.mjs'
import { app, build, definitions, root, specs } from './project.mjs'
import { notRead, reading } from './reading.mjs'
import { missingStates } from './states.mjs'
import { faultsInSwift, linesNotForProducts, lookNotTaught, madeAgain, rowsKeptByHand, taughtBy, withoutTaught } from './swift-rules.mjs'
import { webReasonIn, withoutNamesOfColours } from './web-names.mjs'

const answer = reading(process.argv.slice(2))
if (answer) {
  console.log(answer)
  process.exit()
}

const library = specs ? dirname(specs) : join(root, 'node_modules/@qijenchen/app-design-system/Sources/AppDesignSystem')
const workflow = 'node_modules/@qijenchen/app-design-system/skills/ios-app/SKILL.md'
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
const specifications = [
  ...readdirSync(library, { recursive: true }).filter((file) => file.endsWith('.spec.md')).map((file) => join(library, file)),
  // In the package it stands beside `Sources`.
  ...['../../skills/ios-app/SKILL.md', '../../packaging/skills/ios-app/SKILL.md'].map((file) => join(library, file)).filter((file) => existsSync(file)),
].map((file) => readFileSync(file, 'utf8'))

/** `canHaveReason`: a page of Apple above the line is enough. */
function faultsOf(sources) {
  return [
    // ios:basis looks at the products of the library.
    ...(isLibrary ? [] : faultsInSwift(withoutTaught(sources, specifications), mayColour)).map((fault) => ({ ...fault, canHaveReason: true })),
    ...lookNotTaught(sources, { look: looksOfApple, taught: taughtBy(specifications), hasReason: hasPageOfApple }).map((fault) => ({ ...fault, canHaveReason: true })),
    ...linesNotForProducts(withoutTaught(sources, specifications, { onlyThere: true })), ...madeAgain(sources, libraryViews),
  ]
}

/** Every comment with the lines below it that go on with a small letter, because a sentence may end there. */
const comments = /^[ \t]*\/\/+ .*(?:\n[ \t]*\/\/+ [a-z].*)*/gm
/** A comment that gives the web as the reason. It has no way out: what somebody asked for stands in custom.json. */
const webReasons = (sources) => sources.flatMap(({ file, text }) => text.replace(comments, withoutNamesOfColours).split('\n').flatMap((line, index) => {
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
  const linesIn = ({ code }) => [code].flat()
  const isFor = (one, fault) => join(app, one.file ?? '') === fault.file && linesIn(one).includes(lineOf(fault))
  const wrong = asked.flatMap((one, index) => {
    const place = `${relative(root, custom)}，第 ${index + 1} 項`
    const missing = ['what', 'file', 'code', 'words', 'date'].filter((field) => [one[field]].flat().some((text) => typeof text !== 'string' || !text.trim()))
    if (missing.length > 0) return [`${place}｜少了 ${missing.join('、')}`]
    if (!isDay(one.date) || Date.parse(one.date) > Date.now() + 864e5) return [`${place}｜date 是說的那一天，例如 2027-01-04`]
    const same = asked.findIndex((other) => other.file === one.file && other.words === one.words)
    if (same < index) return [`${place}｜跟第 ${same + 1} 項是同一句話、同一個檔案：合成一項，code 寫成 ["…", "…"]`]
    return linesIn(one).filter((code) => !faults.some((fault) => isFor({ ...one, code }, fault))).map((code) => `${place}｜${one.file} 裡沒有這一行，或是它不用寫在這裡，拿掉：${code}`)
  })
  const left = faults.filter((fault) => !asked.some((one) => isFor(one, fault)))
  return { left, wrong, used: faults.length - left.length }
}

// ── The recorded screens ──────────────────────────────────────────────────────────────────────────────────────────────

function look() {
  const folder = join(build, 'recordings')
  const notRecorded = outdated().map(({ name }) => name)
  // What has changed since may be right by now.
  const current = recordings.filter(({ name }) => !notRecorded.includes(name))
  const tool = (address, ...more) => {
    const { status, stdout, stderr } = spawnSync(process.execPath, [fileURLToPath(address), ...more], { encoding: 'utf8', maxBuffer: 1e9 })
    if (status !== 0) throw Error(stderr)
    return stdout
  }
  const places = current.length > 0 ? JSON.parse(tool(new URL('./look.mjs', import.meta.url), '--json')).filter(({ example }) => current.some(({ name }) => name === example)) : []
  const say = ({ kind, example, state, a, b, by }) => `${example}/${state}｜${kind}：${a} ↔ ${b}，${by}`
  return {
    notRecorded,
    missing: missingStates(folder),
    faults: [...new Set(places.map(say))],
  }
}

// ── The project ─────────────────────────────────────────────────────────────────────────────────────────────────────────

const projects = isLibrary ? [] : readdirSync(join(root, app), { recursive: true }).filter((file) => file.endsWith('project.pbxproj'))
  .map((file) => readFileSync(join(root, app, file), 'utf8'))
/** It has to let the phone be turned and share its display. */
const onPhone = projects.flatMap((project) => [
  ...(/UIRequiresFullScreen\s*=\s*"?(?:YES|true)/.test(project) ? ['UIRequiresFullScreen：分割畫面時打不開，拿掉'] : []),
  ...[...project.matchAll(/UISupportedInterfaceOrientations(?:_\w+)?\s*=\s*"([^"]*)"/g)].map(([, all]) => all)
    .filter((all) => !['Portrait', 'LandscapeLeft', 'LandscapeRight'].every((one) => new RegExp(`UIInterfaceOrientation${one}\\b`).test(all)))
    .map(() => 'UISupportedInterfaceOrientations：直的、向左、向右都要有'),
])

/** The packages that the project reads from this computer. An app that moved to another folder still points from the old one. */
const notFound = projects.flatMap((project) => [...project.matchAll(/^\s*relativePath = "?([^";]+)"?;/gm)]).map(([, path]) => path)
  .filter((path) => !existsSync(join(root, app, path)))
  .map((path) => `${app}｜Xcode 專案的 relativePath 指到 ${path}，那裡沒有東西。要從 ${app} 走到 node_modules/@qijenchen/app-design-system`)

// ── What it says ──────────────────────────────────────────────────────────────────────────────────────────────────────

const sources = swiftIn(isLibrary ? join(definitions, 'Products') : definitions)
const print = (title, lines) => lines.length > 0 && console.log(`\n${title}：${lines.length}\n${lines.map((line) => `  ${line}`).join('\n')}`)
const tests = !isLibrary && existsSync(`${definitions}UITests`) ? swiftIn(`${definitions}UITests`) : []
const drawn = isLibrary ? new Set() : drawnByApp(join(app, 'plan.md'))
const { left, wrong, used } = withoutCustom(faultsOf(sources).filter(({ file, isDrawing }) => !(isDrawing && drawn.has(file))), sources)
// The library checks its own recordings in ios:states and ios:look, and its products have a specification each.
const plan = isLibrary ? { faults: [], says: '元件庫自己的產品' } : faultsOfPlan({ file: join(app, 'plan.md'), products, libraryViews, workflow })
const reasons = webReasons(sources)
/** An app shows what was recorded. The folder of its Storybook is ours. */
const webPages = isLibrary ? [] : globSync('**/*.{html,css,jsx,tsx}', { cwd: join(root, app), exclude: (name) => /^(?:\.storybook|build|node_modules)$/.test(name) })
// All of the library compiles, so everything in it is looked at. No push of it waits for Apple's server.
const everything = isLibrary ? ['Catalog', 'packaging/template/apps'].flatMap((folder) => swiftIn(join(root, folder))) : [...sources, ...tests]
// An example is what people copy.
if (isLibrary) left.push(...rowsKeptByHand(everything.filter(({ file }) => !sources.some((one) => one.file === file))))
const readsApple = !isLibrary || process.argv.includes('--apple')
const names = readsApple ? await namesOfApple() : undefined
const calls = [...faultsInCalls(everything, library), ...(names ? unknownNames(everything, library, [...names, ...namesOfAssets(definitions)]) : [])].map(({ file, index, fault }) => `${file}:${index + 1}｜${fault}`)
if (isLibrary && readsApple && !names) calls.push('讀不到 Apple 的目錄，沒有比對')
const linesOf = (faults) => faults.map(({ file, index, fault }) => `${file}:${index + 1}｜${fault}`)
print('程式，少了依據。照元件的規格寫就不用依據；Apple 也這樣做的，在那一行上面加 `// https://developer.apple.com/…`，寫說明它的那一頁；使用者親口要求的寫進 custom.json；整塊都是自己做的，檔名寫進計畫的「自己做的話」', linesOf(left.filter(({ canHaveReason }) => canHaveReason)))
print('程式。改用 iOS 或元件庫的；使用者親口要求的才寫進 custom.json', linesOf(left.filter(({ canHaveReason }) => !canHaveReason)))
print('拿網頁當理由', reasons)
print('用網頁做的畫面，移到 app 的資料夾外。app 的流程圖由錄到的畫面產生，照 ios-app/SKILL.md 的第 6 步', webPages)
print('到 Mac 上建置不起來。元件庫的寫法在那個元件的規格', [...notFound, ...calls])
if (!names && !isLibrary) console.log('連不到 Apple 的目錄，所以沒有比對 iOS 的名稱。寫錯的，到 Mac 建置時才知道。')
print('Xcode 專案', onPhone)
const flows = [...products.flatMap(faultsOfFlow), ...(products.some(({ flow }) => flow.settingsOf) ? [] : ['沒有一條流程也錄深色和最大的字：settingsOf'])]
print('flow.json', flows)
print('custom.json', wrong)
const copies = isLibrary ? [] : [notOfOneVersion(), unknownHues()]
for (const { title, lines } of copies) print(title, lines)
print('plan.md', plan.faults)
const { notRecorded, missing, faults } = isLibrary ? { notRecorded: [], missing: [], faults: [] } : look()
print('錄到的畫面', faults)
// Nobody releases the sample of the package, so neither this nor the readers are asked about it.
const unseen = plan.isSample ? [] : notHeld(products)
/** What the plan takes for a screen and no line of the app uses. */
const notUsed = isLibrary ? [] : Object.entries(takenByScreens(join(app, 'plan.md'))).flatMap(([screen, taken]) => [...taken.matchAll(/`([A-Z]\w+)/g)]
  .filter(([, name]) => !sources.some(({ text }) => new RegExp(`\\b${name}\\b`).test(text))).map(([, name]) => `${screen}：${name}`))
let isRight = left.length + reasons.length + webPages.length + onPhone.length + flows.length + copies.flatMap(({ lines }) => lines).length + notFound.length + calls.length + wrong.length + plan.faults.length + faults.length === 0

if (process.argv.includes('--release')) {
  print('還沒錄，或錄了以後程式改過。在 Mac 上 npm run ios:record -- --changed', notRecorded)
  if (notRecorded.length === 0) print('流程沒有走到的狀態', missing)
  print('iPhone Duo 每一種拿法都要看過', unseen)
  print('plan.md 說要用，程式裡沒有', notUsed)
  const unread = plan.isSample ? [] : notRead()
  print('沒參與做的人還要看：npm run ios:check -- --ask', unread)
  if (plan.isSample) print('plan.md', ['還是套件裡的範例'])
  isRight &&= notRecorded.length + missing.length + unseen.length + notUsed.length + unread.length === 0 && !plan.isSample
} else {
  const notDone = [...unseen, ...notUsed.map((one) => `plan.md 說要用，程式裡沒有 ${one}`)]
  if (!plan.isSample && notDone.length > 0) console.log(`送到 Mac 以前還要有：${notDone.join('；')}`)
  if (notRecorded.length > 0) console.log(`還沒錄，或錄了以後程式改過的：${notRecorded.join('、')}。寫完再到 Mac 上錄。`)
}
// Said, and nothing that stops: the web may go first, and only the library can follow.
if (!isLibrary) {
  const { title, lines } = changedOnTheWeb()
  print(title, lines)
}
console.log(`\n${sources.length} 個 Swift 檔，${plan.says}，使用者要求的 ${used} 處。${isRight ? (plan.isSample ? '範例沒有問題，你的功能還沒開始' : '沒有問題') : `有問題。怎麼做：${workflow}`}`)
if (!isRight) process.exitCode = 1
