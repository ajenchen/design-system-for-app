// Finds a name after a dot that is not there, though something else has a name like it: a choice that a modifier of iOS
// does not have, as in `.toggleStyle(.checkbox)`, which is one of the Mac, and a member that a type of the app does not
// have, as in `store.hidden`. It needs no network. apple-names.mjs finds the names that nobody has at all.
//
// It says nothing where the Swift does not tell the type in the same file: what a closure gets, what a function gives back,
// a member of a list. A type that takes over something of iOS, such as a view, has members that nobody here knows.
//
//   node scripts/ios/members.mjs     reads the choices again from Apple's documentation into choices.json
import { readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { bare, closing, swiftIn } from './library-calls.mjs'

const choices = new URL('./choices.json', import.meta.url)
const lineOf = (text, at) => text.slice(0, at).split('\n').length - 1

// ── What a modifier takes ─────────────────────────────────────────────────────────────────────────────────────────────

/** The names of the types whose members a modifier takes, by the first argument in Apple's title of it, or nothing. */
function takenBy(modifier, title) {
  const [, generic = '', first = ''] = /^(?:nonisolated )?func \w+(?:<([^>]*)>)?\(([\w.]*\??)[,)]/.exec(title) ?? []
  // One page about several ways to call it names no type: `(_:)`.
  const isOpen = !first ? title.endsWith('(_:)') : generic.split(/[,:]/).map((one) => one.trim()).includes(first)
  if (!isOpen) return first ? [first.replace('?', '')] : undefined
  if (!modifier.endsWith('Style')) return undefined
  // Apple calls the protocol like the modifier, besides these.
  return { foregroundStyle: ['ShapeStyle'], backgroundStyle: ['ShapeStyle'], buttonStyle: ['ButtonStyle', 'PrimitiveButtonStyle'] }[modifier] ?? [modifier[0].toUpperCase() + modifier.slice(1)]
}

/** What every modifier of a view takes after a dot on an iPhone, by Apple's own pages: `{ toggleStyle: ['automatic', …] }`. */
async function choicesOfApple() {
  const data = 'https://developer.apple.com/tutorials/data'
  const read = async (path) => (await fetch(`${data}/${path}`, { signal: AbortSignal.timeout(60_000) })).json()
  const titles = {}
  const members = {}
  const visit = ({ title = '', path = '', children = [] }) => {
    const [, owner] = /^\/documentation\/swiftui\/(.+)\/[^/]+$/.exec(path) ?? []
    const [, method] = /^(?:nonisolated )?func (\w+)/.exec(title) ?? []
    const [, member] = /^(?:static (?:var|let|func)|case) `?(\w+)/.exec(title) ?? []
    if (owner === 'view' && method) (titles[method] ??= new Set()).add(title)
    if (owner && member) (members[owner] ??= []).push({ member, path })
    children.forEach(visit)
  }
  for (const one of (await read('index/swiftui')).interfaceLanguages.swift) visit(one)
  const found = {}
  for (const [modifier, all] of Object.entries(titles)) {
    // An argument with a label or none at all is another way to call it.
    const ways = [...all].filter((title) => !/^[^(]*\((?:\)|[a-z]\w*:)/.test(title)).map((title) => takenBy(modifier, title)?.flatMap((type) => members[type.toLowerCase().replaceAll('.', '/')] ?? []))
    if (ways.length > 0 && ways.every((way) => way?.length > 0)) found[modifier] = ways.flat()
  }
  const pages = [...new Set(Object.values(found).flat().map(({ path }) => path))]
  const onPhone = new Set()
  await Promise.all(Array.from({ length: 24 }, async () => {
    for (let path; (path = pages.pop());) {
      const { metadata } = await read(`${path.slice(1)}.json`)
      if (!metadata.platforms || metadata.platforms.some(({ name, unavailable }) => name === 'iOS' && !unavailable)) onPhone.add(path)
    }
  }))
  const lines = Object.entries(found).map(([modifier, all]) => [modifier, [...new Set(all.filter(({ path }) => onPhone.has(path)).map(({ member }) => member))].toSorted()])
  return `{\n${lines.toSorted(([a], [b]) => (a < b ? -1 : 1)).map(([modifier, all]) => `  "${modifier}": ${JSON.stringify(all)}`).join(',\n')}\n}\n`
}

// ── The types of the app ──────────────────────────────────────────────────────────────────────────────────────────────

/** What a type has from these, and an optional one besides, is in `always`. From anything else of iOS it has more than is written here. */
const plain = new Set(`
  Identifiable Hashable Equatable Codable Encodable Decodable Sendable Comparable CaseIterable RawRepresentable Error LocalizedError
  CustomStringConvertible CodingKey Observable ObservableObject AnyObject String Int Double Character
`.trim().split(/\s+/))
const always = new Set(`
  self init Type id ID hashValue hash rawValue RawValue allCases AllCases description debugDescription localizedDescription errorDescription
  failureReason recoverySuggestion helpAnchor stringValue intValue encode objectWillChange map flatMap
`.trim().split(/\s+/))
/** A binding to a value has these besides the members of the value. */
const ofBinding = new Set(['wrappedValue', 'projectedValue', 'animation', 'transaction'])

const kinds = 'struct|class|enum|actor|protocol|extension'
/** The code of a block without what stands in the brackets in it. */
function outside(block) {
  let out = ''
  for (let at = 0; at < block.length; at += 1) {
    const end = '({['.includes(block[at]) ? closing(block, at) : at
    out += end > at ? block[at] + block.slice(at + 1, end).replace(/[^\n]/g, ' ') + block[end] : block[at]
    at = Math.max(at, end)
  }
  return out
}

/** The type that a value has by what is written behind its name: `: Store?`, `= Store()`. */
function typeBehind(text) {
  const [, written, made] = /^\s*(?::\s*(?:inout\s+)?([A-Z][\w.]*)[?!]?\s*(?=$|[\n,)={}])|=\s*([A-Z][\w.]*)(?=\())/.exec(text) ?? []
  if (!made) return written
  const open = text.indexOf('(')
  // What comes behind that makes it something else.
  return closing(text, open) > 0 && !/^\s*[.?[]/.test(text.slice(closing(text, open) + 1)) && /^[A-Z]/.test(made.split('.').at(-1)) ? made : undefined
}

/** Every type in these files by its full name, with where its blocks are. */
function typesIn(files) {
  const types = new Map()
  const blocks = files.flatMap(({ file, text }) => [...text.matchAll(new RegExp(`((?:@\\w+(?:\\([^)]*\\))?\\s+)*)(?:\\b(?:public|private|fileprivate|internal|final|nonisolated|indirect)\\s+)*\\b(${kinds})\\s+(?!func\\b|var\\b|let\\b)([\\w.]+)([^{};]*)\\{`, 'g'))]
    .map((found) => ({ file, text, start: found.index + found[0].length - 1, end: closing(text, found.index + found[0].length - 1), marks: found[1], kind: found[2], type: found[3], rest: found[4] })))
  for (const block of blocks) {
    const around = blocks.filter((one) => one.file === block.file && one.start < block.start && block.end < one.end)
    block.name = [...around.map(({ type }) => type), block.type].join('.')
    if (!types.has(block.name)) types.set(block.name, { members: new Set(), of: {}, from: new Set() })
    const type = types.get(block.name)
    type.isDeclared ||= block.kind !== 'extension'
    type.isOpen ||= [...block.marks.matchAll(/@(\w+)/g)].some(([, mark]) => !['MainActor', 'Observable', 'available', 'unchecked'].includes(mark))
    const above = block.rest.replace(/^\s*<[^{]*?>(?=\s*(?::|$|where))/, '').replace(/\bwhere\b[\s\S]*/, '')
    for (const [, one] of above.matchAll(/(?<=[:,&]\s*)(?:@\w+\s+)?([A-Z][\w.]*)/g)) type.from.add(one)
    const inner = block.text.slice(block.start + 1, block.end)
    const seen = outside(inner)
    for (const { index, 0: found, 1: word } of seen.matchAll(/\b(let|var|func|case|struct|class|enum|actor|typealias|associatedtype)\s+(?!func\b|var\b|let\b)`?/g)) {
      const line = seen.slice(index + found.length).split('\n')[0]
      // `let a, b: Int` and `case a, b` have more than one name.
      const all = ['let', 'var', 'case'].includes(word) ? line.split(',') : [line]
      for (const one of all) {
        const name = /^\s*`?(\w+)/.exec(one)?.[1]
        if (!name) continue
        const known = word === 'let' || word === 'var' ? typeBehind(inner.slice(index + found.length + line.indexOf(one) + one.indexOf(name) + name.length)) : undefined
        type.of[name] = type.members.has(name) && type.of[name] !== known ? undefined : known
        type.members.add(name)
      }
    }
  }
  return { types, blocks }
}

// ── What is not there ─────────────────────────────────────────────────────────────────────────────────────────────────

/** Every name with its type in a file, by all the places where the file gives the name to something. A name with two is left out. */
function valuesIn(text, typeAt) {
  const found = new Map()
  const add = (name, type) => found.set(name, found.has(name) && found.get(name) !== type ? undefined : type)
  for (const { index, 0: whole, 1: name } of text.matchAll(/\b(?:let|var)\s+(?!\w+\s*\()(\w+)/g)) {
    const behind = text.slice(index + whole.length)
    const line = text.slice(text.lastIndexOf('\n', index) + 1, index)
    // `if let store {` is the one that is there already.
    if (/(?:\b(?:if|guard|while)|,)\s*$/.test(line) && !/\bcase\b/.test(line) && new RegExp(`^\\s*(?:\\{|,|else|=\\s*(?:self\\.)?${name}\\b(?![.(]))`).test(behind)) continue
    const [, environment] = /@Environment\(([A-Z][\w.]*)\.self\)[^\n]*$/.exec(line) ?? []
    const type = environment ?? typeBehind(behind)
    add(name, type && typeAt(type, index))
  }
  // What a function takes. In a call the value behind the label is no type.
  for (const { index, 1: name, 2: type } of text.matchAll(/(?<=[(,]\s*(?:@\w+\s+)*(?:\w+\s+)?)(\w+)\s*:\s*(?:inout\s+)?((?:some |any |@\w+ |\[|\()*[A-Z][\w.<>[\]: ]*[?!]?)\s*(?=[,)=])/g)) {
    if (/^[A-Z][\w.]*[?!]?$/.test(type) && /^[a-z]/.test(type.split('.').at(-1))) continue
    add(name, /^[A-Z][\w.]*[?!]?$/.test(type) ? typeAt(type.replace(/[?!]$/, ''), index) : undefined)
  }
  const others = [/\{\s*([^{}\n=;]*?)\bin\b/g, /\bfor\s+([^{}\n]*?)\bin\b/g, /\b(?:let|var)\s*(?:\.\w+)?\s*\(([^)]*)\)/g]
  for (const pattern of others) for (const [, names] of text.matchAll(pattern)) for (const name of names.match(/\w+/g) ?? []) add(name, undefined)
  return found
}

const inLibrary = 'the library: '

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
 * Every member in these files that is not where it is looked for.
 * @param library The folder with the Swift files of the library.
 * @param assets What `namesOfAssets` gives.
 */
export function faultsInMembers(files, library, assets = []) {
  const all = files.map(({ file, text }) => ({ file, text: bare(text) }))
  const { types, blocks } = typesIn([...all, ...swiftIn(library).map(({ file, text }) => ({ file: inLibrary + file, text: bare(text) }))])
  const own = new Set(blocks.filter(({ file, kind }) => !file.startsWith(inLibrary) && kind !== 'extension').map(({ name }) => name))
  const taken = JSON.parse(readFileSync(choices, 'utf8'))
  const added = new Set([...assets, ...[...types.values()].filter(({ isDeclared }) => !isDeclared).flatMap(({ members }) => [...members])])
  const functions = new Set(all.flatMap(({ text }) => [...text.matchAll(/\bfunc\s+(\w+)/g)].map(([, name]) => name)))

  /** All members of a type, or nothing where it has more than is written here. */
  const membersOf = (name, before = []) => {
    const type = types.get(name)
    if (type.isOpen || before.includes(name)) return undefined
    const members = [...type.members]
    for (const from of type.from) {
      if (!types.get(from)?.isDeclared && !plain.has(from)) return undefined
      const more = types.has(from) ? (types.get(from).isDeclared ? membersOf(from, [...before, name]) : types.get(from).members) : []
      if (!more) return undefined
      members.push(...more)
    }
    return new Set(members)
  }

  return all.flatMap(({ file, text }) => {
    const faults = []
    const say = (at, fault) => faults.push({ file, index: lineOf(text, at), fault })
    for (const { index, 1: modifier, 2: choice } of text.matchAll(/\.(\w+)\(\s*\.([a-z]\w*)/g)) {
      if (taken[modifier] && !functions.has(modifier) && !taken[modifier].includes(choice) && !added.has(choice) && choice !== 'init') say(index, `在 iPhone 上 .${modifier}(…) 沒有 .${choice}${taken[modifier].length > 0 ? `，有 ${taken[modifier].slice(0, 12).map((one) => `.${one}`).join('、')}` : ''}`)
    }
    const around = blocks.filter((one) => one.file === file)
    /** The full name of a type of the app, seen from this place. */
    const typeAt = (path, at) => [...around.filter(({ start, end }) => start < at && at < end).map(({ name }) => `${name}.${path}`).reverse(), path]
      .find((name) => own.has(name))
    const follow = (type, at, chain, given = always) => {
      for (const { index, 1: name } of chain.matchAll(/\.(\w+)[?!]?/g)) {
        const members = own.has(type) && membersOf(type)
        if (!members) return
        if (!members.has(name) && !always.has(name) && !given.has(name) && !/^\d/.test(name)) return say(at + index, `${type} 沒有 .${name}`)
        // What stands in front of a bracket is called, and what comes of that is not known here.
        const next = types.get(type).of[name] ?? (types.has(`${type}.${name}`) ? `${type}.${name}` : undefined)
        type = next && (types.has(`${type}.${next}`) ? `${type}.${next}` : next)
      }
    }
    for (const [name, type] of valuesIn(text, typeAt)) {
      if (!type) continue
      for (const { index, 0: found, 1: mark, 2: chain } of text.matchAll(new RegExp(`(?<![\\w.\`])(\\$|self\\.)?${name}[?!]?((?:\\.\\w+[?!]?)+)`, 'g'))) {
        follow(type, index + found.length - chain.length, chain, mark === '$' ? ofBinding : undefined)
      }
    }
    for (const { index, 1: path, 2: chain } of text.matchAll(/(?<![\w.`])([A-Z]\w*(?:\.[A-Z]\w*)*)((?:\.[a-z_]\w*[?!]?)+)/g)) {
      const type = typeAt(path, index)
      if (type) follow(type, index + path.length, chain)
    }
    return faults
  })
}

/** Whether choices.json still has what Apple's pages have. Needs a network. */
export const areChoicesOfToday = async () => readFileSync(choices, 'utf8') === await choicesOfApple()
if (process.argv[1]?.endsWith('/members.mjs')) writeFileSync(choices, await choicesOfApple())
