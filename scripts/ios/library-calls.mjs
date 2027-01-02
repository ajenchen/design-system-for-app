// Finds where an app calls the library in a way that does not compile: a part that does not exist, a label that it does not
// have, one that is missing. Only a Mac can compile, and who writes on Linux would hear of it hours later. It knows nothing
// of the names of Apple, so it says nothing about them. check-app.mjs uses it, and check-app-selftest.mjs has calls that are broken.
import { readdirSync, readFileSync } from 'node:fs'
import { join } from 'node:path'

const pairs = { '(': ')', '[': ']', '{': '}' }
/** Every Swift file of a folder: its path in there, and its text. */
export const swiftIn = (folder) => readdirSync(folder, { recursive: true }).filter((file) => file.endsWith('.swift')).map((file) => ({ file, text: readFileSync(join(folder, file), 'utf8') }))

/** The code with every text and every comment as spaces, so that a bracket is a bracket. */
export function bare(code) {
  let at = 0
  let out = ''
  const skip = (end) => {
    out += code.slice(at, end).replace(/[^\n]/g, ' ')
    at = end
  }
  /** Behind the text that begins here, with what is written into it by `\(…)`. */
  const endOfText = (from) => {
    const [open, hashes] = /^(#*)(?:"""|")/.exec(code.slice(from, from + 9)) ?? []
    const close = open.slice(hashes.length) + hashes
    let next = from + open.length
    while (next < code.length && !code.startsWith(close, next)) {
      if (code[next] !== '\\') next += 1
      else if (!code.startsWith(`\\${hashes}(`, next)) next += 2
      else {
        let depth = 0
        next += 1 + hashes.length
        do {
          if (code[next] === '"') next = endOfText(next)
          else {
            depth += { '(': 1, ')': -1 }[code[next]] ?? 0
            next += 1
          }
        } while (depth > 0 && next < code.length)
      }
    }
    return next + close.length
  }
  while (at < code.length) {
    if (code.startsWith('//', at)) skip(code.indexOf('\n', at) < 0 ? code.length : code.indexOf('\n', at))
    else if (code.startsWith('/*', at)) skip(code.indexOf('*/', at) < 0 ? code.length : code.indexOf('*/', at) + 2)
    else if (/^#*"/.test(code.slice(at, at + 4))) {
      const end = endOfText(at)
      out += '"'
      at += 1
      skip(end - 1)
      out += '"'
      at = end
    } else {
      out += code[at]
      at += 1
    }
  }
  return out
}

/** Where the bracket that opens here is closed. */
export function closing(text, open) {
  const expected = []
  for (let at = open; at < text.length; at += 1) {
    if (pairs[text[at]]) expected.push(pairs[text[at]])
    else if (text[at] === expected.at(-1) && expected.length === 1) return at
    else if (text[at] === expected.at(-1)) expected.pop()
    else if (')]}'.includes(text[at])) return -1
  }
  return -1
}

function split(list) {
  const parts = ['']
  for (let at = 0; at < list.length; at += 1) {
    const end = pairs[list[at]] ? closing(list, at) : at
    if (list[at] === ',') parts.push('')
    else parts[parts.length - 1] += list.slice(at, end + 1)
    at = Math.max(at, end)
  }
  return parts.map((part) => part.trim()).filter(Boolean)
}

/** What one `let`, `var` or `case` declares, part by part: `width = 3, height: CGFloat = 4` are two. The first begins at `from`. */
function partsFrom(text, from) {
  let at = from
  for (; at < text.length && !')]};'.includes(text[at]); at += 1) {
    if (pairs[text[at]]) {
      const end = closing(text, at)
      if (end < 0) break
      at = end
    } else if (text[at] === '\n' && !/[,=]\s*$/.test(text.slice(from, at)) && !/^\s*[.,=?]/.test(text.slice(at, at + 200))) break
  }
  return split(text.slice(from, at))
}
/** The name of each part. What only stands behind a comma has no type and no value. */
export const namesFrom = (text, from) => partsFrom(text, from).flatMap((part) => /^`?([A-Za-z_]\w*)`?\s*(?:[:(]|=(?!=)|$)/.exec(part)?.[1] ?? [])

const parameters = (list) => split(list).map((part) => {
  const [, label, type, value] = /^(?:@\w+(?:\([^)]*\))?\s+)*(\w+)(?:\s+\w+)?\s*:\s*([\s\S]*?)(\s=\s[\s\S]*)?$/.exec(part) ?? []
  return { label, type: type?.replace(/^(?:@\w+\s+|inout\s+)*/, '').replace(/\?$/, ''), isClosure: /->|\bMatches\b/.test(type ?? ''), isOptional: Boolean(value) }
})

/** What a file makes public, by the full name of the type: the ways to make one, its functions and its other names. */
function read(text, api, { owner = '', isPublic = false, isEnum = false } = {}) {
  const of = (name) => (api[name] ??= { ways: {}, names: new Set() })
  const declaration = /(?<before>(?:@\w+(?:\([^)]*\))?\s+|\b(?:public|private|fileprivate|internal|static|final|nonisolated|indirect|convenience)\s+)*)\b(?:(?<kind>struct|class|enum|actor|protocol|extension)\s+(?<type>[\w.]+)[^{]*\{|(?<init>init)\??(?:<[^>]*>)?\s*\(|func\s+(?<func>\w+)(?:<[^>]*>)?\s*\(|(?:let|var)\s+(?<value>\w+)|case\s+(?<cases>`?\w+`?)|typealias\s+(?<alias>\w+))/y
  for (let at = 0; at < text.length; at += 1) {
    declaration.lastIndex = at
    const found = /[\w@]/.test(text[at]) && !/[\w.@]/.test(text[at - 1] ?? ' ') && declaration.exec(text)
    if (!found) {
      if (pairs[text[at]]) at = Math.max(at, closing(text, at))
      continue
    }
    const { before, kind, type, value, cases, alias } = found.groups
    const isSeen = !/\b(?:private|fileprivate|internal)\b/.test(before) && (isPublic || /\bpublic\b/.test(before))
    at = declaration.lastIndex - 1
    if (kind) {
      const end = closing(text, at)
      const name = [owner, type].filter(Boolean).join('.')
      if (isSeen && kind !== 'extension') {
        of(name).isOurs = true
        if (owner) of(owner).names.add(type)
        if (/:[^{]*\bCaseIterable\b/.test(found[0])) of(name).names.add('allCases')
      }
      if (kind !== 'protocol') read(text.slice(at + 1, end), api, { owner: name, isPublic: kind === 'extension' && isSeen, isEnum: kind === 'enum' && isSeen })
      at = end
    } else if (cases && isEnum) {
      for (const one of partsFrom(text, declaration.lastIndex - cases.length)) {
        const [, name, list] = /^`?(\w+)`?\s*(?:\(([\s\S]*)\))?/.exec(one)
        of(owner).names.add(name)
        if (list) (of(owner).ways[name] ??= []).push(split(list).map((part) => ({ label: /^(\w+)\s*:/.exec(part)?.[1] ?? '_', isClosure: part.includes('->'), isOptional: /\s=\s/.test(part) })))
      }
    } else {
      const name = found.groups.init ?? found.groups.func
      const end = name ? closing(text, at) : at
      if (owner && isSeen && (name === 'init' || /\bstatic\b/.test(before) || alias)) {
        for (const one of value ? namesFrom(text, declaration.lastIndex - value.length) : [name ?? alias]) of(owner).names.add(one)
        if (name) (of(owner).ways[name] ??= []).push(parameters(text.slice(at + 1, end)))
      }
      at = end
      // What a function or a value does is nobody's name.
      const body = /^[^\n]*?\{/.exec(text.slice(at + 1).replace(/^[^{\n]*\n\s*(?=->|where)/, ''))
      if (body && !found.groups.init && value) at = Math.max(at, closing(text, text.indexOf('{', at)))
    }
  }
  return api
}

/** The labels of a call, with those of the closures behind it. */
function labelsOf(text, open) {
  const end = closing(text, open)
  if (end < 0) return
  const labels = split(text.slice(open + 1, end)).map((part) => ({ label: /^(\w+)\s*:/.exec(part)?.[1] ?? '_', value: part.replace(/^\w+\s*:\s*/, '') }))
  let at = end + 1
  const behind = []
  for (let next; (next = (behind.length === 0 ? /^\s*\{/ : /^\s*(\w+)\s*:\s*\{/).exec(text.slice(at, at + 200)));) {
    behind.push(next[1] ?? '{')
    at = closing(text, at + next[0].length - 1) + 1
  }
  return { labels, behind }
}

/** Why this call does not fit to that way, or nothing. */
function misfit(way, { labels, behind }) {
  let next = 0
  for (const { label } of labels) {
    const at = way.findIndex((one, index) => index >= next && one.label === label)
    if (at < 0) return way.some((one) => one.label === label) ? `「${label}:」的順序不對` : `沒有「${label === '_' ? '沒寫名稱的參數' : `${label}:`}」`
    const missed = way.slice(next, at).find((one) => !one.isOptional)
    if (missed) return `少了「${missed.label}:」`
    next = at + 1
  }
  const rest = way.slice(next)
  for (const label of behind) {
    const at = rest.findIndex((one) => one.isClosure && (label === '{' || one.label === label))
    if (at < 0) return label === '{' ? '後面不能接 { … }' : `沒有「${label}: { … }」`
    // An unnamed one takes the first that has to be there.
    const needed = label === '{' ? rest.findIndex((one) => one.isClosure && !one.isOptional) : at
    rest.splice(needed < 0 ? at : needed, 1)
  }
  const missed = rest.find((one) => !one.isOptional)
  return missed && `少了「${missed.label}:」`
}

/** Without the types of iOS that the library adds something to, because it does not know the rest of them. */
const apiOf = (library) => Object.fromEntries(Object.entries(swiftIn(library).reduce((all, { text }) => read(bare(text), all), {})).filter(([, { isOurs }]) => isOurs))

/**
 * Every call of the library in these files that cannot compile, and brackets that nobody closes.
 * @param library The folder with the Swift files of the library.
 */
export function faultsInCalls(files, library) {
  const api = apiOf(library)
  const all = files.map(({ file, text }) => ({ file, text: bare(text) }))
  const own = new Set(all.flatMap(({ text }) => [...text.matchAll(/\b(?:struct|class|enum|actor|protocol|typealias|func)\s+(\w+)/g)].map(([, name]) => name)))
  const added = new Set(all.flatMap(({ text }) => [...text.matchAll(/\bextension\s+([\w.]+)/g)].map(([, type]) => type)))
  const onMain = new Set(all.flatMap(({ text }) => [...text.matchAll(/@MainActor\b[^{;=]*?\b(?:class|struct|enum|extension)\s+(\w+)[^{]*\{/g)].flatMap(({ index, 0: opener, 1: type }) => {
    const start = index + opener.length - 1
    return [...text.slice(start, Math.max(start, closing(text, start))).matchAll(/(nonisolated )?(?:private |static |public )*func (\w+)/g)].filter(([, isFree]) => !isFree).map(([, , name]) => `${type}.${name}`)
  })))
  const faults = []
  for (const { file, text } of all) {
    const say = (at, fault) => faults.push({ file, index: text.slice(0, at).split('\n').length - 1, fault })
    for (const { index, 1: name } of text.matchAll(/\.\w+\((?:where: |by: )?([A-Z]\w*\.[a-z]\w*)\)/g)) {
      if (onMain.has(name)) say(index, `${name} 屬於主執行緒，不能只傳名稱：寫成 { ${name}($0) }`)
    }
    for (let at = 0; at < text.length; at += 1) {
      if (!pairs[text[at]] && !')]}'.includes(text[at])) continue
      const end = closing(text, at)
      if (end < 0) {
        say(at, `「${text[at]}」沒有成對`)
        break
      }
      at = end
    }
    for (const found of text.matchAll(/(?<![\w.])(?:AppDesignSystem\.)?([A-Z]\w*(?:\.[A-Z]\w*)*)(?:<[^()\n]*>)?(?:\.([a-z]\w*))?(\()?/g)) {
      const [whole, type, member = 'init', open] = found
      const entry = api[type]
      const isDeclaration = /\b(?:struct|class|enum|extension|protocol|import|func|typealias)\s+$/.test(text.slice(Math.max(0, found.index - 20), found.index))
      if (!entry || isDeclaration || (own.has(type.split('.')[0]) && !whole.startsWith('AppDesignSystem.'))) continue
      if (member !== 'init' && !entry.names.has(member)) {
        if (!added.has(type) && member !== 'self') say(found.index, `元件庫的 ${type} 沒有 .${member}`)
        continue
      }
      const ways = entry.ways[member]
      const call = open && ways && labelsOf(text, found.index + whole.length - 1)
      if (!call || added.has(type)) continue
      const misfits = ways.map((way) => misfit(way, call))
      const name = member === 'init' ? type : `${type}.${member}`
      if (misfits.every(Boolean)) say(found.index, `${name}(…) ${[...new Set(misfits)].slice(0, 2).join('，或')}`)
      else {
        const way = ways[misfits.findIndex((one) => !one)]
        for (const { label, value } of call.labels) {
          const wanted = way.find((one) => one.label === label)?.type
          const names = api[`${type}.${wanted}`] ?? api[wanted]
          const [, short] = /^\.(\w+)/.exec(value) ?? []
          if (names && short && !names.names.has(short) && !['none', 'some', 'init'].includes(short) && !added.has(wanted)) say(found.index, `${name}(…) 的「${label}:」沒有 .${short}`)
        }
      }
    }
  }
  return faults
}
