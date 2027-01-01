// Everything that is recorded, read from the definition files next to the Swift code.
import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { basename, dirname, join } from 'node:path'
import {
  byOrder, devicesOf, exampleGraph, exampleName, exampleStoryId, groupsIn, isOnlyForTests, isProof, layoutSet, lineOf, productGraph,
  productName, productStoryId,
} from '../../apps/template/src/ios/graph.ts'
import { definitions, specs } from './project.mjs'

export { root } from './project.mjs'

const paths = existsSync(definitions) ? readdirSync(definitions, { recursive: true }).sort() : []
const find = (ending) => paths.filter((path) => path.endsWith(ending)).map((path) => join(definitions, path))
const read = (path) => {
  try {
    return JSON.parse(readFileSync(path, 'utf8'))
  } catch (error) {
    throw Error(`${path}: ${error.message}`)
  }
}

/** Every page of a component that the app can open. Only the plan of the recordings asks for those of the tests as well. */
export const sets = find('.examples.json').map((file) => ({ file, ...read(file) }))
export const components = sets.map((set) => ({ ...set, examples: set.examples.filter((one) => !isOnlyForTests(one)) }))
export const products = find('.flow.json')
  .map((file) => ({ file, name: basename(file, '.flow.json'), flow: read(file) }))
  .sort(byOrder)

/** The groups of the components in the order of the catalog app. An app that only uses the library has none. */
export const groups = components.length > 0 ? groupsIn(readFileSync(join(definitions, 'App/Catalog.swift'), 'utf8')) : []

/**
 * One entry for each story: the folder of its recording, its address, its screens and what they show, an example or an app.
 * `line` is the story of the first device. The sidebar has that one, and its switch shows the others.
 */
export const recordings = [
  ...components.flatMap((component) => component.examples.flatMap((example) => devicesOf(example).map((device) => ({
    name: exampleName(component.component, example.id, device),
    story: exampleStoryId(component.component, example.id, device),
    graph: exampleGraph(component, example.id, device),
    component: component.component,
    page: exampleName(component.component, example.id),
    isProof: isProof(component, example),
    isOfIOS: component.component === layoutSet || example.id.endsWith('-ios'),
    line: lineOf(component.component, example),
    look: example.look,
    device,
  })))),
  ...products.flatMap(({ file, name, flow }) => devicesOf(flow).map((device) => ({
    name: productName(name, device),
    story: productStoryId(name, device),
    graph: productGraph(flow, device),
    flow: name,
    page: dirname(file),
    line: productStoryId(name, devicesOf(flow)[0]),
    device,
  }))),
]

const parts = {
  flow: { needs: ['title', 'product', 'start', 'nodes', 'journeys'], may: ['devices', 'order', 'settingsOf', 'links', 'without', 'iphone'] },
  step: { needs: ['title', 'detail'], may: ['from', 'action', 'trigger', 'wide'] },
  journey: { needs: ['id', 'title', 'goal', 'path'], may: [] },
}
export const poses = { half: '半摺', upright: '打開直拿', sideways: '摺著橫拿' }
/** One flow of a product is seen in every pose of an iPhone Duo. Its steps have these names. */
export const notHeld = (flows) => {
  const steps = new Set(flows.flatMap(({ flow }) => (flow.devices?.includes('duo') ? Object.keys(flow.nodes) : [])))
  return Object.entries(poses).filter(([step]) => !steps.has(step)).map(([step, what]) => `沒有一條流程走過「${what}」。在 duo 的一條流程裡加一步 ${step}`)
}
/** What a flow lacks or has too much, so that its page would have a hole, or a way that nobody can go. */
export function faultsOfFlow({ name, flow }) {
  const has = (one) => (Array.isArray(one) ? one.length > 0 : one !== undefined && one !== '')
  const shape = (at, one, { needs, may }) => [
    ...needs.filter((key) => !has(one?.[key])).map((key) => `${at}少了 ${key}`),
    ...Object.keys(one ?? {}).filter((key) => ![...needs, ...may].includes(key)).map((key) => `${at}沒有「${key}」這一格`),
  ]
  const { nodes = {}, journeys = [], links = [], start, settingsOf } = flow
  const leads = (from, to) => nodes[to]?.from === from || links.some((link) => link.from === from && link.to === to)
  return [
    ...shape('', flow, parts.flow),
    // What only a phone that folds can do has no iPhone and no iPad.
    ...['ipad', 'duo', 'duo-folded'].filter((device) => !flow.devices?.includes(device) && !flow.without?.[device]?.trim() && flow.iphone !== false).map((device) => `沒有在 ${device} 上走過`),
    ...[start, settingsOf].filter((step) => step && !nodes[step]).map((step) => `沒有「${step}」這個畫面`),
    ...Object.entries(nodes).flatMap(([id, step]) => [
      ...shape(`${id} `, step, parts.step),
      ...(id === start || (nodes[step.from] && has(step.action)) ? [] : [`${id} 要寫從哪個畫面（from）、做什麼（action）來`]),
      ...(!step.trigger || has(step.trigger.name) || step.trigger.frame ? [] : [`${id} 的 trigger 要寫按的東西叫什麼`]),
      ...(!step.wide || Object.keys(step.wide).length > 0 ? [] : [`${id} 的 wide 是空的`]),
    ]),
    ...journeys.flatMap((journey, index) => [
      ...shape(`第 ${index + 1} 條路線`, journey, parts.journey),
      ...(journey.path ?? []).flatMap((step, at, path) => (nodes[step] && (at === 0 ? step === start : leads(path[at - 1], step)) ? [] : [`${journey.title}：走不到「${step}」`])),
    ]),
    ...Object.keys(nodes).filter((id) => journeys.length > 0 && !journeys.some(({ path = [] }) => path.includes(id))).map((id) => `沒有一條路線經過 ${id}`),
  ].map((fault) => `${name}｜${fault}`)
}

