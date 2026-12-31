// Finds what has two homes, and what points to nowhere (governance/overlay.md「改東西」):
//
//   1. the same long sentence in two specifications or documents. One keeps it, the others say 「見 X 規格的「…」」
//   2. the same number for the same distance in two Swift files. It gets a name, and both use the name
//   3. the same words of ours in two `.xcstrings`. They belong into Common.xcstrings
//   4. a pointer to a part of a document, to a file, by its path or as a link, or to an `npm run …` that does not exist.
//      `ios:basis` looks at the ones from one specification to another; this also reads the documents, the scripts, and
//      what the Swift files say about themselves
//   5. what the user decided, in the document and in the tools
//
// `npm run ios:clean` runs it.
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { readFileSync } from 'node:fs'
import { basename, dirname, join, posix } from 'node:path'
import { allowedByUser, jobHeading } from '../../apps/template/src/ios/not-native.ts'
import { ownScripts } from '../../packaging/cli/product.mjs'
import { root } from './project.mjs'

/** This many characters in a row are no coincidence. */
const long = 20

// What there is

const tracked = execFileSync('git', ['ls-files', '--cached', '--others', '--exclude-standard'], { cwd: root, encoding: 'utf8', maxBuffer: 1 << 26 }).split('\n').filter(Boolean)
const read = (file) => readFileSync(join(root, file), 'utf8')
/** The specifications, and the documents of the library. Those of the web come from the design system. */
const isDocument = (file) => /\.spec\.md$/.test(file) || /^(?:governance\/overlay|packaging\/ios-workflow|docs\/ios-[\w-]+|packaging\/template\/governance\/overlay)\.md$/.test(file)
/** A UI test says the number again on purpose: it has to notice when the library changes it. */
const isSwift = (file) => /^(?:Sources|Catalog)\/.*\.swift$/.test(file) && !file.includes('UITests/')
const isScript = (file) => /^(?:scripts\/ios|packaging\/cli|apps\/template\/src\/ios)\/.*\.(?:mjs|ts|tsx|sh)$/.test(file) || /^(?:Sources|Catalog)\/.*\.json$/.test(file)

// 1. The same sentence

const isHan = (one) => /\p{Script=Han}/u.test(one)
/** What is the same in many places because of its form: proofs, quotations of Apple, links, code and the table of the jobs. */
const isForm = /有：[^；|]*沒有給 app 用的零件|(?:實測|測試|畫面|模擬器量不到|位置|使用者|那裡沒有)：[^；|。]*|從 iOS 推導：|層級：\*\*[^*]+\*\*|見 ?`?[\w ./-]+`? ?(?:規格)? ?的?「[^」]*」|「[^」]*[A-Za-z][^」]*」|`[^`]*`|\[[^\]]*\]\([^()\s]*(?:\([^()\s]*\)[^()\s]*)*\)/g

/** Every line that says something, without the table of the jobs: the same place is named there for the same job. */
function saidIn(text) {
  let isCode = false
  let section = ''
  let proof = -1
  return text.split('\n').flatMap((line, index) => {
    if (/^\s*```/.test(line)) isCode = !isCode
    if (line.startsWith('## ')) section = line.slice(3).trim()
    if (isCode || section === jobHeading || /^#|^\s*```|^\|[-| ]+$/.test(line)) return []
    // Every row has to show its own proof, also when another row rests on the same picture of iOS.
    const cells = line.split(/(?<!\\)\|/)
    if (!line.startsWith('|')) proof = -1
    else if (cells.some((cell) => cell.trim() === '依據')) proof = cells.findIndex((cell) => cell.trim() === '依據')
    return cells.filter((_, at) => at !== proof).join('|').replace(isForm, '\n').split(/\n|\|/).map((part) => part.trim()).filter((part) => part.length >= long).map((part) => ({ line: index + 1, part }))
  })
}

/** Who makes a product does not get the documents of the library, and the other way round, so neither can point to the other.
 * docs/ios-use.md is the README of the package, beside ios-workflow.md. */
const isForUs = (file) => ['governance/overlay.md', 'docs/ios-component.md', 'docs/ios-release.md'].includes(file)
const isForProducts = (file) => file.startsWith('packaging/')

