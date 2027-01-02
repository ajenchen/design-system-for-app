// Finds a name in the Swift of an app that nobody made: it is not one of iOS, not one of the library, and the app does not
// declare it. Who writes without a Mac would hear of it only when the app is built there. The names of iOS are read from
// the index of Apple's documentation and kept in build/ for a month. Without a network nothing is compared, and the check
// says so. A file that imports something else is left alone, because its names are not known here. Whether the
// thing before the dot has the name is for the compiler.
//
//   node scripts/ios/apple-names.mjs     reads Apple's index again into look.json
//
// check-app.mjs uses the rest, and check-app-selftest.mjs has names that nobody made.
import { existsSync, mkdirSync, readdirSync, readFileSync, statSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { bare, namesFrom, swiftIn } from './library-calls.mjs'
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
const all = (text, pattern) => [...text.matchAll(pattern)].map(([, name]) => name)

/** What these files declare, with the labels, because a value that is given as a closure is called by its label. */
const declared = (texts) => new Set(texts.flatMap((text) => [
  ...all(text, /\b(?:struct|class|enum|actor|protocol|typealias|associatedtype|func|var|let|case|macro)\s+`?(\w+)/g),
  ...all(text, /(\w+)\s*:/g), ...all(text, /[<,]\s*(\w+)\s*(?=[:>,])/g), ...all(text, /\b(?:let|var)\s+\(([\w\s,]+)\)/g).flatMap((names) => names.match(/\w+/g)),
  // A line may have more than one. What a condition compares is no name.
  ...[...text.matchAll(/(?<![(,]\s*|\b(?:if|guard|while|case)\s+)\b(?:let|var|case)\s+(?=[`\w])/g)].flatMap(({ index, 0: found }) => namesFrom(text, index + found.length)),
]))

/** The names of iOS, or nothing where Apple cannot be reached. */
export async function namesOfApple() {
  if (existsSync(file) && Date.now() - statSync(file).mtimeMs < 30 * 24 * 60 * 60 * 1000) return JSON.parse(readFileSync(file, 'utf8'))
  const names = new Set()
  // The title of a page is the declaration, or the name of a type.
  const visit = ({ title = '', children = [] }) => {
    const [, name] = /^(?:static |class |mutating |prefix |postfix )*(?:func|var|let|case) `?(\w+)/.exec(title) ?? /^[@#]?(?:[A-Z]\w*\.)*([A-Z]\w*)$/.exec(title) ?? []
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

/** Stands in those groups and changes nothing itself: it groups, names, measures or passes on. What is in it is looked at. */
const passesOn = new Set([
  'Group', 'AnyShapeStyle', 'ProposedViewSize', 'LayoutValueKey', 'layoutValue', 'LayoutSubview', 'LayoutSubviews', 'ContainerValueKey', 'ContainerValues', 'containerValue',
  'Subview', 'SubviewsCollection', 'GeometryProxy', 'CoordinateSpace', 'NamedCoordinateSpace', 'coordinateSpace', 'LocalizedStringKey',
])

/** What of iOS changes how something looks, by Apple's own groups. look.json has it, so that a check without a network knows it. */
async function lookOfApple() {
  const answer = await fetch('https://developer.apple.com/tutorials/data/index/swiftui', { signal: AbortSignal.timeout(20_000) })
  const names = new Set()
  const visit = ({ title = '', type, path = '', deprecated, children = [] }, groups) => {
    const modifier = /^func (\w+)/.exec(title)?.[1]
    if (!deprecated && type === 'method' && path.startsWith('/documentation/swiftui/view/') && lookGroups.modifiers.includes(groups.at(-1)) && modifier) names.add(modifier)
    if (!deprecated && ['struct', 'class', 'protocol', 'enum'].includes(type) && lookGroups.types.includes(groups[0]) && /^[A-Z]\w+$/.test(title)) names.add(title)
    // `.linearGradient(…)` is a `LinearGradient`, and every `Color` has a `.gradient`.
    const gradient = /^(?:static func (?=.* -> \w+Gradient$)|var (?=\w+: AnyGradient$))(\w+)/.exec(title)?.[1]
    if (!deprecated && gradient) names.add(gradient)
    for (const one of children) visit(one, ['collection', 'groupMarker'].includes(type) ? [...groups, title] : groups)
  }
  for (const one of (await answer.json()).interfaceLanguages.swift) visit(one, [])
  return `[\n${[...names].filter((name) => !passesOn.has(name)).toSorted().map((name) => `  "${name}"`).join(',\n')}\n]\n`
}

/** What Xcode makes of the colours, pictures and texts of a folder, such as `.brandGreen` of BrandGreen.colorset. */
export function namesOfAssets(folder) {
  const made = (text) => text.split(/[^A-Za-z0-9]+/).filter(Boolean).map((part, index) => (index === 0 ? part[0].toLowerCase() : part[0].toUpperCase()) + part.slice(1)).join('')
  return readdirSync(folder, { recursive: true }).flatMap((file) => {
    const [, name, kind] = /([^/\\]+)\.(colorset|imageset|symbolset|xcstrings)$/.exec(file) ?? []
    if (kind === 'xcstrings') return Object.keys(JSON.parse(readFileSync(join(folder, file), 'utf8')).strings ?? {}).map(made)
    return name ? [made(name), made(name).replace(/(?:Color|Image)$/, '')] : []
  })
}

/**
 * Every name in these files that is nobody's.
 * @param names What `namesOfApple` gives, and what Xcode makes of the files of the app.
 * @param library The folder with the Swift files of the library. Beside it is what records the app.
 */
export function unknownNames(files, library, names) {
  // Swift makes the first ones itself, and `observe` stands in no list of Apple.
  const known = new Set(['Self', 'self', 'init', 'CodingKeys', 'module', 'observe', ...names, ...declared(swiftIn(join(library, '..')).map(({ text }) => bare(text)))])
  const texts = files.map((one) => ({ ...one, text: bare(one.text) }))
  const own = declared(texts.map(({ text }) => text))
  const modules = new Set(['appdesignsystem', 'specrecorder', ...frameworks])
  return texts.filter(({ text }) => all(text, /^\s*(?:@\w+(?:\([^)]*\))?\s+)*import\s+(?:(?:struct|class|enum|func)\s+)?(\w+)/gm).every((name) => modules.has(name.toLowerCase())))
    .flatMap(({ file: name, text }) => [...text.matchAll(/(?<![\w.#`])([A-Z]\w*)\s*(?=[({.<])|(?<!\.)\.([a-z]\w*)/g)]
      .filter(([, type, member]) => !known.has(type ?? member) && !own.has(type ?? member))
      .map((found) => ({ file: name, index: text.slice(0, found.index).split('\n').length - 1, fault: `iOS 和元件庫都沒有「${found[1] ?? `.${found[2]}`}」，app 裡也沒有寫它` })))
}

const look = new URL('./look.json', import.meta.url)
/** Whether look.json still has what Apple's index has. Needs a network. */
export const isLookOfToday = async () => readFileSync(look, 'utf8') === await lookOfApple()
if (process.argv[1]?.endsWith('apple-names.mjs')) writeFileSync(look, await lookOfApple())
