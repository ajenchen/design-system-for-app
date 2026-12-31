// Finds a name in the Swift of an app that nobody made: it is not one of iOS, not one of the library, and the app does not
// declare it. Who writes without a Mac would hear of it only when the app is built there. The names of iOS are read from
// the index of Apple's documentation and kept in build/ for a month. Without a network nothing is compared, and the check
// says so. A file that imports something else is left alone, because its names are not known here.
//
//   node scripts/ios/apple-names.mjs --write   reads Apple's index again into look.json
//   node scripts/ios/apple-names.mjs           checks itself with everything in this repository, and with names that nobody made
import assert from 'node:assert/strict'
import { existsSync, mkdirSync, readdirSync, readFileSync, statSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { pathToFileURL } from 'node:url'
import { bare } from './library-calls.mjs'
import { root } from './project.mjs'

const file = join(root, 'build/apple-names.json')
const frameworks = `
  accessibility activitykit appintents authenticationservices avfoundation avkit charts cloudkit combine contacts
  contactsui corebluetooth coredata corefoundation coregraphics corehaptics coreimage corelocation coremotion corenfc
  corespotlight coretext coretransferable dispatch eventkit eventkitui foundation healthkit imageio linkpresentation
  localauthentication mapkit messageui naturallanguage network objectivec observation os oslog passkit pdfkit photos
  photosui quartzcore quicklook safariservices speech storekit swift swiftdata swiftui tipkit uikit
  uniformtypeidentifiers usernotifications vision visionkit webkit widgetkit xctest xcuiautomation
`.trim().split(/\s+/)
const swiftIn = (folder) => readdirSync(folder, { recursive: true }).filter((one) => one.endsWith('.swift')).map((one) => ({ file: one, text: readFileSync(join(folder, one), 'utf8') }))
const all = (text, pattern) => [...text.matchAll(pattern)].map(([, name]) => name)

/** What these files declare, with the labels, because a value that is given as a closure is called by its label. */
const declared = (texts) => new Set(texts.flatMap((text) => [
  ...all(text, /\b(?:struct|class|enum|actor|protocol|typealias|associatedtype|func|var|let|case|macro)\s+`?(\w+)/g),
  ...all(text, /(\w+)\s*:/g), ...all(text, /[<,]\s*(\w+)\s*(?=[:>,])/g), ...all(text, /\bcase (\w+(?:, \w+)+)/g).flatMap((cases) => cases.split(', ')),
]))

/** The names of iOS, or nothing where Apple cannot be reached. */
export async function namesOfApple() {
  if (existsSync(file) && Date.now() - statSync(file).mtimeMs < 30 * 24 * 60 * 60 * 1000) return JSON.parse(readFileSync(file, 'utf8'))
  const names = new Set()
  // The title of a page is the declaration, or the name of a type.
  const visit = ({ title = '', children = [] }) => {
    const [, name] = /^(?:static |class |mutating |prefix |postfix )*(?:func|var|let|case) `?(\w+)/.exec(title) ?? /^[@#]?([A-Z]\w*)$/.exec(title) ?? []
    if (name) names.add(name)
    children.forEach(visit)
  }
  try {
    await Promise.all(frameworks.map(async (name) => {
      const answer = await fetch(`https://developer.apple.com/tutorials/data/index/${name}`, { signal: AbortSignal.timeout(20_000) })
      for (const one of (await answer.json()).interfaceLanguages.swift) visit(one)
    }))
  } catch {
    return undefined
  }
  mkdirSync(dirname(file), { recursive: true })
  writeFileSync(file, JSON.stringify([...names]))
  return [...names]
}

/** The groups of Apple's index with what changes how something looks: the modifiers of a view, and what draws or arranges. */
const lookGroups = {
  modifiers: ['Appearance modifiers', 'Text and symbol modifiers', 'Style modifiers', 'Layout modifiers', 'Graphics and rendering modifiers'],
  types: [
    'Controls and indicators', 'Shapes', 'Drawing and graphics', 'View groupings', 'Text input and output', 'Images', 'Layout fundamentals', 'Custom layout', 'Lists', 'Tables',
    'Menus and commands', 'View styles', 'UIKit integration',
  ],
}

/** What of iOS changes how something looks, by Apple's own groups. look.json has it, so that a check without a network knows it. */
async function lookOfApple() {
  const answer = await fetch('https://developer.apple.com/tutorials/data/index/swiftui', { signal: AbortSignal.timeout(20_000) })
  const names = new Set()
  const visit = ({ title = '', type, path = '', deprecated, children = [] }, groups) => {
    const modifier = /^func (\w+)/.exec(title)?.[1]
    if (!deprecated && type === 'method' && path.startsWith('/documentation/swiftui/view/') && lookGroups.modifiers.includes(groups.at(-1)) && modifier) names.add(modifier)
    if (!deprecated && ['struct', 'class', 'protocol', 'enum'].includes(type) && lookGroups.types.includes(groups[0]) && /^[A-Z]\w+$/.test(title)) names.add(title)
    for (const one of children) visit(one, ['collection', 'groupMarker'].includes(type) ? [...groups, title] : groups)
  }
  for (const one of (await answer.json()).interfaceLanguages.swift) visit(one, [])
  return [...names].toSorted()
}

/**
 * Every name in these files that is nobody's.
 * @param names What `namesOfApple` gives.
 * @param library The folder with the Swift files of the library. Beside it is what records the app.
 */
export function unknownNames(files, library, names) {
  const known = new Set(['Self', 'self', 'init', ...names, ...declared(swiftIn(join(library, '..')).map(({ text }) => bare(text)))])
  const texts = files.map((one) => ({ ...one, text: bare(one.text) }))
  const own = declared(texts.map(({ text }) => text))
  const modules = new Set(['appdesignsystem', 'specrecorder', ...frameworks])
  return texts.filter(({ text }) => all(text, /^\s*(?:@\w+(?:\([^)]*\))?\s+)*import\s+(?:(?:struct|class|enum|func)\s+)?(\w+)/gm).every((name) => modules.has(name.toLowerCase())))
    .flatMap(({ file: name, text }) => [...text.matchAll(/(?<![\w.#`])([A-Z]\w*)\s*(?=[({.<])|\.([a-z]\w*)\s*(?=[({])/g)]
      .filter(([, type, member]) => !known.has(type ?? member) && !own.has(type ?? member))
      .map((found) => ({ file: name, index: text.slice(0, found.index).split('\n').length - 1, fault: `iOS 和元件庫都沒有「${found[1] ?? `.${found[2]}`}」，app 裡也沒有寫它` })))
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const look = join(root, 'scripts/ios/look.json')
  const changesTheLook = `[\n${(await lookOfApple()).map((name) => `  "${name}"`).join(',\n')}\n]\n`
  if (process.argv.includes('--write')) writeFileSync(look, changesTheLook)
  assert.equal(readFileSync(look, 'utf8'), changesTheLook, 'iOS 多了或少了改外觀的寫法：node scripts/ios/apple-names.mjs --write，再看規格要不要教')
  const names = await namesOfApple()
  assert.ok(names?.length > 30_000, '讀不到 Apple 的目錄')
  const library = join(root, 'Sources/AppDesignSystem')
  const here = ['Catalog', 'packaging/template/apps'].flatMap((folder) => swiftIn(join(root, folder)).map((one) => ({ ...one, file: join(folder, one.file) })))
  assert.deepEqual(unknownNames(here, library, names).map(({ file: name, index, fault }) => `${name}:${index + 1}｜${fault}`), [], '這些都建置得起來，不該擋')
  const broken = {
    'EmptySelection("未選取包裹")': 'EmptySelection', 'List { ParcelCard(item) }': 'ParcelCard', 'Text("一").cardStyle()': '.cardStyle', 'store.remindAll()': '.remindAll',
    'Button("好") {}.buttonStyle(PrimaryButtonStyle())': 'PrimaryButtonStyle',
  }
  for (const [text, name] of Object.entries(broken)) assert.deepEqual(unknownNames([{ file: 'broken.swift', text: `import SwiftUI\n${text}` }], library, names).map(({ fault }) => /「(.+?)」/.exec(fault)[1]), [name], text)
  assert.deepEqual(unknownNames([{ file: 'other.swift', text: 'import SwiftUI\nimport Lottie\nLottieView(animation: .named("a")).playing()' }], library, names), [])
  console.log(`自我檢查：這裡的 ${here.length} 個檔案沒有誤擋，沒有人寫過的 ${Object.keys(broken).length} 種名稱都找到`)
}