/** The longest pieces that two files have in common. */
function sentencesTwice(documents) {
  const seen = new Map()
  const found = new Map()
  for (const { file, text } of documents) {
    for (const { line, part } of saidIn(text)) {
      for (let at = 0; at + long <= part.length; at += 1) {
        const piece = part.slice(at, at + long)
        if ([...piece].filter(isHan).length < 12) continue
        const first = seen.get(piece)
        if (!first) seen.set(piece, { file, line })
        else if (first.file !== file && !(isForUs(first.file) && isForProducts(file)) && !(isForProducts(first.file) && isForUs(file))) {
          const key = `${first.file}:${first.line}｜${file}:${line}`
          const known = found.get(key)
          if (!known) found.set(key, { at, words: piece })
          else if (known.at + known.words.length - long + 1 === at) known.words += piece.at(-1)
        }
      }
    }
  }
  return [...found].map(([where, { words }]) => `${where.replaceAll('｜', ' 和 ')}｜${words}`)
}

// 2. The same number

const named = /^\s*(?:(?:public|private|fileprivate|static|package) )*(?:let|var) (\w+)(?:: (?:CGFloat|Double|Int))? = (-?\d+(?:\.\d+)?(?: ?\/ ?\d+)?)\s*(?:\/\/.*)?$/
/** What sets a distance or a size of a part of iOS. How large a picture of an example is, is a matter of that example. */
const set = /\.(listSectionSpacing|listRowSpacing|listRowInsets|contentMargins|safeAreaPadding|listSectionMargins|cornerRadius|minimumScaleFactor)\((?:[^()]*[ (,])?(\d+(?:\.\d+)?)\)/g

function numbersTwice(files) {
  const homes = new Map()
  const add = (key, where) => homes.set(key, [...homes.get(key) ?? [], where])
  for (const { file, text } of files) {
    for (const [index, line] of text.split('\n').entries()) {
      if (/^\s*\/\//.test(line)) continue
      const [, name, value] = named.exec(line) ?? []
      if (name && file.startsWith('Sources/') && !['0', '1'].includes(value)) add(`${name} = ${value}`, `${file}:${index + 1}`)
      for (const [, what, number] of line.matchAll(set)) if (number !== '0') add(`.${what}(${number})`, `${file}:${index + 1}`)
    }
  }
  const filesOf = (list) => new Set(list.map((one) => one.replace(/:\d+$/, '')))
  return [...homes].filter(([, list]) => filesOf(list).size > 1).map(([key, list]) => ({ key, list }))
}

// 3. The same words

function wordsTwice(files) {
  const homes = new Map()
  for (const { file, text } of files) {
    for (const [key, { shouldTranslate }] of Object.entries(JSON.parse(text).strings)) {
      if (shouldTranslate !== false) homes.set(key, [...homes.get(key) ?? [], basename(file)])
    }
  }
  return [...homes].filter(([, list]) => list.length > 1).map(([key, list]) => ({ key, list }))
}

// 4. Pointers

const inBrackets = '「((?:[^「」]|「[^「」]*」)+)」'
/** 「見 Layout 規格的「左右邊距」」, `Layout.spec.md 「誰到誰」`, 「誰到誰」 in Layout.spec.md. */
const pointers = [
  { form: new RegExp(`([\\w./-]+\\.md)\`?\\)? ?的? ?${inBrackets}`, 'g'), of: ([, document, part]) => ({ document, part }) },
  { form: new RegExp(`(?<![\\w.])([A-Z][A-Za-z]+)\`? ?規格 ?的? ?${inBrackets}`, 'g'), of: ([, name, part]) => ({ document: `${name}.spec.md`, part }) },
  { form: new RegExp(`${inBrackets} (?:in|of) \`?([\\w./-]+\\.md)`, 'g'), of: ([, part, document]) => ({ document, part }) },
]
const link = /\]\((?!https?:|mailto:|#)([^)\s#]*[./][^)\s#]*)(?:#[^)]*)?\)/g
const command = /\bnpm run (?:-s |--silent )?([a-z][\w-]*(?::[\w-]+)*)(?![\w:])/g
const path = /(?<![\w@./<*$}-])((?:[\w@.-]+\/)+[\w@.+-]+\.(?:swift|mjs|ts|tsx|md|json|sh|yml|xcstrings))(?![\w*/<-])/g

/** What a document can be asked for: its headings and the first cells of its rows, also only up to 「：」 or 「，」. */
const partsOf = (text) => new Set(text.split('\n').flatMap((line) => {
  const heading = /^#{1,6} (.+)$/.exec(line)?.[1]?.trim()
  const name = heading ?? (line.startsWith('|') ? line.replace(/^\|/, '').split('|')[0].trim() : '')
  return name ? [name, name.split(/[：，]/)[0]] : []
}))
/** Only the folders of this repository: a product has others, and the documents for it speak of them. The mirror is a file
 * that only a company without npm has, and Example and Known are what the checks try themselves on. */
const isOurs = (one) => /^(?:Sources|Catalog|scripts|packaging|docs|governance|apps\/template)\//.test(one) && one !== 'governance/npm-registry.json' && !isTrial(one)
const isTrial = (one) => /\b(?:Example|Known)\./.test(one)

function pointsNowhere(files, { all, textOf, commands }) {
  const found = (name) => all.filter((file) => file === name || file.endsWith(`/${name}`))
  const parts = new Map()
  const partsIn = (file) => parts.get(file) ?? parts.set(file, partsOf(textOf(file))).get(file)
  return files.flatMap(({ file, text }) => text.split('\n').flatMap((line, index) => {
    const where = `${file}:${index + 1}`
    const toParts = pointers.flatMap(({ form, of }) => [...line.matchAll(form)].map(of)).flatMap(({ document, part }) => {
      if (isTrial(document) || part.includes('${')) return []
      const targets = found(document.replace(/^(?:\.\.?\/)+/, ''))
      if (targets.length === 0) return [`${where}｜沒有 ${document} 這個檔案`]
      return targets.some((target) => partsIn(target).has(part)) ? [] : [`${where}｜${document} 裡沒有「${part}」這一段`]
    })
    const toFiles = [...line.matchAll(path)].map(([, one]) => one)
      .filter(isOurs)
      .filter((one) => found(one).length === 0 && !all.includes(posix.normalize(join(dirname(file), one))))
      .map((one) => `${where}｜沒有 ${one} 這個檔案`)
    const toLinks = !file.endsWith('.md') ? [] : [...line.matchAll(link)].map(([, one]) => one)
      .filter((one) => !all.includes(posix.normalize(join(dirname(file), one))))
      .map((one) => `${where}｜沒有 ${one} 這個檔案`)
    const toCommands = [...line.matchAll(command)].filter(([, one]) => !commands.includes(one)).map(([, one]) => `${where}｜沒有 npm run ${one}`)
    return [...new Set([...toParts, ...toFiles, ...toLinks, ...toCommands])]
  }))
}

// 5. What the user decided

function decidedElsewhere(text, decided) {
  const [, number, list] = /使用者說過可以不同的只有(.)樣，靠近的不算：([^。]*)。/.exec(text) ?? []
  if (!list) return ['governance/overlay.md 裡找不到「使用者說過可以不同的只有…樣，靠近的不算：…。」這一句']
  const listed = list.split('、')
  const count = '零一二三四五六七八九十'.indexOf(number)
  const isSame = listed.length === decided.length && decided.every((one) => listed.includes(one)) && count === decided.length
  return isSame ? [] : [`governance/overlay.md 說的是${listed.join('、')}（${count} 樣），程式裡是${decided.join('、')}（${decided.length} 樣）`]
}

/** What there is, as the parts below read it. The selftest gives them something of its own. */
const everything = () => {
  const files = (isWanted) => tracked.filter(isWanted).map((file) => ({ file, text: read(file) }))
  return {
    documents: files(isDocument), swift: files(isSwift), words: files((file) => /^Sources\/.*\.xcstrings$/.test(file)),
    pointing: files((file) => isDocument(file) || isSwift(file) || isScript(file) || /^(?:packaging\/template\/(?:.*\/)?)?README\.md$/.test(file)), all: tracked,
    commands: Object.keys({ ...JSON.parse(read('package.json')).scripts, ...ownScripts }), textOf: read, rules: read('governance/overlay.md'),
  }
}

export function check(_, { documents, swift, words, pointing, all, textOf, commands, rules } = everything()) {
  const twice = [...numbersTwice(swift), ...wordsTwice(words).map((one) => ({ ...one, isWord: true }))]
  const says = (list) => list.map(({ key, list: places }) => `${places.join(' 和 ')}｜${key}`)
  return {
    '同一句話寫在兩個地方：留一處，其他的寫「見 X 規格的「…」」': sentencesTwice(documents),
    '同一個數字寫在兩個 Swift 檔案：給它一個名字，兩邊都用那個名字': says(twice.filter((one) => !one.isWord)),
    '同樣的字寫在兩個 .xcstrings：移到 Common.xcstrings': says(twice.filter((one) => one.isWord)),
    '指到不存在的地方': pointsNowhere(pointing, { all, textOf, commands }),
    '使用者決定的，兩個地方寫得不一樣': decidedElsewhere(rules, allowedByUser),
  }
}

/** Writes each fault once into what is there, and fails unless exactly that is found. */
export function selftest() {
  const right = everything()
  const before = check({}, right)
  const first = Object.entries(before).map(([title, list]) => [title, list.length])
  const wordsOfTag = '清單裡的狀態是有底色的字，放在名稱那一行的最後面，不放在名稱的下面'
  const proofOfTag = '從 iOS 推導：版本清單裡每一個版本的狀態都看得到，還沒點開就知道哪一個退回來了'
  const add = (list, file, text) => list.map((one) => (one.file.endsWith(file) ? { ...one, text: `${one.text}\n${text}\n` } : one))
  const rowWith = (name) => `| 項目 | 為什麼 | 依據 |\n|---|---|---|\n| ${name} | ${wordsOfTag} | ${proofOfTag} |`
  assert(!Object.values(check({}, { ...right, documents: add(add(right.documents, 'Tag.spec.md', rowWith('甲')), 'Badge.spec.md', rowWith('乙')) })).flat().some((one) => one.includes('看得到')), 'Two rows cannot rest on the same picture')
  const Common = right.words.find(({ file }) => file.endsWith('/Common.xcstrings'))
  const known = Object.keys(JSON.parse(Common.text).strings)[0]
  const point = (text) => ({ ...right, pointing: add(right.pointing, 'Tag.spec.md', text) })
  const broken = [
    [0, 'a sentence in two specifications', { ...right, documents: add(add(right.documents, 'Tag.spec.md', `- ${wordsOfTag}。`), 'Badge.spec.md', `- ${wordsOfTag}。`) }],
    [0, 'a reason that two rows give, beside their proofs', { ...right, documents: add(add(right.documents, 'Tag.spec.md', rowWith('甲')), 'Badge.spec.md', rowWith('乙')) }],
    [1, 'a named number in two files', { ...right, swift: add(add(right.swift, '/Tag.swift', 'private let besideTheName: CGFloat = 13'), '/ItemRow.swift', '  static let besideTheName = 13') }],
    [1, 'a distance between groups in two files', { ...right, swift: add(add(right.swift, '/Tag.swift', '.listSectionSpacing(17)'), '/ItemRow.swift', '.listSectionSpacing(17)') }],
    [2, 'words of Common in a component', { ...right, words: add(right.words, 'Nothing', '').concat({ file: `Sources/${'X'}.xcstrings`, text: JSON.stringify({ strings: { [known]: {} } }) }) }],
    [3, 'a part that does not exist', point(`見 Layout 規格的「${'沒有這一段'}」。`)],
    [3, 'a part of a document that does not exist', point(`見 governance/overlay.md「${'沒有這一段'}」。`)],
    [3, 'a file that does not exist', point(`見 docs/${'ios-nothing'}.md。`)],
    [3, 'a link to a file that does not exist', point(`見[說明](${'nothing'}.md)。`)],
    [3, 'a command that does not exist', point(`跑 npm run ${'ios:nothing'}。`)],
    [4, 'one thing less than the user decided', { ...right, rules: right.rules.replace('分類色、', '') }],
  ]
  for (const [place, what, given] of broken) {
    const now = Object.values(check({}, given)).map((list, index) => list.length - first[index][1])
    assert(now[place] > 0 && now.every((more, index) => index === place || more === 0), `${what} is not found, or something else is: ${now}`)
  }
  return `自我檢查：故意寫錯 ${broken.length} 種，每一種都只在它自己那一項變紅`
}
