#!/usr/bin/env node
// Decides what has to be recorded again, because Macs in the cloud are few and a recording takes seconds per screen.
//
//   node scripts/ios/plan-recordings.mjs plan      compares the sources with the newest recordings of this branch (or main)
//                                                  and shares what changed between the machines
//   node scripts/ios/plan-recordings.mjs merge     puts the new recordings over the earlier ones
//   node scripts/ios/plan-recordings.mjs check     fails when build/recordings shows something else than the code here. The
//                                                  package with the pictures of a release has to show this very code
//   node scripts/ios/plan-recordings.mjs cost <file …>   how many recordings a change in these files makes out of date
//   node scripts/ios/plan-recordings.mjs --selftest      changes a few files in memory, and fails when the wrong ones are
//
// A recording is out of date when the Swift code that it shows has changed: its own, that of a component or of a shared file
// that is used there, or something that everything uses, such as the recorder. A comment changes nothing. A test runs only
// together with its page, so that one is out of date too when the test has changed, and until it passes when it failed. The most
// urgent ones come first, and what is finished stays when a run is cancelled, so a newer commit can always take over.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { appendFileSync, cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { basename, dirname, join, relative } from 'node:path'
import { devices, devicesOf, isOnlyForTests } from '../../apps/template/src/ios/graph.ts'
import { products, recordings, root, sets } from './definitions.mjs'
import { download, logsOf, newestRecordings } from './fetch-recordings.mjs'
import { picturesSince, sinceIn, writeSince } from './since.mjs'
import { plan as planStates } from './states.mjs'
import { blocksIn, filled, quoted, testsOf, withoutComments, wordsIn, wordsOf } from './swift-names.mjs'

const build = join(root, 'build')
const previousFolder = join(build, 'previous')
const logsFolder = join(build, 'logs')
const planFile = join(build, 'plan.json')
const target = join(build, 'recordings')

/** What stands behind the last line of a declaration changes no picture. */
const hash = (texts) => createHash('sha256').update(texts.map((text) => text.trimEnd()).join('\0')).digest('hex').slice(0, 16)
const read = (path) => readFileSync(path, 'utf8')
const files = (folder) => readdirSync(join(root, folder), { recursive: true, withFileTypes: true })
  .filter((entry) => entry.isFile() && /\.(swift|xcstrings)$/.test(entry.name))
  .map((entry) => join(entry.parentPath, entry.name)).sort()

/** The words that a recording can show: those of the language it is made in. The words of another language change no picture. */
const { language = 'zh-Hant-TW' } = JSON.parse(read(join(root, 'app-design-system.json')))
function seenWords(text) {
  const { sourceLanguage, strings } = JSON.parse(text)
  return JSON.stringify(Object.entries(strings).map(([key, { localizations = {} }]) => [key,
    Object.entries(localizations).filter(([one]) => one === sourceLanguage || language.startsWith(one))]))
}

/** The files that a plan depends on. */
const counted = new Set()
/** The code of a file. `changes` holds other texts for some files, to ask what a change in them would cost. */
const reader = (changes) => {
  const texts = new Map()
  return (path) => {
    if (!texts.has(path)) {
      counted.add(relative(root, path))
      const text = changes.get(relative(root, path)) ?? read(path)
      texts.set(path, path.endsWith('.swift') ? withoutComments(text, '//+') : path.endsWith('.sh') ? withoutComments(text, '#(?!!)')
        : path.endsWith('.xcstrings') ? seenWords(text) : text)
    }
    return texts.get(path)
  }
}

/** With `-ours` behind it a page of a fault of iOS has our way in it. Both are one line of the list. */
const inList = (id) => `"${id.replace(/-ours$/, '')}"`
/** The list of the examples without the lines of the others. */
const listOf = (text, id) => text.replace(/^( +)switch id \{\n([\s\S]*?)^\1\}/gm, (all, indent, list) => list.split(new RegExp(`^(?=${indent}(?:case|default))`, 'm'))
  .filter((one) => !one.trimStart().startsWith('case') || one.slice(0, one.indexOf(':')).includes(inList(id))).join(''))

/** The version of iOS that draws every recording. */
const iOSFile = 'scripts/ios/ios-version'

/** How the recorder gets into the states that a recording shows. A setting of the app, such as mirrored, needs no step. */
const statesFile = 'Sources/SpecRecorderTesting/ScreenStates.swift'
/** What only the tests of an app use. It counts as little as the one of the catalog alone, Finding.swift. */
const forTests = 'Sources/SpecRecorderTesting/ForTests.swift'
function stepsInto(taken, text) {
  const [, before, cases, after] = /^([\s\S]*? {8}switch state \{\n)([\s\S]*?)(^ {8}\}\n[\s\S]*)$/m.exec(text)
  const steps = cases.split(/^(?= {8}case )/m).filter((one) => !/: break\s*$/.test(one) && taken.some((state) => one.slice(0, one.indexOf(':')).includes(`.${state}`)))
  return steps.length > 0 ? [before, ...steps, after] : []
}

