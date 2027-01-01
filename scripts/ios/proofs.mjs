// The names that a specification can give as a proof: the measures, the UI tests, and the screens
// recorded of Apple's own apps.
import { readdirSync, readFileSync } from 'node:fs'
import { basename, dirname, join } from 'node:path'
import { devices } from '../../apps/template/src/ios/graph.ts'
import { recordings as pages } from './definitions.mjs'
import { readMeasures } from './measures.mjs'
import { definitions } from './project.mjs'

const folder = join(dirname(definitions), `${basename(definitions)}UITests`)
const tests = readdirSync(folder, { recursive: true }).filter((file) => file.endsWith('.swift'))
  .map((file) => ({ name: basename(file, '.swift'), code: readFileSync(join(folder, file), 'utf8') }))

/** `testName`, or `File.testName`. */
export function hasTest(name) {
  const [test, file] = name.split('.').reverse()
  return tests.some((one) => (!file || one.name === file) && one.code.includes(`func ${test}(`))
}

const measures = new Map(readMeasures().map((measure) => [measure.id, measure]))
export const hasMeasure = (name) => measures.has(name)

const all = (text, pattern) => [...text.matchAll(pattern)].map(([, found]) => found)
/** On which devices a test runs: it gives them to what skips it on the others, or its file says it. */
const devicesOfTest = (code, name) => {
  const text = code.split(/^(?=.*\bfunc )/m).find((one) => one.includes(`func ${name}(`))
  const [given] = all(text, /\b(?:devices|on): \[([^\]]*)\]/g)
  return given === undefined ? devicesIn(code)
    : new Set([...(/\biphone: false\b/.test(text) ? [] : ['iphone']), ...all(given, /"([^"]+)"/g)])
}
/** On which devices a file is run: it says it where it says how to record it. Without devices that is an iPhone. */
const devicesIn = (code) => {
  const lines = all(code, /Record now: \S+(?: on)?(.*)/g)
  return new Set(lines.length === 0 ? ['iphone'] : lines.flatMap((line) => line.split(/\s+/).filter((one) => one in devices || one === 'duo-half')
    .concat(/\S/.test(line) ? [] : ['iphone'])))
}
/** What a function shoots of the app that it, or another function of the file, has started: `calendar-new`. */
const shown = tests.map(({ code }) => {
  const cases = all(code, /^\s*case (\w+ = "[^"]*"(?:, \w+ = "[^"]*")*)$/gm).flatMap((line) => all(line, /(\w+) = /g))
  const functions = code.split(/^(?=.*\bfunc )/m).map((text) => {
    // A name can be made of a value: then it is a number, a case of an enum, or one of the words in the function or where it is called.
    const calls = all(code, new RegExp(`(?<!func )\\b(${/func (\w+)/.exec(text)?.[1]}\\(.*)`, 'g')).join('\n')
    const value = `(?:${['\\d+', ...cases, ...all(text + calls, /"([a-z][\w-]*)"/g)].join('|')})`
    const pattern = (name) => name.split(/\\\(.*?\)+/).join(value)
    return {
      apps: all(text, /\bSystemApp(?:\.start)?\(\s*"([^"]+)"/g).map(pattern),
      pages: all(text, /\bshoot(?:Down|AtOnce)?\((?:app, )?("[^"]+"|[a-z][\w.]*)[^:]/g)
        .map((name) => name.startsWith('"') ? pattern(name.slice(1, -1)) : value),
    }
  })
  const helpers = functions.filter(({ apps }) => apps.length === 0).flatMap(({ pages }) => pages)
  const screens = functions.flatMap(({ apps, pages }) => apps.flatMap((app) => [...pages, ...helpers].flatMap((page) => [`${app}-${page}`, page])))
  return {
    walks: new Set(all(code, /recorded (system-screens-[\w-]+)/g)),
    screen: new RegExp(screens.length > 0 ? `^(?:${[...new Set(screens)].join('|')})(?:-\\d+)?$` : '(?!)'),
    devices: devicesIn(code),
  }
})
const asked = new Map()
function showing(name) {
  if (!asked.has(name)) asked.set(name, shown.filter(({ walks, screen }) => walks.has(name) || (name.includes('-') && screen.test(name))))
  return asked.get(name)
}
/** `calendar-new`, a screen of an app of Apple, or `system-screens-calendar`, all of that app. */
export const hasScreen = (name) => showing(name).length > 0

/** Whether the comment directly above this line of Swift names something that shows it in iOS. */
export function hasProof(lines, index) {
  let at = index
  while (/^\s*\/\//.test(lines[at - 1] ?? '')) at -= 1
  return [...lines.slice(at, index).join(' ').matchAll(/`([\w.-]+)`/g)]
    .some(([, name]) => hasMeasure(name) || hasTest(name) || hasScreen(name))
}

/** The devices on which an example is recorded, or a walk through an app of Apple. */
const devicesOfPage = ({ example, screen = example }) => {
  const isPage = (page) => pages.some(({ name }) => name === page)
  const named = Object.keys(devices).findLast((device) => devices[device].suffix && example.endsWith(devices[device].suffix))
  if (named && isPage(example)) return [named]
  const own = Object.keys(devices).filter((device) => isPage(example + devices[device].suffix))
  return own.length > 0 ? own : showing(screen).flatMap((one) => [...one.devices])
}
/** The devices on which a proof was taken. A measure needs both of its sides on the same one. */
export function devicesOfProof({ kind, what }) {
  if (kind === '實測') {
    const { ios, ours } = measures.get(what) ?? {}
    return ios ? devicesOfPage(ios).filter((device) => devicesOfPage(ours).includes(device)) : []
  }
  if (kind === '測試') {
    const [test, file] = what.split('.').reverse()
    return tests.filter((one) => (!file || one.name === file) && one.code.includes(`func ${test}(`)).flatMap(({ code }) => [...devicesOfTest(code, test)])
  }
  return devicesOfPage({ example: what })
}

const spoken = [
  { says: /摺起來的 iPhone Duo/, any: ['duo-folded'] }, { says: /打開的 iPhone Duo|iPhone Duo 打開/, any: ['duo'] },
  { says: /iPhone Duo/, any: ['duo', 'duo-folded', 'duo-half'] }, { says: /iPad(?!OS)/, any: ['ipad'] }, { says: /iPhone(?! Duo)/, any: ['iphone'] },
  { says: /寬螢幕|兩欄/, any: ['ipad', 'duo'] },
]
/** The proofs that a text names: measures, tests, screens of iOS and examples. */
export const proofsIn = (text) => [...text.matchAll(/[a-zA-Z][\w-]+(?:\.test\w+)?/g)].flatMap(([what]) => {
  if (hasMeasure(what)) return [{ kind: '實測', what }]
  if (/^(?:\w+\.)?test[A-Z]/.test(what)) return hasTest(what) ? [{ kind: '測試', what }] : []
  return devicesOfPage({ example: what }).length > 0 ? [{ kind: '畫面', what }] : []
})
/** The devices that a rule speaks of and none of its proofs shows. */
export const unseenDevices = (text, seen) => spoken.filter(({ says, any }) => says.test(text) && !any.some((device) => seen.includes(device)))
  .map(({ says }) => says.exec(text)[0])