/** The code from `start` to the end of the block that opens there. */
function block(code, start) {
  let depth = 0
  for (let index = code.indexOf('{', start); index >= 0 && index < code.length; index += 1) {
    if (code[index] === '{') depth += 1
    if (code[index] === '}' && (depth -= 1) === 0) return code.slice(start, index + 1)
  }
  return code.slice(start)
}

/** The Swift files of a folder. Several checks ask for the same ones for every example. */
const texts = new Map()
function swiftIn(folder) {
  if (!texts.has(folder)) texts.set(folder, readdirSync(folder).filter((name) => name.endsWith('.swift')).map((name) => readFileSync(join(folder, name), 'utf8')))
  return texts.get(folder)
}

/** The example that a test opened to get to a window of iOS: `peoplepicker-ios` for `peoplepicker-ios-chosen`. */
function sceneOf(recording) {
  const start = `ScreenRecorder("${recording}", scene: "`
  const test = swiftIn(`${definitions}UITests`).find((code) => code.includes(start))
  return test ? test.split(start)[1].split('"')[0].replace('/', '-').toLowerCase() : recording
}

const views = new Map()
/** Every view of a folder, with its code. */
function viewsIn(folder) {
  if (!views.has(folder)) views.set(folder, new Map(swiftIn(folder).flatMap((code) => [...code.matchAll(/\bstruct (\w+)/g)].map((match) => [match[1], block(code, match.index)]))))
  return views.get(folder)
}

/** The code that draws one example: the line with its name and every view of the same folder that it shows. */
export function codeOf(recording) {
  const example = sceneOf(recording)
  const file = find('Examples.swift').filter((one) => example.startsWith(`${basename(one, 'Examples.swift').toLowerCase()}-`))
    .sort((a, b) => basename(b).length - basename(a).length)[0]
  if (!file) return ''
  const code = readFileSync(file, 'utf8')
  const id = example.slice(basename(file, 'Examples.swift').length + 1)
  // One line can name several.
  const start = code.search(new RegExp(`case [^:\\n]*"${id}"[^:\\n]*:`))
  if (start < 0) throw Error(`${file} 沒有 ${id}`)
  const parts = [code.slice(start, code.indexOf('\n', start))]
  const shown = viewsIn(dirname(file))
  for (const part of parts) {
    for (const [name, body] of shown) if (new RegExp(`\\b${name}\\b`).test(part) && !parts.includes(body)) parts.push(body)
  }
  return parts.join('\n')
}

/**
 * A new component or flow has no recording until a Mac has run once. That is normal, except for what the library publishes
 * from main. A product says itself when everything has to be there: npm run ios:check -- --release.
 */
export const needsAll = process.argv.includes('--complete') || Boolean(specs && process.env.GITHUB_REF_NAME === 'main')

/**
 * GitHub keeps the recordings of the examples and the flows. The apps of Apple, and what only a test records, stay with whoever
 * asked for them (`Record now: system-screens-calendar`), so what needs those is only listed where they are not.
 */
export const isKept = (screen) => recordings.some(({ name }) => name === screen.split('/')[0])

export function reportMissing(recordings) {
  if (recordings.length === 0) return
  const names = recordings.map(({ name }) => name)
  console.log(`Not recorded yet (${names.length}): ${names.join(', ')}`)
}