/**
 * The tests of a file, each with the recordings it waits for and the code that it is made of here. What other files use too, such
 * as Finding.swift, does not count: everything would be recorded again, and what it repairs runs anyway, because it had failed.
 * A test runs when the first page that it opens is recorded, so that one is out of date too when another of them has changed.
 */
function testsIn(file, text, pages) {
  const names = Object.keys(pages)
  const textsIn = (part) => [...part.matchAll(quoted)].map(([, one]) => one)
  return testsOf(file, text).map(({ name: test, code }) => {
    const said = new Set(textsIn(code).map((one) => one.toLowerCase().replace('/', '-')))
    const recordings = [...code.matchAll(/((?:^ *let \w+ = ".*"\n)?)^.*\bskipUnlessWanted\((.+?), in: (.*)$/gm)].flatMap(([, above, name, where]) => {
      // `"undo-\(example)"` is made of what the test says somewhere, and so is a name that a helper is given as a whole.
      const forms = textsIn(above + name).map((one) => filled(one, '(.+?)'))
      const form = RegExp(`^(?:${forms.join('|') || '(.+)'})$`)
      const order = [...said]
      const found = Object.entries(devices).filter(([device]) => (device === 'iphone' ? !where.includes('iphone: false') : said.has(device)))
        .flatMap(([, { suffix }]) => names.flatMap((one) => {
          const words = one.endsWith(suffix) && form.exec(one.slice(0, one.length - suffix.length))?.slice(1).filter(Boolean)
          return words && words.every((word) => said.has(word)) ? [{ one, at: Math.max(...words.map((word) => order.indexOf(word))) }] : []
        }).sort((a, b) => a.at - b.at).map(({ one }, index, all) => ({ name: one, others: index > 0 ? [] : all.slice(1).map(({ one: name }) => pages[name].all) })))
      // Nothing else would say so: five of ItemHeader were not run for days.
      if (found.length === 0) throw Error(`${test} in ${basename(file)} waits for what is no recording`)
      return found
    })
    return { test: `${basename(file, '.swift')} ${test}`, recordings: new Map(recordings.map(({ name, others }) => [name, hash([code, ...others])])) }
  })
}

/**
 * Whether a recording shows something else than the code now: other code, or a state or a test of its page is another or is
 * missing. One too many is no fault. The earliest do not say what their tests were, nor what else they show.
 */
const isOld = (before, now) => before?.all !== now.all || (before.also ?? now.also) !== now.also || [[before.states, now.states], [before.tests ?? now.tests, now.tests]]
  .some(([then, today]) => Object.entries(today).some(([name, code]) => then?.[name] !== code))

/** What the next runs have to know when this one does not get to a recording: that a test of its page failed, and what it showed. */
const remembered = (before, now, failed) => Object.fromEntries(Object.entries(before).map(([name, print]) =>
  [name, { ...print, ...(failed.includes(name) && { all: 'failed' }), tests: print.tests ?? now[name]?.tests, also: print.also ?? now[name]?.also }]))

let states
function sources(changes = new Map()) {
  const code = reader(changes)
  const library = files('Sources/AppDesignSystem')
  const app = files('Catalog/Catalog/App').filter((file) => !['ExampleSets.swift', 'Products.swift'].includes(basename(file)))
  const productFiles = files('Catalog/Catalog/Products')
  const registry = code(join(root, 'Catalog/Catalog/App/Products.swift'))
  const tests = files('Catalog/CatalogUITests')

  // An example can show a page of a product.
  const blocks = [...library, ...files('Catalog/Catalog/Components'), ...productFiles, ...app.filter((file) => basename(file) === 'SampleData.swift')]
    .filter((file) => file.endsWith('.swift')).flatMap((file) => blocksIn(file, code(file)))
  const types = new Set(blocks.filter(({ kind, name }) => name && kind !== 'extension').map(({ name }) => name))
  const lists = new Map()
  const byWord = new Map()
  // What nobody can name counts for everybody.
  const nameless = []
  for (const block of blocks) {
    if (block.kind === 'enum' && /: ExampleSet\b/.test(block.text)) {
      lists.set(basename(dirname(block.file)), block)
      continue
    }
    const words = wordsOf(block, types)
    if (words.length === 0 && block.kind) nameless.push(block)
    for (const word of words) byWord.set(word, [...(byWord.get(word) ?? []), block])
  }
  // The texts of a component have its name, those that several use the name of the folder Common.
  const words = new Map(library.filter((file) => file.endsWith('.xcstrings')).map((file) => [basename(file, '.xcstrings'), file]))
  const shared = [
    ...nameless.map(({ text }) => text),
    ...[
      ...app.filter((file) => basename(file) !== 'SampleData.swift'),
      ...files('Sources').filter((file) => file.includes('/SpecRecorder') && ![statesFile, forTests].some((one) => file.endsWith(one))),
      ...tests.filter((file) => basename(file) === 'ExampleTests.swift'),
    ].map(code),
    // Photos in the library are seen only where somebody chooses one, and the list of states is the same from wherever it comes.
    // hinge.m only turns and folds the phone, and a recording fails when the phone does not stand as it should.
    code(join(root, 'scripts/ios/record.sh')).replace(/^.*(?:\/add-photos\.sh|\bnode\(\)).*\n/gm, ''),
    // iOS draws most of what a recording shows, so with another one all of them are recorded again, at once.
    code(join(root, iOSFile)),
  ]

  /** The declarations that a text of this file names. */
  const namedIn = (text, file) => [...wordsIn(text)].flatMap((word) => byWord.get(word) ?? []).filter((one) => !one.isPrivate || one.file === file)
  const known = new Map()
  const isOfProduct = ({ file }) => productFiles.includes(file)
  /** The same, and all that they name in turn: with what a product names, or without the products. */
  const used = (starts, withProducts) => {
    const found = new Set(starts.filter((one) => withProducts || !isOfProduct(one)))
    for (const block of found) {
      if (!known.has(block)) known.set(block, namedIn(block.text, block.file))
      for (const one of known.get(block)) if (withProducts || !isOfProduct(one)) found.add(one)
    }
    return blocks.filter((block) => found.has(block))
  }
  /** The colours and photos of the catalog, its name in the bar of an iPad, and its language. */
  const resources = [
    ...readdirSync(join(root, 'Catalog/Catalog/Assets.xcassets'), { recursive: true, withFileTypes: true }).filter((entry) => entry.isFile())
      .map((entry) => join(entry.parentPath, entry.name)).sort(),
    join(root, 'Catalog/Catalog.xcodeproj/project.pbxproj'),
  ].map(code).concat(language)
  const counts = new Map()
  /** The photos are long, and most pages show the same beside them, so the same is counted once. */
  const withResources = (texts, look) => {
    const key = JSON.stringify([texts, look])
    if (!counts.has(key)) counts.set(key, hash([...texts, ...resources, ...look]))
    return counts.get(key)
  }
  /** `own` is what belongs to it, `all` also what it uses, and `also` what it shows of a product and of the whole app. */
  const fingerprint = (own, starts, { isOwn = () => false, look = [] } = {}) => {
    const found = used(starts, false)
    const shown = used(starts, true).filter((one) => !found.includes(one))
    const textsOf = (blocks) => {
      const folders = new Set(blocks.map(({ file }) => basename(dirname(file))))
      return [...words].filter(([name]) => folders.has(name)).map(([, file]) => code(file)).concat(blocks.map(({ text }) => text))
    }
    return {
      own: hash([...own, ...found.filter(isOwn).map(({ text }) => text)]),
      all: hash([...own, ...shared, ...textsOf(found)]),
      also: withResources(textsOf(shown), look),
    }
  }

  const result = {}
  const names = new Map(recordings.map((recording) => [recording.name, recording]))
  states ??= planStates()
  /**
   * What a recording is made of, besides the code: the states that the recorder takes itself. `seconds` is a guess until it
   * has been recorded once: a step of a flow taps, types and waits for the network, an example is only shown again.
   */
  const withStates = (name, print, secondsForScreen) => {
    const taken = states[name] ?? []
    const steps = Object.keys(names.get(name)?.graph.nodes ?? {}).length
    const byState = Object.fromEntries(taken.map((state) => [state, hash(stepsInto([state], code(join(root, statesFile))))]))
    return { ...print, states: byState, screens: steps + taken.length, seconds: steps * secondsForScreen + taken.length * 10 }
  }
  for (const { component, examples: list } of sets) {
    const { file, text } = lists.get(component)
    for (const example of list) {
      const steps = [example.tap, example.press, example.swipe, example.waitFor]
      for (const step of [example.pull, example.thenTap]) if (step) steps.push(step)
      const line = listOf(text, example.id)
      if (!line.includes(inList(example.id))) throw Error(`${component} has no line for ${example.id}, so nothing would make its picture old`)
      const print = fingerprint([line, JSON.stringify(steps)], namedIn(line, file), {
        isOwn: (one) => basename(dirname(one.file)) === component, look: [String(example.fullScreen), String(example.only)],
      })
      for (const device of devicesOf(example)) {
        const name = `${component.toLowerCase()}-${example.id}${device === 'iphone' ? '' : `-${device}`}`
        if (!names.has(name) && !isOnlyForTests(example)) throw Error(`plan-recordings and graph.ts disagree about the name ${name}`)
        result[name] = { ...withStates(name, print, 4), device }
      }
    }
  }
  for (const { file, name: flowName, flow } of products) {
    const folder = dirname(file)
    const test = tests.map(code).filter((text) => text.includes(`"${flowName}"`))
    const starts = registry.split('\n').filter((line) => test.some((text) =>
      [...line.matchAll(/case "([^"]+)"/g)].some((match) => text.includes(`"${match[1]}"`))))
    const own = [...productFiles.filter((path) => !relative(folder, path).startsWith('..')).map(code), ...test, ...starts]
    const print = fingerprint(own, own.flatMap((text) => namedIn(text, folder)))
    for (const device of devicesOf(flow)) {
      const name = `${flowName}${device === 'iphone' ? '' : `-${device}`}`
      if (!names.has(name)) throw Error(`plan-recordings and graph.ts disagree about the name ${name}`)
      result[name] = { ...withStates(name, print, 13), device }
    }
  }
  const ofAll = tests.flatMap((file) => testsIn(file, code(file), result))
  for (const name of Object.keys(result)) result[name].tests = Object.fromEntries(ofAll.filter(({ recordings }) => recordings.has(name)).map(({ test, recordings }) => [test, recordings.get(name)]))
  return result
}

/**
 * Whether the photos of a page came too late for one of its pictures. The recorder takes a page that stands still, and on a busy Mac
 * that was the grey place of a photo, in light and not in dark. An example of loading shows it in every picture.
 */
function isHalfLoaded(folder) {
  const screens = (existsSync(folder) ? readdirSync(folder) : []).filter((name) => name.endsWith('.json') && name !== 'recording.json')
  const waiting = screens.filter((name) => read(join(folder, name)).includes('正在載入照片'))
  return waiting.length > 0 && waiting.length < screens.length
}

/** What the recordings in a folder show. One that is not finished counts as failed, so the next run makes it again. */
const earlier = (folder = previousFolder) => {
  const file = join(folder, 'sources.json')
  const all = existsSync(file) ? JSON.parse(read(file)) : {}
  return Object.fromEntries(Object.entries(all).map(([name, print]) => [name, isHalfLoaded(join(folder, name)) ? { ...print, all: 'failed' } : print]))
}

/**
 * How long each of these recordings of one device took, as the log of its Mac says, with the tests that wait for the same page,
 * and the pages of the tests that failed. `layout-columns-measured` belongs to `layout-columns`. Without those tests two Macs
 * with as much to do on paper took 46 and 22 minutes.
 */
function resultsIn(log, prints, suffix) {
  const names = Object.keys(prints)
  const results = { seconds: {}, failed: [] }
  const pageOf = (recorder) => {
    const own = recorder.slice(0, recorder.length - suffix.length)
    return names.filter((one) => `${own}-`.startsWith(`${one.slice(0, one.length - suffix.length)}-`)).sort((a, b) => b.length - a.length)[0]
  }
  const add = (name, more) => { if (name) results.seconds[name] = (results.seconds[name] ?? 0) + more }
  let opened = []
  let counted = 0
  for (const [, recorder, name, took, test, result, whole] of log.matchAll(/^(?:opening (\S+)|recorded (\S+) in ([\d.]+) s|Test Case '-\[\w+\.(.+)\]' (passed|failed) \(([\d.]+) seconds\))/gm)) {
    if (recorder) opened.push(pageOf(recorder))
    if (name) {
      add(pageOf(name), Number(took))
      counted += Number(took)
    }
    if (!whole) continue
    const waiting = names.filter((one) => prints[one].tests[test])
    const page = waiting.find((one) => opened.includes(one)) ?? waiting[0] ?? opened[0]
    add(page, Number(whole) - counted)
    // An example stands alone: one that fails has no recording, and the others of the same test are right.
    if (result === 'failed' && page && !test.startsWith('ExampleTests')) results.failed.push(page)
    opened = []
    counted = 0
  }
  return results
}

/**
 * The pages that were recorded while one of their tests came to no end: its Mac was stopped before. The picture alone does not
 * say so, and the next run would take the page as done.
 */
const unfinished = (logs, prints) => Object.keys(prints).filter((name) => {
  const shown = logs.filter((log) => log.includes(`\nrecorded ${name} in `))
  const hasEnded = (test) => shown.some((log) => ['passed', 'failed', 'skipped'].some((end) => log.includes(`.${test}]' ${end}`)))
  return shown.length > 0 && !Object.keys(prints[name].tests).every(hasEnded)
})

/** The same of all Macs of the run that made the newest recordings. */
function resultsOfRun(newest, now) {
  rmSync(logsFolder, { recursive: true, force: true })
  const all = { seconds: {}, failed: [] }
  const logs = []
  for (const log of logsOf(newest)) {
    const device = log.name.slice('logs-'.length, log.name.lastIndexOf('-'))
    const folder = join(logsFolder, log.name)
    download(log, folder)
    if (!existsSync(join(folder, 'test.log'))) continue
    logs.push(read(join(folder, 'test.log')))
    const { seconds, failed } = resultsIn(logs.at(-1), Object.fromEntries(Object.entries(now).filter(([, print]) => print.device === device)), devices[device].suffix)
    Object.assign(all.seconds, seconds)
    all.failed.push(...failed)
  }
  all.failed.push(...unfinished(logs, now))
  return all
}

/** The names in their order, each to the machine that has the least to do until then. */
function share(names, count, secondsOf) {
  const machines = Array.from({ length: count }, () => ({ seconds: 0, names: [] }))
  for (const name of names) {
    const next = machines.reduce((one, other) => (other.seconds < one.seconds ? other : one))
    next.names.push(name)
    next.seconds += secondsOf(name)
  }
  return machines
}

/** Into how many parts each device goes when there are so many in all: one more to whichever has the longest. */
function countsFor(seconds, all) {
  const counts = seconds.map(() => 1)
  const longest = () => counts.reduce((one, count, index) => (seconds[index] / count > seconds[one] / counts[one] ? index : one), 0)
  for (let count = counts.length; count < all; count++) counts[longest()]++
  return counts
}

/** When the last of these parts is done. A part that could reach the limit of its Mac does not count as done. */
function minutesFor(parts) {
  const minutes = parts.map(({ seconds }) => seconds / 60).sort((a, b) => b - a)
  if (minutes[0] > 60) return Infinity
  return Math.max(...share(minutes, 5, (one) => one + 11).map((mac) => mac.seconds))
}

/**
 * What each Mac records. GitHub runs five of them at a time, and each needs eleven minutes before it records. So as many parts
 * as are done first: more of them keep each Mac shorter, but pay those minutes again. None is empty: the recorder takes that
 * for everything.
 */
function partsOf(groups, secondsOf) {
  if (groups.length === 0) return []
  const seconds = groups.map(({ names }) => names.reduce((sum, name) => sum + secondsOf(name), 0))
  const ways = Array.from({ length: Math.max(1, 11 - groups.length) }, (_, more) => countsFor(seconds, groups.length + more)
    .flatMap((count, group) => share(groups[group].names, count, secondsOf).filter(({ names }) => names.length > 0)
      .map((part, index) => ({ device: groups[group].device, part: index + 1, ...part }))))
  return ways.reduce((one, other) => (minutesFor(other) < minutesFor(one) ? other : one))
}

function plan() {
  mkdirSync(build, { recursive: true })
  rmSync(previousFolder, { recursive: true, force: true })
  const newest = newestRecordings()
  if (newest) download(newest, previousFolder)
  const now = sources()
  const last = newest ? resultsOfRun(newest, now) : { seconds: {}, failed: [] }
  const before = remembered(earlier(), now, last.failed)
  if (newest) writeFileSync(join(previousFolder, 'sources.json'), JSON.stringify(before, null, 1))
  for (const name of Object.keys(now)) now[name].seconds = last.seconds[name] ?? before[name]?.seconds ?? now[name].seconds
  // First what has no picture, flows before examples because a wrong step only shows while it runs, then what changed
  // itself, then what uses something that changed.
  const flows = new Set(products.map(({ name }) => name))
  const isFlow = (name) => Object.values(devices).some(({ suffix }) => name.endsWith(suffix) && flows.has(name.slice(0, name.length - suffix.length)))
  const urgency = (name) => (!before[name] ? (isFlow(name) ? 0 : 1) : before[name].own !== now[name].own ? 2 : 3)
  const outdated = Object.keys(now).filter((name) => isOld(before[name], now[name]))
    .sort((a, b) => urgency(a) - urgency(b))
  const groups = Object.keys(devices).map((device) => ({ device, names: outdated.filter((name) => now[name].device === device) }))
    .filter(({ names }) => names.length > 0)
  // The longest first. One that begins when the others are nearly done keeps everybody waiting.
  const parts = partsOf(groups, (name) => now[name].seconds)
    .map(({ names: only, ...part }) => ({ ...part, screens: only.reduce((sum, name) => sum + now[name].screens, 0), only }))
    .sort((a, b) => b.seconds - a.seconds)
  writeFileSync(planFile, JSON.stringify(now, null, 1))
  console.log(`${Object.keys(now).length} recordings, ${outdated.length} out of date`)
  for (const { device, part, screens, seconds, only } of parts) console.log(`${device} ${part}, ${screens} screens, ${Math.round(seconds / 60)} minutes: ${only.join(' ')}`)
  const matrix = JSON.stringify(parts.map(({ only, ...part }) => ({ ...part, only: only.join(',') })))
  if (process.env.GITHUB_OUTPUT) {
    appendFileSync(process.env.GITHUB_OUTPUT, `matrix=${matrix}\nprevious=${newest?.id ?? ''}\n`)
  }
}

function merge(build, commit) {
  const [previousFolder, partsFolder, target] = ['previous', 'parts', 'recordings'].map((name) => join(build, name))
  const before = earlier(previousFolder)
  const now = JSON.parse(read(join(build, 'plan.json')))
  rmSync(target, { recursive: true, force: true })
  mkdirSync(target, { recursive: true })
  const kept = {}
  for (const [name, print] of Object.entries(now)) {
    const fresh = join(partsFolder, name)
    const old = join(previousFolder, name)
    // Without this file the recorder did not get to the end.
    if (existsSync(join(fresh, 'recording.json'))) {
      cpSync(fresh, join(target, name), { recursive: true })
      kept[name] = { ...print, commit }
    } else if (existsSync(old) && before[name]) {
      cpSync(old, join(target, name), { recursive: true })
      kept[name] = before[name]
    }
  }
  writeFileSync(join(target, 'sources.json'), JSON.stringify(kept, null, 1))
  // It only spares readers a look, so no fault in it may cost what the Macs have recorded.
  let fault = ''
  try {
    const known = sinceIn(previousFolder)
    writeSince(target, Object.fromEntries(Object.entries(kept).map(([name, { commit }]) =>
      [name, picturesSince(join(target, name), commit, picturesSince(join(previousFolder, name), before[name]?.commit, known[name]))])))
  } catch (error) {
    fault = `\nNo since.json, so whoever reads looks at all of them: ${error.message}`
  }
  const old = Object.keys(kept).filter((name) => isOld(kept[name], now[name]))
  return `${Object.keys(kept).length} of ${Object.keys(now).length} recordings, ${old.length} with an earlier picture${old.length ? ': ' + old.join(' ') : ''}${fault}`
}

/** The recordings that a change of these texts makes out of date. */
function outdatedBy(changes, before = sources()) {
  const now = sources(new Map(changes))
  return Object.keys(before).filter((name) => isOld(before[name], now[name]))
}

/** Every declaration of a file, changed; one more text in a list of texts; one more letter in another file. */
const oneMoreText = (text) => text.replace('"strings" : {', '$& "多一句" : {},')
const changed = (text) => text.includes('"strings" : {') ? oneMoreText(text) : /^(?:\s*\{|\/\/ !)/.test(text) ? `+${text}` : text.replace(/^(?: {4})?\S.*$/gm, '$& /* changed */')

function cost(paths) {
  const before = sources()
  const screensOf = (names) => names.reduce((sum, name) => sum + before[name].screens, 0)
  for (const path of paths) {
    if (!counted.has(path)) {
      console.log(`${path}｜not asked here: no picture depends on it, or the list of the examples does`)
      continue
    }
    const names = outdatedBy([[path, changed(read(join(root, path)))]], before)
    console.log(`${path}｜${names.length} of ${Object.keys(before).length} recordings, ${screensOf(names)} screens`)
  }
}

function selftest() {
  const before = sources()
  const all = Object.keys(before)
  const change = (path, edit) => outdatedBy([[path, edit(read(join(root, path)))]], before)
  const layout = 'Sources/AppDesignSystem/Common/RowLayout.swift'

  assert.deepEqual(change(layout, (text) => `// Another reason.\n${text}`), [])
  const byLayout = change(layout, changed)
  assert.ok(byLayout.includes('itemrow-open-ipad') && !byLayout.some((name) => name.startsWith('slider-')), byLayout.join())
  // What a page gets from `.segmentedBar` is called there without a dot: `barAboveList(…)`.
  assert.ok(change('Sources/AppDesignSystem/Common/BarAboveList.swift', (text) => text.replace('toCard: CGFloat = 35', 'toCard: CGFloat = 36')).includes('segmentedcontrol-views'))
  // What the whole app looks like: its colour, its photos, its name.
  for (const file of ['Assets.xcassets/AccentColor.colorset/Contents.json', '../Catalog.xcodeproj/project.pbxproj']) {
    assert.equal(change(join('Catalog/Catalog', file), changed).length, all.length, file)
  }
  // The list beside a page is one of a product, and the bar of filters above it is shown with it.
  const byProduct = change('Catalog/Catalog/Products/EquipmentLoan/EquipmentDetail.swift', (text) => text.replace('NoSelection(', 'Group {}; NoSelection('))
  assert.ok(byProduct.includes('filterbar-editor-ipad') && !byProduct.includes('filterbar-menu'), byProduct.join())
  assert.deepEqual(change('scripts/ios/record.sh', (text) => `${text}\ntrue\n`), all)
  assert.deepEqual(change(iOSFile, () => '99.9\n'), all)
  // Whoever takes the last declaration of a file away leaves one line less behind the one before it.
  assert.deepEqual(change(layout, (text) => `${text}\n\n`), [])

  const print = (...taken) => ({ all: 'a', states: Object.fromEntries(taken.map((state) => [state, state])), tests: {} })
  assert.deepEqual([isOld(print('end', 'typing'), print('end')), isOld(print('end'), print('end', 'typing')), isOld(undefined, print())], [false, true, true])

  const byTurning = change(statesFile, (text) => text.replace('turn(.landscapeLeft)', 'turn(.landscapeRight)'))
  assert.ok(byTurning.length > 0 && byTurning.length < all.length / 4 && byTurning.every((name) => planStates()[name].includes('landscape')), byTurning.join())

  // A test that has changed, a helper of its file, one of all files, and a page that nobody records.
  const undo = 'Catalog/CatalogUITests/UndoTests.swift'
  const byTest = change(undo, (text) => text.replace('func testWhileSearching() throws {', '$&\n        let changed = true'))
  assert.ok(byTest.length > 0 && byTest.every((name) => name.startsWith('undo-searching')), byTest.join())
  const byHelper = change(undo, (text) => text.replace('skipUnlessWanted("undo-', '_ = true; try $&'))
  assert.ok(byHelper.length > byTest.length && byHelper.every((name) => name.startsWith('undo-')), byHelper.join())
  for (const file of ['Catalog/CatalogUITests/Finding.swift', forTests]) assert.deepEqual(change(file, changed), [])
  // That is only right as long as the recorder itself uses nothing of it.
  const names = [...read(join(root, forTests)).matchAll(/^(?: {4}(?:func|var)|public enum) (\w+)/gm)].map(([, name]) => name)
  const usedIn = (text) => names.filter((name) => RegExp(`(?:[\\w)\\]]\\.|\\b(?=[A-Z]))${name}\\b`).test(withoutComments(text, '//+')))
  const recorder = files('Sources/SpecRecorderTesting').filter((file) => !file.endsWith(forTests)).map(read).join('\n')
  assert.deepEqual([usedIn(recorder), usedIn(`${recorder}\napp.window.tap()\nPhotoLibrary.fill()\n`)], [[], ['window', 'PhotoLibrary']], `${forTests} counts for recordings too`)
  // A fault of iOS and our way around it are one page.
  const byFault = change('Catalog/Catalog/Components/IOSFaults/ChartFaults.swift', changed)
  assert.deepEqual(byFault.sort(), ['iosfaults-chart-height', 'iosfaults-chart-height-ours'])
  // A test that compares a page with the one of iOS opens that one first.
  const byOther = change('Catalog/Catalog/Components/Layout/LayoutExamples.swift', (text) => text.replace('case "rows-swipe": ', '$&Group {} '))
  assert.deepEqual(byOther.sort(), ['layout-rows-swipe', 'layout-rows-swipe-ios'])
  assert.throws(() => change(undo, (text) => text.replaceAll('"searching"', '"nowhere"')), /testWhileSearching in UndoTests.swift waits for/)
  // One that failed stays so until it is recorded again. What does not say what its tests were is not old.
  const { tests, ...earliest } = before['undo-searching']
  const isOldAfter = (...failed) => isOld(remembered(remembered({ page: earliest }, { page: { tests } }, failed), {}, []).page, before['undo-searching'])
  assert.deepEqual([isOldAfter(), isOldAfter('page')], [false, true])

  // The code of one example, the line of one, and a text of a component.
  const [{ file, struct, first, second }] = files('Catalog/Catalog/Components').filter((path) => path.endsWith('Examples.swift')).flatMap((path) => {
    const text = read(path)
    const [one, other] = [...text.matchAll(/^ +case "([\w-]+)": (\w+)\(.*$/gm)].filter(([, , name]) => text.split(new RegExp(`\\b${name}\\b`)).length === 3
      && text.includes(`\nprivate struct ${name}: View {`))
    const name = ([, id]) => `${basename(dirname(path)).toLowerCase()}-${id}`
    return other ? [{ file: relative(root, path), struct: one[2], first: name(one), second: name(other) }] : []
  })
  const onlyFirst = (names) => assert.ok(names.includes(first) && !names.includes(second), `${first}, not ${second}: ${names.join()}`)
  onlyFirst(change(file, (text) => text.replace(`private struct ${struct}: View {`, '$&\n    let changed = true')))
  onlyFirst(change(file, (text) => text.replace(new RegExp(`: ${struct}\\(`), ': Group {} $&')))
  const texts = files('Sources/AppDesignSystem/Resources').find((path) => basename(path) !== 'Common.xcstrings')
  const byText = change(relative(root, texts), oneMoreText)
  assert.ok(byText.length > 0 && byText.length < all.length, byText.join())
  const byEnglish = change(relative(root, texts), (text) => text.replace(/("en" : \{[^}]*"value" : ")/, '$1Another '))
  assert.equal(byEnglish.length, 0, `English words change no picture made in ${language}: ${byEnglish.join()}`)

  const log = `opening tag-hues-duo
recorded tag-hues-duo in 9.5 s, audits 2.0 s
opening tag-long-duo
recorded tag-long-duo in 4.0 s, audits 2.0 s
Test Case '-[CatalogUITests.ExampleTests testExamples]' failed (13.5 seconds).
opening tag-hues-measured-duo
Test Case '-[CatalogUITests.TagTests testHues]' failed (20.0 seconds).
opening list-of-ios-duo
Test Case '-[CatalogUITests.TagTests testAsInTheList]' failed (5.0 seconds).
Test Case '-[CatalogUITests.ListTests testNothing]' skipped (0.1 seconds).`
  const prints = { 'tag-hues-duo': { tests: {} }, 'tag-long-duo': { tests: { 'TagTests testAsInTheList': 'a' } }, 'tag-duo': { tests: {} } }
  assert.deepEqual(resultsIn(log, prints, '-duo'), { seconds: { 'tag-hues-duo': 29.5, 'tag-long-duo': 9 }, failed: ['tag-hues-duo', 'tag-long-duo'] })
  assert.deepEqual(share(['a', 'bbbb', 'c', 'dd', 'e'], 2, ({ length }) => length).map(({ names }) => names.join('')), ['acdde', 'bbbb'])
  assert.deepEqual(countsFor([6000, 1200, 900], 5), [3, 1, 1], 'The longest is shared')
  const times = { a: 1500, b: 1500, c: 1500, d: 1500, e: 2400, f: 2400 }
  const partsWith = (...groups) => partsOf(groups.map(([device, ...names]) => ({ device, names })), (name) => times[name] ?? 0)
  assert.deepEqual(partsWith(['iphone', 'a', 'b', 'c', 'd'], ['duo', 'e'], ['ipad', 'f']).map(({ device, part, names }) => `${device} ${part} ${names.join('')}`),
    ['iphone 1 ac', 'iphone 2 bd', 'duo 1 e', 'ipad 1 f'], 'A sixth part has to wait for a Mac')
  assert.deepEqual(partsWith(['iphone', 'a', 'of a test'], ['duo', 'e']).map(({ names }) => names.join()), ['a,of a test', 'e'], 'Few recordings stay on few Macs, and no part is empty')
  assert.deepEqual(partsWith(), [], 'There is nothing to record')
  assert.equal(minutesFor([{ seconds: 6000 }]), Infinity, 'Nobody waits for a part that is too long')
  const shown = (...ends) => ['\nrecorded tag-hues in 2.0 s', ...ends.map((end) => `Test Case '-[CatalogUITests.TagTests ${end}`)].join('\n')
  const waiting = { 'tag-hues': { tests: { 'TagTests testHues': 'a', 'TagTests testWide': 'b' } }, 'tag-long': { tests: { 'TagTests testLong': 'c' } } }
  const passed = "testHues]' passed"
  assert.deepEqual([["testWide]' skipped"], ["testWide]' started"], []].map((ends) => unfinished([shown(passed, ...ends)], waiting)), [[], ['tag-hues'], ['tag-hues']],
    'A page is done when each of its tests has come to an end')
  provesMerge(print)
  console.log('自我檢查：註解和別種語言的字不算，共用的檔案只算用到它的，一個範例的程式只算那個範例，錄一種狀態的步驟只算錄它的，換一版 iOS 全部都算；每台 Mac 分到的時間照上次實際花的；測試改過、沒過或比的另一頁改了，它的那一頁就再錄，直到過了；圖錄到了、測試沒跑完的也是')
}

/** Three runs: what was recorded before anybody wrote since when, a page that changed in one picture, and one that is not recorded again. */
function provesMerge(print) {
  const folder = mkdtempSync(join(tmpdir(), 'merge-'))
  const put = (path, text) => {
    mkdirSync(dirname(join(folder, path)), { recursive: true })
    writeFileSync(join(folder, path), text)
  }
  const run = (commit, pictures) => {
    for (const [name, text] of Object.entries({ 'recording.json': '{}', ...pictures })) put(`parts/tag-hues/${name}`, text)
    merge(folder, commit)
    const since = sinceIn(join(folder, 'recordings'))
    for (const old of ['previous', 'parts']) rmSync(join(folder, old), { recursive: true, force: true })
    cpSync(join(folder, 'recordings'), join(folder, 'previous'), { recursive: true })
    return Object.values(since).map((one) => Object.entries(one).map(([name, [, commit]]) => `${name} ${commit}`).join())
  }
  try {
    put('plan.json', JSON.stringify({ 'tag-hues': print(), 'tag-long': print() }))
    put('previous/sources.json', JSON.stringify({ 'tag-hues': { all: 'a', commit: 'first' }, 'tag-long': { all: 'a' } }))
    for (const name of ['tag-hues/dark.png', 'tag-hues/standard.png', 'tag-long/standard.png']) put(`previous/${name}`, 'as before')
    assert.deepEqual(run('second', { 'dark.png': 'another', 'standard.png': 'as before' }), ['dark.png second,standard.png first', 'standard.png null'])
    assert.deepEqual(run('third', { 'dark.png': 'another', 'new.png': 'new' }), ['dark.png second,new.png third', 'standard.png null'])
    writeFileSync(join(folder, 'previous/since.json'), '{')
    assert.deepEqual(run('fourth', { 'dark.png': 'another' }), [], 'Nobody knows since when, and the recordings are there')
    assert.deepEqual(Object.keys(earlier(join(folder, 'recordings'))), ['tag-hues', 'tag-long'])
    const isFailed = () => earlier(join(folder, 'recordings'))['tag-long'].all === 'failed'
    const loading = '{"label": "正在載入照片"}'
    put('recordings/tag-long/standard.json', loading)
    assert.ok(!isFailed(), 'An example of loading is finished')
    put('recordings/tag-long/dark.json', '{}')
    assert.ok(isFailed(), 'The photos of the light picture came too late')
  } finally {
    rmSync(folder, { recursive: true })
  }
}

function check() {
  const recorded = earlier(target)
  const outdated = Object.entries(sources()).filter(([name, print]) => isOld(recorded[name], print)).map(([name]) => name)
  console.log(`${outdated.length} recordings in build/recordings are missing, half loaded or older than the code${outdated.length ? `: ${outdated.join(' ')}` : ''}`)
  if (outdated.length) process.exitCode = 1
}

const [command, ...rest] = process.argv.slice(2)
if (command === 'plan') plan()
else if (command === 'merge') console.log(merge(build, process.env.RECORDED_COMMIT))
else if (command === 'check') check()
else if (command === 'cost') cost(rest)
else if (command === '--selftest') selftest()
else throw Error('Say plan, merge, check, cost or --selftest')
