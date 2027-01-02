// What is too much, stands in two places or leads nowhere (governance/overlay.md「改東西」), as a part of `npm run ios:clean`:
//
//   1. a name in Swift, a script, an `ios:` command, an option or an export that nothing uses, a walk through an app of
//      Apple that nobody reads, an example in Swift without an entry in its JSON file, and one only for a test that no test opens
//   2. a second type with the same name, which only a Mac would refuse, and a merge that nobody finished
//   3. trials: words such as 「量完就拿掉」, `Temporary:` or TODO, and code in a comment
//   4. the same long sentence in two specifications or documents, the same number for the same distance in two Swift files,
//      the same words of ours in two `.xcstrings`, the same lines of code, and in Swift the same decision or function with other names
//   5. a pointer to a part of a document, to a file, to a picture or to an `npm run …` that does not exist. `ios:basis` looks at the ones from
//      one specification to another; this also reads the documents, the scripts and what the Swift files say about themselves
//   6. what the user decided, when the document and the tools say it differently, and a picture without its source (origins.mjs)
//
// A walk without a reader and a trial may wait for a recording, so they are only listed until somebody releases.
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { basename, dirname, extname, join, posix } from 'node:path'
import { devices, faultSet, isOnlyForTests } from '../../apps/template/src/ios/graph.ts'
import { allowedByUser, jobHeading } from '../../apps/template/src/ios/not-native.ts'
import { ownScripts } from '../../packaging/cli/product.mjs'
import { bare } from './library-calls.mjs'
import { withoutSource } from './origins.mjs'
import { filesOfGit, root } from './project.mjs'
import { hasMeasure, hasScreen, shownIn } from './proofs.mjs'
import { filled, quoted, withoutComments } from './swift-names.mjs'
import { reasons } from './swift-rules.mjs'

// What there is. The files that come from the design system are its own matter.

const lock = readFileSync(join(root, 'governance/lock.json'), 'utf8')
const isManaged = (file) => file === 'governance/lock.json' || lock.includes(`"${file}":`) || /^\.(?:claude|agents|codex)\//.test(file)
const isText = (file) => /\.(?:swift|mjs|js|ts|tsx|md|mdx|json|sh|yml|yaml|py|ps1|cmd|command|m|pbxproj|xcscheme|css|html|xcstrings)$/.test(file) || !extname(file)
const files = () => filesOfGit().filter((file) => file !== 'package-lock.json')
  .flatMap((file) => {
    try {
      // What is no text is only there to be pointed at.
      return [{ file, text: isText(file) ? readFileSync(join(root, file), 'utf8') : '' }]
    } catch {
      // A link to a folder, or a file that somebody just took away.
      return []
    }
  })
const lineOf = (text, at) => text.slice(0, at).split('\n').length

// 1. Swift

