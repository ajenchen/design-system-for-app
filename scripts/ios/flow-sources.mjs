// What every flow of a product is made of, so that only those are recorded again whose screens can have changed.
//
// A flow has a folder of its own: the one with its flow.json. What is in there counts for that flow, what is in no such
// folder counts for all of them, and what is in the folder of another flow counts when this one names it. A comment changes
// no picture.
import { createHash } from 'node:crypto'
import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { basename, dirname, join, relative } from 'node:path'
import { products, recordings } from './definitions.mjs'
import { app, build, definitions, root, scheme, settings } from './project.mjs'
import { plan as planStates } from './states.mjs'
import { blocksIn, withoutComments, wordsIn, wordsOf } from './swift-names.mjs'

export const recordingsFolder = join(build, 'recordings')
const written = join(recordingsFolder, 'sources.json')

const isIn = (folder, file) => !relative(folder, file).startsWith('..')
const filesIn = (folder) => (existsSync(folder) ? readdirSync(folder, { recursive: true, withFileTypes: true }) : [])
  .filter((entry) => entry.isFile() && !entry.name.startsWith('.')).map((entry) => join(entry.parentPath, entry.name)).sort()
const read = (path) => (path.endsWith('.swift') ? withoutComments(readFileSync(path, 'utf8'), '//+') : readFileSync(path).toString('base64'))

/** The library that is installed. Only its lock tells two builds of one version apart. From which registry it came changes no picture. */
function library() {
  const lock = join(root, 'package-lock.json')
  const entry = existsSync(lock) && JSON.parse(readFileSync(lock, 'utf8')).packages['node_modules/@qijenchen/app-design-system']
  return JSON.stringify(entry ? entry.integrity ?? entry : null)
}

/** The files of the app, and which of its code each flow uses. */
function readApp() {
  const inApp = filesIn(definitions).map((file) => ({ file, text: read(file) }))
  const folders = [...new Set(products.map(({ file }) => dirname(file)))].filter((folder) => folder !== definitions)
  const homeOf = (file) => folders.filter((folder) => isIn(folder, file)).sort((a, b) => b.length - a.length)[0]
  const ofAll = inApp.filter(({ file }) => !homeOf(file) && !file.endsWith('.flow.json'))

  const blocks = inApp.filter(({ file }) => file.endsWith('.swift') && homeOf(file)).flatMap(({ file, text }) => blocksIn(file, text))
  const types = new Set(blocks.filter(({ kind, name }) => name && kind !== 'extension').map(({ name }) => name))
  const byWord = Map.groupBy(blocks.flatMap((block) => wordsOf(block, types).map((word) => ({ word, block }))), ({ word }) => word)
  const flows = products.map(({ file, name }) => {
    const home = homeOf(file)
    const own = inApp.filter((one) => one.file === file || (home && homeOf(one.file) === home && !one.file.endsWith('.flow.json')))
    const used = new Set(blocks.filter((block) => own.some((one) => one.file === block.file)))
    for (const block of used) {
      for (const word of wordsIn(block.text)) {
        for (const { block: other } of byWord.get(word) ?? []) if (!other.isPrivate || other.file === block.file) used.add(other)
      }
    }
    return { name, home, own, used: blocks.filter((block) => used.has(block)) }
  })
  return { ofAll, flows }
}

/** The Swift of every flow, by its name. Without a folder of its own a flow is made of everything that no other flow has. */
export function swiftOfFlows() {
  const { ofAll, flows } = readApp()
  const shared = ofAll.filter(({ file }) => file.endsWith('.swift'))
  return new Map(flows.map(({ name, home, used }) => [name, (home ? used : [...shared, ...used]).map(({ text }) => text).join('\n')]))
}

/** All recordings of the product, each with its device and a fingerprint of what it shows. */
export function sourcesOfFlows() {
  const { ofAll, flows } = readApp()
  const tests = filesIn(`${definitions}UITests`).map((file) => ({ file, text: file.endsWith('.swift') ? readFileSync(file, 'utf8') : '' }))
  const namesFlow = ({ text }) => products.some(({ name }) => text.includes(`"${name}"`))
  const shared = [
    library(), JSON.stringify(settings.language ?? null),
    read(join(root, app, `${scheme}.xcodeproj/project.pbxproj`)),
    ...ofAll.map(({ file, text }) => relative(root, file) + text),
    ...tests.filter((one) => !namesFlow(one)).map(({ text }) => text),
  ]
  const states = planStates()
  const textsOf = new Map(flows.map(({ name, own, used }) => [name, [
    ...shared, ...own.map((one) => basename(one.file) + one.text), ...tests.filter(({ text }) => text.includes(`"${name}"`)).map(({ text }) => text),
    ...used.map(({ text }) => text),
  ]]))
  return recordings.map(({ name, flow, device, graph }) => {
    const taken = states[name] ?? []
    const all = createHash('sha256').update([...textsOf.get(flow), ...taken].join('\0')).digest('hex').slice(0, 16)
    return { name, flow, device, all, screens: Object.keys(graph.nodes).length + taken.length }
  })
}

/** What the recordings in this folder were made of. */
export const recordedSources = (file = written) => (existsSync(file) ? JSON.parse(readFileSync(file, 'utf8')) : {})
export const writtenSources = written
/** Those that nobody has recorded, or whose code has changed since. */
export const outdated = (all = sourcesOfFlows(), before = recordedSources()) => all.filter(({ name, all: now }) => before[name]?.all !== now)
