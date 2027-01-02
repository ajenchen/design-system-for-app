// What a piece of Swift declares and what it names, to tell which code a recorded screen shows.

/** Without its comments, because they change no picture. A `//` in a text has a quotation mark behind it and stays. */
export const withoutComments = (code, mark) => code.replace(new RegExp(`^[ \\t]*${mark}.*\\n`, 'gm'), '').replace(new RegExp(`[ \\t]+${mark} [^"\\n]*$`, 'gm'), '')

const attributes = '^(?:@\\w+(?:\\([^)]*\\))? )*'
const isPrivate = new RegExp(`${attributes}(?:private|fileprivate) `)
const declared = new RegExp(`${attributes}(?:public |private |fileprivate |final |nonisolated )*(struct|class|actor|enum|protocol|typealias|func|let|var|extension) (\\w+)`)

/** The declarations of a file. One ends with the brace that has no indent. What is no declaration, such as an import, has no name. */
export const blocksIn = (file, text) => text.split(/^(?=\S)/m)
  .reduce((all, part) => (/^[})]/.test(part) && all.length > 0 ? [...all.slice(0, -1), all.at(-1) + part] : [...all, part]), [])
  .map((part) => ({ file, text: part, isPrivate: isPrivate.test(part), kind: declared.exec(part)?.[1], name: declared.exec(part)?.[2] }))

/** A text in Swift, also one with values in it: `"\(page)-found"`. */
export const quoted = /"((?:\\\((?:[^()]|\(.*?\))*\)|[^"\\\n]|\\.)*)"/g
export const filled = (text, value) => text.split(/\\\((?:[^()]|\(.*?\))*\)/).join(value)

/** The tests of a file, each with what it uses of this file. */
export function testsOf(file, text) {
  const parts = blocksIn(file, text.replace(/^ {4}|\b(?:static|override) /gm, '')).filter(({ name }) => name)
  const isTest = ({ kind, name }) => kind === 'func' && name.startsWith('test')
  return parts.filter(isTest).map((test) => {
    const used = new Set(parts.filter((one) => one === test || one.name === 'setUp'))
    for (const { text } of used) {
      for (const one of parts) if (!isTest(one) && RegExp(`(?<!\\.)\\b${one.name}${one.kind === 'func' ? '(\\(| \\{)' : '\\b'}`).test(text)) used.add(one)
    }
    return { name: test.name, code: [...used].map(({ text }) => text).join('\n') }
  })
}

/**
 * How other code can use a declaration: by its name, or by what it adds to a type of iOS, such as `.undoButton(…)`,
 * `toggleStyle(.checkmark)` or `Text(badgeCount:)`. `wordsIn` finds the same words in the code that uses it.
 */
export function wordsOf({ kind, name, text }, types) {
  if (kind !== 'extension' || types.has(name)) return name ? [name] : []
  const visible = '^ {4}(?:@\\w+ )*(?:[a-z]+ )*'
  // With the first label, so that `.font(at: size)` of ours is not every `.font(…)`. One that may be left out does not count.
  const members = [...text.matchAll(new RegExp(`${visible}(?:func|var|let) (\\w+)(?:<[^>]*>)?(?:\\(\\s*(\\w+)(?: \\w+)?: ([^,)\\n]*))?`, 'gm'))]
    .map(([, member, label = '_', type]) => (label === '_' || /->|=|\(/.test(type) ? member : `${member}(${label}:`))
  const labels = [...text.matchAll(new RegExp(`${visible}init\\??(?:<[^>]*>)?\\(([\\s\\S]*?)\\) \\{`, 'gm'))]
    .flatMap(([, list]) => [...list.matchAll(/(?:^|,)\s*(\w+)(?: \w+)?:/g)].map(([, label]) => label))
    .filter((label) => !['_', 'systemImage', 'role', 'action'].includes(label))
  return [...members.map((member) => `${name.endsWith('Style') ? 'Style(' : ''}.${member}`), ...labels.map((label) => `${label}:`)]
}
export const wordsIn = (text) => {
  // What is added to a type of iOS calls what else is added to it without a dot: `barAboveList { … }`.
  const code = /^(?:public )?extension /.test(text) ? text.replace(/(?<![.\w]|func )(?=[a-z]\w*(?:\(| \{))/g, '.') : text
  return new Set(['\\w+', '\\w+:', '\\.\\w+', '\\.\\w+\\(\\s*\\w+:', 'Style\\(\\.\\w+']
    .flatMap((word) => code.match(new RegExp(word, 'g')) ?? []).map((word) => word.replace(/\s+/, '')))
}