/** SwiftUI, UIKit and Swift call these by themselves. */
const calledByApple = new Set(`body makeBody makeUIView updateUIView makeUIViewController updateUIViewController dismantleUIView dismantleUIViewController
makeCoordinator sizeThatFits placeSubviews makeCache updateCache explicitAlignment defaultValue reduce transferRepresentation hash encode path
animatableData setUp setUpWithError tearDown wrappedValue projectedValue allCases rawValue errorDescription description
numberOfComponents pickerView contactPicker`.split(/\s+/))
const declared = /^[ \t]*((?:@\w+(?:\([^)\n]*\))?\s+|[a-z]+(?:\(set\))? )*?)(func|var|let|struct|class|enum|protocol|actor|typealias|case) `?(\w+)/gm
/** A delegate of UIKit is told by its first word who speaks. */
const isDelegate = /^(?:\w*(?:View|Controller|Recognizer|Session|Interaction)|application|scene|numberOf\w+|textPaste\w+|[a-z]\w+(?:Did|Will|Should)[A-Z]\w+)$/

function unusedInSwift(all) {
  const swift = all.filter(({ file }) => file.endsWith('.swift') && file !== 'Package.swift').map(({ file, text }) => ({ file, text, code: withoutComments(text, '//') }))
  const used = new Map()
  for (const { code } of swift) for (const [word] of code.matchAll(/\w+/g)) used.set(word, (used.get(word) ?? 0) + 1)
  const told = new Set(all.filter(({ file }) => file.endsWith('.md')).flatMap(({ text }) => text.match(/\w+/g) ?? []))
  const declarations = swift.flatMap(({ file, text }) => [...text.matchAll(declared)].map(({ index, 1: before, 2: kind, 3: name }) => ({ file, line: lineOf(text, index + 1), before, kind, name })))
  const times = Map.groupBy(declarations, ({ name }) => name)
  return declarations.filter(({ file, before, kind, name }) => name !== '_' && used.get(name) <= times.get(name).length && !/\boverride\b|@main|@objc/.test(before)
    && !calledByApple.has(name) && !isDelegate.test(name) && !(/^public /.test(before.trimStart()) && told.has(name))
    && !(/UITests\/|^Tests\//.test(file) && (/^test/.test(name) || /Tests$/.test(name))) && !(kind === 'case' && /^[A-Z]/.test(name)))
    .map(({ file, line, kind, name }) => `${file}:${line}｜${kind} ${name}`)
}

/** Two types with one name in one target do not compile. Two are fine when both are private to their file. */
function twice(all) {
  const types = all.flatMap(({ file, text }) => {
    const [, target] = /^(Sources\/\w+|Catalog\/\w+)\/.*\.swift$/.exec(file) ?? []
    return target ? [...text.matchAll(/^((?:@\w+ |[a-z]+ )*?)(?:struct|class|enum|protocol|actor|typealias) (\w+)/gm)].map(([, before, name]) => ({ file, key: `${target}｜${name}`, isPrivate: /private /.test(before) })) : []
  })
  return [...Map.groupBy(types, ({ key }) => key)].filter(([, same]) => same.length > 1 && !same.every(({ isPrivate }) => isPrivate)).map(([key, same]) => `${key}：${same.map(({ file }) => basename(file)).join('、')}`)
}

// 2. Pages

/** The first switch of the examples, which ends with what is shown for a name that it does not know. */
const casesIn = (text) => [...text.split(/^ {8}default:/m)[0].matchAll(/^ {8}case ((?:"[\w-]+"(?:, )?)+):/gm)]
  .map(({ index, 1: ids }) => ({ index, ids: ids.match(/[\w-]+/g) }))

/** The examples that are in Swift alone. The catalog finds an example by its entry, so nobody can open these, and no test either. */
function unlisted(all) {
  const sets = all.filter(({ file }) => file.endsWith('.examples.json')).map(({ text }) => JSON.parse(text))
  return all.filter(({ file }) => /Components\/.*Examples\.swift$/.test(file)).flatMap(({ file, text }) => {
    const component = basename(file, 'Examples.swift')
    const set = sets.find((one) => one.component === component)
    return casesIn(text).flatMap(({ index, ids }) => ids.map((id) => ({ id, index })))
      .filter(({ id }) => !set?.examples.some((one) => one.id === id) && component !== faultSet)
      .map(({ id, index }) => `${file}:${lineOf(text, index)}｜${id}：不在 ${component}.examples.json，所以打不開`)
  })
}

/**
 * The examples that only a test opens, and no test does. Any other has a page in Storybook, and enough.mjs asks what it is for. A
 * test can put the name together: then what is missing in `"Layout/rows-\(kind)"` is a text or a case in its file.
 */
function openedByNobody(all) {
  const tests = all.filter(({ file }) => file.includes('UITests/')).map(({ text }) => ({ text, scenes: [...text.matchAll(quoted)].map(([, one]) => one).filter((one) => one.includes('/')) }))
  const opens = (scene) => tests.some(({ text, scenes }) => scenes.some((one) => RegExp(`^${filled(one, '([\\w-]+)')}$`).exec(scene)?.slice(1).every((part) => RegExp(`"${part}"|\\bcase [^\\n]*\\b${part}\\b`).test(text))))
  return all.filter(({ file }) => file.endsWith('.examples.json')).flatMap(({ file, text }) => {
    const { component, examples } = JSON.parse(text)
    return examples.filter((one) => isOnlyForTests(one) && !opens(`${component}/${one.id}`)).map(({ id }) => `${file}｜${id}`)
  })
}

/** A walk through an app of Apple is for what a specification says, which names one of its screens or the test. */
function walksWithoutReader(all) {
  const [tests, readers] = [true, false].map((isTest) => all.filter(({ file }) => file.includes('UITests/') === isTest && !file.endsWith('recordings.json')))
  const said = new Set(readers.flatMap(({ text }) => text.match(/[a-z][\p{L}\d-]+/gu) ?? []))
  return tests.flatMap(({ file, text }) => shownIn(file, text)).filter(({ name, isWalk, screen }) => isWalk && !said.has(name) && ![...said].some((one) => screen.test(one)))
    .map(({ file, name }) => `${file}｜${name}`)
}

// 3. Scripts

const isTool = (file) => /^(?:scripts\/ios|packaging\/cli|apps\/template\/src\/ios|\.storybook)\/[\w./-]+\.(?:mjs|ts|tsx|sh|py|ps1|cmd|command)$/.test(file) && !file.includes('/generated/')
/** Storybook opens these by their names. */
const entries = new Set(['main.ts', 'manager.ts', 'preview.ts', 'preview.tsx'])

function unusedScripts(all) {
  const ours = all.filter(({ file }) => !isManaged(file))
  const elsewhere = (file, wanted) => ours.some((one) => one.file !== file && wanted(one.text))
  const tools = ours.filter(({ file }) => isTool(file))
  const lonely = tools.filter(({ file }) => !entries.has(basename(file)) && !elsewhere(file, (text) => text.includes(basename(file)) || (/\.tsx?$/.test(file) && new RegExp(`/${basename(file, extname(file))}(?:\\.js)?['"]`).test(text))))
    .map(({ file }) => `${file}｜沒有人叫它`)
  const { scripts } = JSON.parse(ours.find(({ file }) => file === 'package.json').text)
  const own = Object.keys(scripts).filter((name) => name.startsWith('ios:') && !elsewhere('package.json', (text) => new RegExp(`${name}(?![\\w:-])`).test(text)))
    .map((name) => `package.json｜${name}：沒有流程、文件或工具用這個指令`)
  const options = tools.flatMap(({ file, text }) => [...new Set([...text.matchAll(/(?:includes|startsWith|indexOf)\(\s*['"`](--[a-z][\w-]*)=?['"`]|(?:===|case) ['"`](--[a-z][\w-]*)['"`]/g)].map(([, one, other]) => one ?? other))]
    .filter((option) => text.split(new RegExp(`${option}(?![\\w-])`)).length < 3 && !elsewhere(file, (other) => new RegExp(`${option}(?![\\w-])`).test(other)))
    .map((option) => `${file}｜${option}：沒有人用，檔案開頭也沒有寫`))
  const exports = tools.filter(({ file }) => /\.(?:mjs|ts|tsx)$/.test(file) && !file.endsWith('.stories.tsx')).flatMap(({ file, text }) => [...text.matchAll(/^export (?:async )?(?:const|let|function|class|type|interface) (\w+)/gm)]
    .filter(([, name]) => !elsewhere(file, (other) => new RegExp(`\\b${name}\\b`).test(other)))
    .map(({ index, 1: name }) => `${file}:${lineOf(text, index)}｜export ${name}：只有這個檔案自己用`))
  return [...lonely, ...own, ...options, ...exports]
}

// 4. Trials

const trials = /量完就拿掉|看完就拿掉|試完就拿掉|暫時的[：:。]|\bTemporary:|\bA trial that does not stay\b|\b(?:TODO|FIXME|XXX|HACK)\b/
/** A comment that a compiler could read: it ends like code and has no sentence in it. */
const code = /^\s*(?:\/\/|#)\s*(?:(?:(?:private |public |static )*(?:let|var|func|const|import|return|guard|struct) .*[({=;)\]]|\.[a-z]\w+\([^。，]*\)|[}\])]+[;,)]*)\s*)$/

/** Every line of ours that `is` says something about. */
const linesThat = (is, kinds) => (all) => all.filter(({ file }) => !isManaged(file) && !file.endsWith('/leftovers.mjs') && kinds.test(file) && !file.includes('/generated/'))
  .flatMap(({ file, text }) => text.split('\n').flatMap((line, index) => (is.test(line) ? [`${file}:${index + 1}｜${line.trim().slice(0, 80)}`] : [])))

// 4. Twice

/** This many characters in a row are no coincidence. */
const long = 20

/** The specifications, and the documents of the library. Those of the web come from the design system. */
const isDocument = (file) => /\.spec\.md$/.test(file) || /^(?:governance\/overlay|packaging\/skills\/[\w-]+\/[\w-]+|docs\/ios-[\w-]+|packaging\/template\/governance\/overlay)\.md$/.test(file)
/** A UI test says the number again on purpose: it has to notice when the library changes it. */
const isOwnSwift = (file) => /^(?:Sources|Catalog)\/.*\.swift$/.test(file) && !file.includes('UITests/')
const isTestOrRun = (file) => /^(?:Catalog\/\w+UITests|Tests)\/.*\.swift$|^\.github\/workflows\//.test(file) && !isManaged(file)
const isScript = (file) => /^(?:scripts\/ios|packaging\/cli|apps\/template\/src\/ios)\/.*\.(?:mjs|ts|tsx|sh)$/.test(file) || /^(?:Sources|Catalog)\/.*\.json$/.test(file)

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
 * docs/ios-use.md is the README of the package, with skills/ios-app/SKILL.md. */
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

const namedNumber = /^\s*(?:(?:public|private|fileprivate|static|package) )*(?:let|var) (\w+)(?:: (?:CGFloat|Double|Int))? = (-?\d+(?:\.\d+)?(?: ?\/ ?\d+)?)\s*(?:\/\/.*)?$/
/** What sets a distance or a size of a part of iOS. How large a picture of an example is, is a matter of that example. */
const setNumber = /\.(listSectionSpacing|listRowSpacing|listRowInsets|contentMargins|safeAreaPadding|listSectionMargins|cornerRadius|minimumScaleFactor)\((?:[^()]*[ (,])?(\d+(?:\.\d+)?)\)/g

function numbersTwice(files) {
  const homes = new Map()
  const add = (key, where) => homes.set(key, [...homes.get(key) ?? [], where])
  for (const { file, text } of files) {
    for (const [index, line] of text.split('\n').entries()) {
      if (/^\s*\/\//.test(line)) continue
      const [, name, value] = namedNumber.exec(line) ?? []
      if (name && file.startsWith('Sources/') && !['0', '1'].includes(value)) add(`${name} = ${value}`, `${file}:${index + 1}`)
      for (const [, what, number] of line.matchAll(setNumber)) if (number !== '0') add(`.${what}(${number})`, `${file}:${index + 1}`)
    }
  }
  const filesOf = (list) => new Set(list.map((one) => one.replace(/:\d+$/, '')))
  return [...homes].filter(([, list]) => filesOf(list).size > 1).map(([key, list]) => `${list.join(' 和 ')}｜${key}`)
}

function wordsTwice(files) {
  const homes = new Map()
  for (const { file, text } of files) {
    for (const [key, { shouldTranslate }] of Object.entries(JSON.parse(text).strings)) {
      if (shouldTranslate !== false) homes.set(key, [...homes.get(key) ?? [], basename(file)])
    }
  }
  return [...homes].filter(([, list]) => list.length > 1).map(([key, list]) => `${list.join(' 和 ')}｜${key}`)
}

// 5. Pointers

const inBrackets = '「((?:[^「」]|「[^「」]*」)+)」'
/** 「見 Layout 規格的「左右邊距」」, `Layout.spec.md 「誰到誰」`, 「誰到誰」 in Layout.spec.md. */
const pointers = [
  { form: new RegExp(`([\\w./-]+\\.md)\`?\\)? ?的? ?${inBrackets}`, 'g'), of: ([, document, part]) => ({ document, part }) },
  { form: new RegExp(`(?<![\\w.])([A-Z][A-Za-z]+)\`? ?規格 ?的? ?${inBrackets}`, 'g'), of: ([, name, part]) => ({ document: `${name}.spec.md`, part }) },
  { form: new RegExp(`${inBrackets} (?:in|of) \`?([\\w./-]+\\.md)`, 'g'), of: ([, part, document]) => ({ document, part }) },
]
const link = /\]\((?!https?:|mailto:|#)([^)\s#]*[./][^)\s#]*)(?:#[^)]*)?\)/g
const command = /\bnpm run (?:-s |--silent )?([a-z][\w-]*(?::[\w-]+)*)(?![\w:])/g
const pathInText = /(?<![\w@./<*$}-])((?:[\w@.-]+\/)+[\w@.+-]+\.(?:swift|mjs|ts|tsx|md|json|sh|yml|xcstrings))(?![\w*/<-])/g

const picture = /`([a-z]\w*)-([a-z0-9-]+)(?:\/[\w-]+)?`/g
const suffix = new RegExp(`(?:${Object.values(devices).map((device) => device.suffix).filter(Boolean).join('|')})$`)
/** An example that somebody took away, and a rule that still rests on its picture. Tests record some under a name of their own. */
function gone(everything) {
  const examplesOf = new Map(everything.filter(({ file }) => file.endsWith('.examples.json')).map(({ text }) => JSON.parse(text))
    .map(({ component, examples }) => [component.toLowerCase(), examples.map(({ id }) => id)]))
  return ([, component, id]) => examplesOf.has(component) && ![id, id.replace(suffix, '')].some((one) => examplesOf.get(component).includes(one))
    && !hasScreen(`${component}-${id}`) && !hasMeasure(`${component}-${id}`)
}

/** What a document can be asked for: its headings and the first cells of its rows, also only up to 「：」 or 「，」. */
const partsOf = (text) => new Set(text.split('\n').flatMap((line) => {
  const heading = /^#{1,6} (.+)$/.exec(line)?.[1]?.trim()
  const name = heading ?? (line.startsWith('|') ? line.replace(/^\|/, '').split('|')[0].trim() : '')
  return name ? [name, name.split(/[：，]/)[0]] : []
}))
/** Only the folders of this repository: a product has others, and the documents for it speak of them. The mirror is a file
 * that only a company without npm has, and Example and Known are what the checks try themselves on. */
const isInHere = (one) => /^(?:Sources|Catalog|scripts|packaging|docs|governance|apps\/template)\//.test(one) && one !== 'governance/npm-registry.json' && !isTrial(one)
const isTrial = (one) => /\b(?:Example|Known)\./.test(one)

function pointsNowhere(everything) {
  const [all, texts] = [everything.map(({ file }) => file), new Map(everything.map(({ file, text }) => [file, text]))]
  const files = everything.filter(({ file }) => isDocument(file) || isOwnSwift(file) || isScript(file) || /^(?:packaging\/template\/(?:.*\/)?)?README\.md$/.test(file))
  const commands = Object.keys({ ...JSON.parse(texts.get('package.json')).scripts, ...ownScripts })
  const isGone = gone(everything)
  const found = (name) => all.filter((file) => file === name || file.endsWith(`/${name}`))
  const parts = new Map()
  const partsIn = (file) => parts.get(file) ?? parts.set(file, partsOf(texts.get(file) ?? '')).get(file)
  return files.flatMap(({ file, text }) => text.split('\n').flatMap((line, index) => {
    const where = `${file}:${index + 1}`
    const toParts = pointers.flatMap(({ form, of }) => [...line.matchAll(form)].map(of)).flatMap(({ document, part }) => {
      if (isTrial(document) || part.includes('${')) return []
      const targets = found(document.replace(/^(?:\.\.?\/)+/, ''))
      if (targets.length === 0) return [`${where}｜沒有 ${document} 這個檔案`]
      return targets.some((target) => partsIn(target).has(part)) ? [] : [`${where}｜${document} 裡沒有「${part}」這一段`]
    })
    const toFiles = [...line.matchAll(pathInText)].map(([, one]) => one)
      .filter(isInHere)
      .filter((one) => found(one).length === 0 && !all.includes(posix.normalize(join(dirname(file), one))))
      .map((one) => `${where}｜沒有 ${one} 這個檔案`)
    const toLinks = !file.endsWith('.md') ? [] : [...line.matchAll(link)].map(([, one]) => one)
      .filter((one) => !all.includes(posix.normalize(join(dirname(file), one))))
      .map((one) => `${where}｜沒有 ${one} 這個檔案`)
    const toCommands = [...line.matchAll(command)].filter(([, one]) => !commands.includes(one)).map(([, one]) => `${where}｜沒有 npm run ${one}`)
    const toPictures = isDocument(file) || isOwnSwift(file) ? [...line.matchAll(picture)].filter(isGone).map(([name]) => `${where}｜沒有 ${name} 這張圖`) : []
    return [...new Set([...toParts, ...toFiles, ...toLinks, ...toCommands, ...toPictures])]
  }))
}

// 6. What the user decided

function decidedElsewhere(text, decided) {
  const [, number, list] = /使用者說過可以不同的只有(.)樣，靠近的不算：([^。]*)。/.exec(text) ?? []
  if (!list) return ['governance/overlay.md 裡找不到「使用者說過可以不同的只有…樣，靠近的不算：…。」這一句']
  const listed = list.split('、')
  const count = '零一二三四五六七八九十'.indexOf(number)
  const isSame = listed.length === decided.length && decided.every((one) => listed.includes(one)) && count === decided.length
  return isSame ? [] : [`governance/overlay.md 說的是${listed.join('、')}（${count} 樣），程式裡是${decided.join('、')}（${decided.length} 樣）`]
}

// What grows

/** So many bytes stand before the reasons, and are read before the first line of a product. `Layout` holds the rules for all of them. */
const most = ({ file }) => (file.endsWith('/Layout.spec.md') ? 19_300 : 12_800)
const tooLong = (all) => all.filter(({ file }) => file.endsWith('.spec.md')).flatMap((one) => {
  const size = Buffer.byteLength(one.text.split(new RegExp(`^## (?:${reasons.join('|')})$`, 'm'))[0])
  return size > most(one) ? [`${one.file}｜${size} 位元組，最多 ${most(one)}`] : []
})

/** So many lines in a row, without brackets and comments. */
const copied = 12
function codeTwice(all) {
  const seen = new Map()
  return all.flatMap(({ file, text }) => {
    const lines = text.split('\n').map((line, index) => ({ line: line.trim(), place: `${file}:${index + 1}` })).filter(({ line }) => line.length > 2 && !line.startsWith('//'))
    let last = -Infinity
    return lines.slice(0, 1 - copied).flatMap(({ place }, at) => {
      const code = lines.slice(at, at + copied).map(({ line }) => line).join('\n')
      const first = seen.get(code)
      if (!first) seen.set(code, place)
      if (!first || at < last + copied) return []
      last = at
      return [`${place} ↔ ${first}`]
    })
  })
}

/** A word of Swift. A name that somebody chose may also be `SampleData.places`. Behind a point, before a bracket and before a colon it is none. */
const wordOfSwift = /(?<name>(?<![.\w])(?!(?:if|else|guard|let|var|func|nil|true|false|return|in|switch|case|for|while|try|await|some|init)\b)(?:[A-Z]\w*\.)?[$a-z_]\w*(?![\w(:]))|"\s*"|\w+|[=!<>]=|&&|\|\||\?\?|->|\S/g
const turn = (one) => '{(['.includes(one) - '})]'.includes(one)
/** To the end of the first braces, and of every `else` behind them. */
function toEnd(words) {
  let depth = 0
  return words.slice(0, 1 + words.findIndex(({ says }, at) => (depth += turn(says)) <= 0 && says === '}' && words[at + 1]?.says !== 'else'))
}
/** `guard a else { return }` with what follows is `if a { … }`. */
function asIf(words) {
  const end = words.findIndex(({ says }) => says === 'else')
  return [{ says: 'if' }, ...words.slice(1, end), { says: '{' }, ...words.slice(end + toEnd(words.slice(end)).length)]
}
/** What a function or a property does. What is only kept, as `var query = ""`, does nothing. */
function bodyOf(words) {
  let depth = 0
  const open = words.findIndex(({ says }, at) => {
    const isHere = at > 0 && depth === 0 && /^(?:[{}=@]|var|let|func|init)$/.test(says)
    depth += turn(says)
    return isHere
  })
  return words[open]?.says === '{' ? toEnd(words.slice(open)) : []
}
const changed = /^(?:append|insert|remove|removeAll|toggle|formUnion|formIntersection|subtract)$/
/** Whether it changes something, and makes no view: what is on a page, SwiftUI says in the same words everywhere. */
const changes = (words) => !words.some(({ says }, at) => /^[A-Z]/.test(says) && /^[({]$/.test(words[at + 1]?.says))
  && words.some(({ says }, at) => (says === '=' && words[at - 1].isName && !/^(?:let|var)$/.test(words[at - 2].says)) || (changed.test(says) && words[at - 1].says === '.'))

/** A function that only hands its own values on, as to a view of iOS, decides nothing: it is a call. */
const decides = (words) => words.slice(1).some(({ says }) => /^(?:[{=?<>+*/-]|[=!<>]=|&&|\|\||\?\?|guard|switch)$/.test(says))

/** From so many words on, what was the same in two places was a copy each time. Shorter is only how Swift is written: `if !isOpen { query = "" }`. */
const decided = 12
/** What stays in these files for now, and why. Once more in another file, or repaired in one of them, it is red again. */
const decidedFor = {
  // CatalogApp is on every recorded screen, and SelectionChoices on 55: both wait until everything is recorded anyway (TASK-24).
  'CatalogApp.swift ↔ AddPhotosMenu.swift': 'whether there is a value',
  'SetBinding.swift ↔ SelectionChoices.swift': 'whether something is in a set',
}
/** What is decided with `if` or `guard` and changes something, and what a function does, in two places. Names may differ. */
function decidedTwice(all) {
  const homes = new Map()
  for (const { file, text } of all) {
    const words = [...bare(text).matchAll(wordOfSwift)].map(({ index, 0: { length }, groups }) => ({ index, says: text.slice(index, index + length), isName: Boolean(groups.name) }))
    for (const [at, { says, index }] of words.entries()) {
      if (!/^(?:if|guard|func|var)$/.test(says)) continue
      const isBody = says === 'func' || says === 'var'
      const rest = words.slice(at)
      const part = isBody ? bodyOf(rest) : toEnd(says === 'guard' ? asIf(rest) : rest).slice(0, decided)
      if (part.length < decided || !(isBody ? decides(part) : changes(part))) continue
      const names = [...new Set(part.filter(({ isName }) => isName).map((one) => one.says))]
      const key = part.map((one) => (one.isName ? `$${names.indexOf(one.says)}` : one.says)).join(' ')
      homes.set(key, [...homes.get(key) ?? [], { place: `${file}:${lineOf(text, index)}`, code: part.map((one) => one.says).join(' ') }])
    }
  }
  const found = [...homes.values()].filter((list) => list.length > 1).map((list) => ({ where: list.map(({ place }) => place).join(' ↔ '), code: list[0].code.slice(0, 100) }))
  const filesOf = ({ where }) => where.replace(/[^ ]*\/|:\d+/g, '')
  return [
    ...found.filter((one) => !decidedFor[filesOf(one)]).map(({ where, code }) => `${where}｜${code}`),
    ...Object.keys(decidedFor).filter((files) => !found.some((one) => filesOf(one) === files)).map((files) => `leftovers.mjs｜decidedFor 的「${files}」不用了，拿掉`),
  ]
}

// All of it

const always = {
  '沒有人用的 Swift': unusedInSwift,
  '範例沒有寫進它的 JSON': unlisted,
  '只給測試用的範例，沒有測試打開': openedByNobody,
  '沒有人用的工具': unusedScripts,
  '兩個同名的型別，建置不起來': twice,
  '沒有合完的': linesThat(/^(?:<{7}|>{7}) /, /\.(?:swift|mjs|ts|tsx|json|sh|yml|md)$/),
  '寫在註解裡的程式': linesThat(code, /\.(?:swift|mjs|ts|tsx)$/),
  '同一句話寫在兩個地方：留一處，其他的寫「見 X 規格的「…」」': (all) => sentencesTwice(all.filter(({ file }) => isDocument(file))),
  '同一個數字寫在兩個 Swift 檔案：給它一個名字，兩邊都用那個名字': (all) => numbersTwice(all.filter(({ file }) => isOwnSwift(file))),
  '同樣的字寫在兩個 .xcstrings：移到 Common.xcstrings': (all) => wordsTwice(all.filter(({ file }) => /^Sources\/.*\.xcstrings$/.test(file))),
  '同一段程式寫在兩個地方：做成一個，兩邊都用它': (all) => codeTwice(all.filter(({ file }) => isOwnSwift(file) || isTestOrRun(file) || (isScript(file) && !file.endsWith('.json')))),
  '同一個判斷或函式寫在兩個地方，名稱不同也算：做成一個，兩邊都用它': (all) => decidedTwice(all.filter(({ file }) => isOwnSwift(file) || /^packaging\/template\/.*\.swift$/.test(file))),
  '規格太長，做產品的人讀不完：拿掉一句，或移到「不是 iOS 給的」': tooLong,
  '指到不存在的地方': pointsNowhere,
  '使用者決定的，兩個地方寫得不一樣': (all) => decidedElsewhere(all.find(({ file }) => file === 'governance/overlay.md').text, allowedByUser),
}
/** Somebody is working on these, or they wait for a recording. */
const untilRelease = {
  '走過 iOS 的 app，沒有一份規格用那些畫面': walksWithoutReader,
  '還沒拿掉的試驗': linesThat(trials, /\.(?:swift|mjs|ts|tsx|json|sh|yml|md)$/),
}
const listsOf = (kinds, all = files()) => Object.fromEntries(Object.entries(kinds).map(([title, find]) => [title, find(all)]))

export const check = ({ isRelease } = {}) => ({ ...listsOf(isRelease ? { ...always, ...untilRelease } : always), '沒有說從哪裡來的圖': withoutSource() })
export const notes = ({ isRelease } = {}) => (isRelease ? {} : listsOf(untilRelease))

export function selftest() {
  const all = files()
  const textOf = (ending) => all.find(({ file }) => file.endsWith(ending)).text
  const twin = 'Sources/AppDesignSystem/Components/Example/Example.spec.md'
  // What there is really, once more in another file.
  const inTag = saidIn(textOf('/Tag.spec.md')).map(({ part }) => part).find((part) => !part.includes('「') && [...part].filter(isHan).length > long)
  const number = all.filter(({ file }) => file.startsWith('Sources/') && file.endsWith('.swift')).flatMap(({ text }) => text.split('\n')).map((line) => namedNumber.exec(line)).filter((one) => one && one[2].length > 1).map(([, name, value]) => `${name} = ${value}`)[0]
  const known = Object.keys(JSON.parse(textOf('/Common.xcstrings')).strings)[0]
  // In pieces, because this file is read as well.
  const [nobody, folder] = ['nobody', 'Catalog/Catalog/Components/Example']
  const broken = {
    '沒有人用的 Swift': [['Sources/AppDesignSystem/Example.swift', 'struct NobodyUsesThis {}\n']],
    // Others read that walk, its name is made of a value, and it looks at something that no specification speaks of.
    '走過 iOS 的 app，沒有一份規格用那些畫面': ['segments").shoot("', '\\(word)-', `${nobody}"); XCTAssert("`]
      .map((name) => [`${'Catalog'}/CatalogUITests/ExampleWalk.swift`, `    func test${nobody}() {\n        let word = "page"; SystemApp("${name}${nobody}").shoot("list")\n    }\n`]),
    '只給測試用的範例，沒有測試打開': [[`${folder}/Example.examples.json`, JSON.stringify({ component: 'Example', examples: [{ id: nobody, only: 'test' }] })]],
    '範例沒有寫進它的 JSON': [[`${folder}/ExampleExamples.swift`, '        case "nobody-lists": Color.red\n']],
    '沒有人用的工具': [
      [`scripts/ios/${nobody}.mjs`, ''], ['scripts/ios/kept.mjs', `export const ${nobody}TakesThis = 1\nconst isIt = process.argv.includes('--${nobody}-asks')\n`],
      ['package.json', JSON.stringify({ scripts: { [`ios:${nobody}-runs`]: 'true' } })],
    ],
    '兩個同名的型別，建置不起來': [['Sources/AppDesignSystem/Example.swift', 'private struct Tag {}\n', 'Sources']],
    '沒有合完的': [['Catalog/Example.md', `${'<'.repeat(7)} HEAD\n`]],
    '還沒拿掉的試驗': [['Sources/AppDesignSystem/Example.swift', '// Temporary: until tomorrow\n']],
    '寫在註解裡的程式': [['Sources/AppDesignSystem/Example.swift', '        // .padding(12)\n']],
    '同一句話寫在兩個地方：留一處，其他的寫「見 X 規格的「…」」': [[twin, `- ${inTag}\n`, 'Sources'], [twin, `| 項目 | 為什麼 | 依據 |\n|---|---|---|\n| 甲 | ${inTag} | — |\n`, 'Sources']],
    '同一個數字寫在兩個 Swift 檔案：給它一個名字，兩邊都用那個名字': [['Sources/AppDesignSystem/Example.swift', `  static let ${number}\n`, 'Sources']],
    '同樣的字寫在兩個 .xcstrings：移到 Common.xcstrings': [['Sources/AppDesignSystem/Example.xcstrings', JSON.stringify({ strings: { [known]: {} } }), 'Common']],
    '同一段程式寫在兩個地方：做成一個，兩邊都用它': [
      ['Sources/AppDesignSystem/Example.swift', textOf('/Tag.swift'), 'Sources'], ...['Tests/Example', 'Catalog/CatalogUITests/Example'].map((name) => [`${name}.swift`, textOf('/Tag.swift')]), ['.github/workflows/example.yml', textOf('workflows/ios.yml')],
    ],
    // Once with `if` and once with `guard`, and a function. All of the names are others.
    '同一個判斷或函式寫在兩個地方，名稱不同也算：做成一個，兩邊都用它': [
      ['if width == .compact, picked == nil { picked = rooms.last?.id }', 'guard size == .compact, open == nil else { return }\n        open = Room.all.last?.id'],
      ['times = now == new ? times + 1 : 0\n        now = new', 'taps = key == one ? taps + 1 : 0\n        key = one'],
    ].map((twins) => ['Sources/AppDesignSystem/Example.swift', twins.map((code, at) => `struct Example${at} {\n    func example${at}() {\n        ${code}\n    }\n}\n`).join('')]),
    '規格太長，做產品的人讀不完：拿掉一句，或移到「不是 iOS 給的」': [[twin, `# Example\n\n${'很長'.repeat(2200)}\n`]],
    '指到不存在的地方': [`見 Layout 規格的「${'沒有這一段'}」。`, `見 governance/overlay.md「${'沒有這一段'}」。`, `見 docs/${'ios-nothing'}.md。`, `見[說明](${'nothing'}.md)。`, `跑 npm run ${'ios:nothing'}。`, `看得到（\`tag-${'nobody'}\`）。`].map((text) => [twin, text]),
    '使用者決定的，兩個地方寫得不一樣': [['governance/overlay.md', textOf('governance/overlay.md').replace('分類色、', '')]],
  }
  for (const [title, cases] of Object.entries(broken)) {
    const find = { ...always, ...untilRelease }[title]
    const before = find(all)
    for (const [file, text, start = file] of cases) {
      const news = find([...all.filter((one) => one.file !== file), { file, text }]).filter((line) => !before.includes(line) && line.startsWith(start))
      assert.ok(news.length > 0, `${title}: ${file} with „${text.trim().slice(0, 60)}“ is not found`)
    }
  }
  assert.equal(decidedTwice([]).length, Object.keys(decidedFor).length, 'what is excused and not twice any more has to go')
  return `每一種多出來的東西都找得到（${Object.values(broken).flat().length} 種）`
}
