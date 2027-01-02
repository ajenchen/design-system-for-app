#!/usr/bin/env node
// Somebody who did not make it has looked at everything that people see, since it was last changed. The scripts find what has
// a number or a name. Whether something is right for a person takes a person or an agent: of 24 faults that nobody had
// thought of before the scripts found 7. One reader with five questions found all 24, and stopped none of 14 harmless changes.
//
// The questions have one home, the last step of ios-app/SKILL.md. What is read is a component, a product, or a part of the
// app. read.json has who read it last, at which commit, and how many places have to change. A reading holds until the code,
// the words, the specification or iOS change, for another iOS draws other pictures; a comment changes nothing.
//
// The rules are a part as well. They have the questions of rule-questions.json, real situations with the right answers, also
// some that no rule names: whoever reads answers from the text alone, and somebody else compares. A wrong answer is a sentence
// to repair. Everybody reads the rules before every work, so each file has a limit, its size after somebody made it as short
// as it can be, and in the files that everybody reads each line has a question: a line that no question needs is not needed.
//
//   npm run ios:clean -- --release                                        red while something is not read. In a product: ios:check
//   node scripts/ios/reading.mjs --ask [part …]                           what the reader gets: what changed, and the pictures that did
//   node scripts/ios/reading.mjs --read <part,part|all> <who> <how many>  what the reader found: 0 when nothing has to change
//   In a product the same words stand behind npm run ios:check --
import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { dirname, join, relative, sep } from 'node:path'
import { devicesOf, exampleName, productName } from '../../apps/template/src/ios/graph.ts'
import { products, sets } from './definitions.mjs'
import { app, build, definitions, root, specs } from './project.mjs'
import { picturesSince, sinceIn, writeSince } from './since.mjs'
import { withoutComments } from './swift-names.mjs'

const file = specs ? join(root, 'scripts/ios/read.json') : join(root, app, 'read.json')
const workflow = join(root, specs ? 'packaging/skills/ios-app/SKILL.md' : 'node_modules/@qijenchen/app-design-system/skills/ios-app/SKILL.md')
const iOS = readFileSync(new URL('./ios-version', import.meta.url), 'utf8').trim()
const command = specs ? 'node scripts/ios/reading.mjs' : 'npm run ios:check --'
const others = '其他'
const rules = '規則'
/** Who reads which files, and what they are asked. */
const groups = specs ? JSON.parse(readFileSync(join(root, 'scripts/ios/rule-questions.json'), 'utf8')) : {}
/** Who asks lives in one of the two repositories, and the files of the other one are not there. */
const roles = { library: '你在改元件庫。', product: '你在用元件庫做一個 iOS app。那個 repo 是另一個，裡面只有下面這幾份。' }

/** The folders whose folders are a part each. What lies beside them belongs to `others`. */
const folders = specs ? [specs, join(definitions, 'Components'), join(definitions, 'Products'), dirname(specs), definitions] : [definitions]
function partOf(path) {
  for (const folder of folders) {
    const [first, ...more] = relative(folder, path).split(sep)
    if (first !== '..' && more.length > 0) return first.endsWith('.xcassets') ? others : first
  }
  return others
}
/** The measures and the pairs are evidence for a script. */
const isSeen = (path) => /\.(?:swift|md|json|xcstrings)$/.test(path) && !/\.(?:measures|pairs)\.json$/.test(path)
const contentOf = (path) => (path.endsWith('.swift') ? withoutComments(readFileSync(path, 'utf8'), '//') : readFileSync(path, 'utf8'))

/** Each part with its files and a word that changes with them. */
function parts() {
  const top = folders.filter((folder) => !folders.some((other) => other !== folder && folder.startsWith(other + sep)))
  const files = top.flatMap((folder) => readdirSync(folder, { recursive: true }).map((name) => join(folder, name))).filter(isSeen).toSorted()
  const ruled = Object.values(groups).flatMap((group) => Object.keys(group.files)).map((name) => join(root, name))
  return Object.fromEntries([...(ruled.length > 0 ? [[rules, ruled]] : []), ...[...Map.groupBy(files, partOf)].toSorted(([a], [b]) => a.localeCompare(b))].map(([name, its]) => {
    const hash = createHash('sha256')
    for (const path of its) hash.update(relative(root, path)).update(contentOf(path))
    return [name, { files: its.map((path) => relative(root, path)), sign: hash.digest('hex').slice(0, 10) }]
  }))
}
const readings = () => (existsSync(file) ? JSON.parse(readFileSync(file, 'utf8')) : {})

/** What nobody has read as it is now, or where the reader wants something changed. */
const open = (all = parts(), read = readings()) => Object.entries(all).flatMap(([name, { sign }]) => {
  const last = read[name]
  if (!last) return [{ name, why: '還沒有人看過' }]
  if (last.sign !== sign) return [{ name, why: `${last.reader}在 ${last.commit} 看過，後來又改了`, since: last.commit }]
  if (last.iOS !== iOS) return [{ name, why: `${last.reader}看的是 iOS ${last.iOS} 的圖，現在是 ${iOS}` }]
  return last.wrong > 0 ? [{ name, why: `${last.reader}說有 ${last.wrong} 處要改`, since: last.commit }] : []
})

const title = `沒參與做的人還要看（${command} --ask）`
export const notRead = () => open().map(({ name, why }) => `${name}｜${why}`)

/** What is wrong with the rules before anybody reads them. */
function wrongRules(all = groups, get = (name) => readFileSync(join(root, name), 'utf8')) {
  const plain = (name) => get(name).replace(/`|\*\*/g, '').split('\n')
  return Object.values(all).flatMap(({ files, questions }) => {
    const [words, text] = [questions.flatMap(({ on }) => on), Object.keys(files).flatMap(plain).join('\n')]
    return [
      ...Object.entries(files).flatMap(([name, { limit, everyLine }]) => {
        const size = Buffer.byteLength(get(name))
        return [
          ...(size > limit ? [`${name}｜${size} 位元組，最多 ${limit}：拿掉一句，或移到用得到它的地方`] : []),
          ...(everyLine ? plain(name).filter((line) => (line.match(/\p{Script=Han}/gu) ?? []).length >= 12 && !words.some((one) => line.includes(one))) : [])
            .map((line) => `${name}｜沒有題目：寫一題真的會遇到的事，或拿掉「${line.slice(0, 60)}」`),
        ]
      }),
      ...questions.filter(({ on }) => !on?.length || on.some((one) => !text.includes(one))).map(({ q }) => `題目靠的字不見了，改 on 和答案，或拿掉那一題｜${q}`),
    ]
  })
}
export const check = ({ isRelease } = {}) => ({ '規則（rule-questions.json）': wrongRules(), ...(isRelease && { [title]: notRead() }) })
export function notes({ isRelease } = {}) {
  const names = isRelease ? [] : open().map(({ name }) => name)
  return names.length > 0 ? { [title]: [`發佈前：${names.join('、')}`] } : {}
}

const git = (...rest) => spawnSync('git', rest, { cwd: root, encoding: 'utf8' })

const recorded = join(build, 'recordings')
/** Every recording, with the part that it belongs to. */
const shown = [
  ...sets.flatMap(({ file, component, examples }) => examples.flatMap((example) => devicesOf(example).map((device) => [exampleName(component, example.id, device), partOf(file)]))),
  ...products.flatMap(({ file, name, flow }) => devicesOf(flow).map((device) => [productName(name, device), partOf(file)])),
]
/** What has no recordings of its own, such as what several components use, can be seen in all of them. */
const isSeenIn = (name, part, all) => name === part || name === others || !all.some(([, one]) => one === name)

/** The recordings that show other code than the one here, or are missing. */
function outdated() {
  const [tool, ...words] = specs ? ['plan-recordings.mjs', 'check'] : ['record.mjs', '--changed', '--list']
  const { stdout, stderr } = spawnSync(process.execPath, [join(import.meta.dirname, tool), ...words], { encoding: 'utf8' })
  assert(stdout, stderr)
  return stdout.split(/\s/)
}

const compared = new Map()
/** Whether what is so since `commit` was so when somebody read at `since`. */
function wasSeen(commit, since) {
  const key = `${commit} ${since}`
  if (!compared.has(key)) compared.set(key, Boolean(commit && since) && git('merge-base', '--is-ancestor', commit, since).status === 0)
  return compared.get(key)
}

/** The pictures that look different since somebody read these parts, and those of which nobody can say it. */
function pictures(parts, { folder = recorded, all = shown, old = outdated(), isSeen = wasSeen } = {}) {
  const before = sinceIn(folder)
  const theirs = all.map(([recording, part]) => ({ recording, readings: parts.filter(({ name }) => isSeenIn(name, part, all)) })).filter(({ readings }) => readings.length > 0)
  const late = theirs.filter(({ recording }) => old.includes(recording)).map(({ recording }) => recording)
  const changed = theirs.filter(({ recording }) => !late.includes(recording)).flatMap(({ recording, readings }) => {
    const now = Object.entries(picturesSince(join(folder, recording), undefined, before[recording]))
    const its = now.filter(([, [, commit]]) => readings.some(({ since }) => !isSeen(commit, since))).map(([name]) => name.replace('.png', ''))
    return its.length === 0 ? [] : [its.length === now.length ? recording : `${recording}（${its.join('、')}）`]
  })
  return [
    Object.keys(before).length === 0 ? '圖全部都看：沒有資料說哪些變了' : changed.length > 0 && `圖，沒有變的不列：${changed.join('、')}`,
    late.length > 0 && `還不是這份程式的圖，錄好再看：${late.length === theirs.length ? '全部' : late.join('、')}`,
  ].filter(Boolean).join('\n') || '圖沒有一張變了'
}

/** The part with the questions, as it stands in the workflow. */
const questionsIn = (text) => /^## [^\n]*沒參與做的人[^\n]*\n+([\s\S]*?)(?=^## )/m.exec(text)?.[1].match(/^1\. [\s\S]*?(?=\n\n.*--read)/m)?.[0].split(/\n+/) ?? []

const askRules = () => Object.entries(groups).flatMap(([name, { files, questions }]) => {
  const [first, ...rest] = Object.keys(files)
  return [`${roles[name]}先讀 ${first}；它或題目講到 ${rest.join('、')} 裡的事，就打開那一份找。別的檔案都不看。`,
    '一題一行，用一兩句話寫你會怎麼做，後面寫是照文中的哪幾個字；文中沒有就寫「文中沒有」和你會怎麼做。', ...questions.map(({ q }, index) => `${name} ${index + 1}. ${q}`)]
}).join('\n')

/** The parts that somebody names, with a comma or a space between them. */
function named(words, all) {
  const names = words.flatMap((word) => word.split(',')).filter(Boolean)
  const unknown = names.filter((name) => !all[name])
  assert(unknown.length === 0, `沒有 ${unknown.join('、')}。可以寫的：${Object.keys(all).join('、')}`)
  return names
}

function ask(words) {
  const all = parts()
  const wanted = named(words, all)
  const asked = open(all).filter(({ name }) => wanted.length === 0 || wanted.includes(name))
  if (asked.length === 0) return '每一個改動都有沒參與做的人看過'
  const what = asked.filter(({ name }) => name !== rules)
  const theirs = what.length < asked.length ? `${askRules()}\n\n問的人拿 rule-questions.json 的答案來比，再記下來：${command} --read ${rules} <誰> <幾題不對>` : ''
  if (what.length === 0) return theirs
  const folderOf = (paths) => [...new Set(paths.map((path) => dirname(path)))]
  const duo = Object.values(JSON.parse(readFileSync(new URL('./duo-rules.json', import.meta.url), 'utf8'))).flat().filter(([, , by]) => by === 'look')
  return [
    '你沒有參與做這些，也不問做的人為什麼。只看下面的改動和圖（在 build/recordings）、它們的規格和 Apple 的《人機介面指南》。每一個改動都問：',
    ...questionsIn(readFileSync(workflow, 'utf8')),
    `有 iPhone Duo 的圖，也對著 Apple 的這幾句看：\n${duo.map(([, says]) => `  ${says}…`).join('\n')}`,
    '回答：哪一行、誰會遇到什麼事、是哪一題看出來的。只寫你會擋下來的。',
    ...what.map(({ name, why, since }) => {
      const its = folderOf(all[name].files).join(' ')
      return `\n${name}｜${why}\n  ${since && git('cat-file', '-e', since).status === 0 ? `git diff ${since} -- ${its}` : `全部都看：${its}`}`
    }),
    `\n${pictures(what)}`,
    `\n看完由看的人記下來：${command} --read <哪幾個，或 all> <誰> <幾處要改>`,
    theirs && `\n── ${rules}，給另一個沒看過的人 ──\n${theirs}`,
  ].filter(Boolean).join('\n')
}

function write([names, reader, wrong]) {
  const all = parts()
  const wanted = names === 'all' ? open(all).map(({ name }) => name) : named([names ?? ''], all)
  assert(wanted.length > 0 && reader && /^\d+$/.test(wrong), `${command} --read <哪幾個，或 all> <誰> <幾處要改>`)
  const changed = git('status', '--porcelain', '--', ...wanted.flatMap((name) => all[name].files)).stdout
  assert(!changed, `先 commit，才說得出看的是哪一個：\n${changed}`)
  const commit = git('rev-parse', '--short', 'HEAD').stdout.trim()
  const now = { ...readings(), ...Object.fromEntries(wanted.map((name) => [name, { reader, date: new Date().toISOString().slice(0, 10), commit, iOS, wrong: Number(wrong), sign: all[name].sign }])) }
  // Where no run in the cloud says since when a picture looks like this, whoever has seen it does.
  if (existsSync(recorded)) {
    const since = sinceIn(recorded)
    for (const [name] of shown.filter(([, part]) => wanted.some((one) => isSeenIn(one, part, shown)))) {
      since[name] = picturesSince(join(recorded, name), commit, Object.fromEntries(Object.entries(since[name] ?? {}).filter(([, [, then]]) => wasSeen(then, commit))))
    }
    writeSince(recorded, since)
  }
  writeFileSync(file, `${JSON.stringify(Object.fromEntries(Object.entries(now).filter(([name]) => all[name]).toSorted(([a], [b]) => a.localeCompare(b))), null, 2)}\n`)
  return `${wanted.length} 個記下來了，在 ${relative(root, file)}`
}

/** `--ask` and `--read`, also for `ios:check` in a product. */
export function reading([mode, ...rest]) {
  if (mode === '--ask') return ask(rest)
  if (mode === '--read') return write(rest)
  return undefined
}

export function selftest() {
  const [all, last] = [{ Avatar: { sign: 'a' } }, { reader: 'B', commit: '1238180', iOS, sign: 'a', wrong: 0 }]
  const count = (read) => open(all, read).length
  assert.deepEqual([count({ Avatar: last }), count({}), count({ Avatar: { ...last, sign: 'b' } }), count({ Avatar: { ...last, wrong: 2 } }), count({ Avatar: { ...last, iOS: '26.0' } })], [0, 1, 1, 1, 1])
  assert.equal(questionsIn(readFileSync(workflow, 'utf8')).length, 6, 'The questions are not where the reader gets them from')
  const folder = mkdtempSync(join(tmpdir(), 'reading-'))
  try {
    for (const name of ['avatar-people', 'badge-row']) {
      mkdirSync(join(folder, name))
      for (const picture of ['dark.png', 'standard.png']) writeFileSync(join(folder, name, picture), name)
    }
    const says = (since, old = [], name = 'Avatar') => pictures([{ name, since }], { folder, all: [['avatar-people', 'Avatar'], ['badge-row', 'Badge']], old, isSeen: (commit, read) => commit <= read })
    assert.match(says(2), /^圖全部都看/, 'Nobody has written since when')
    const since = Object.fromEntries(['avatar-people', 'badge-row'].map((name) => [name, picturesSince(join(folder, name), 2)]))
    since['avatar-people']['dark.png'][1] = 3
    writeSince(folder, since)
    assert.deepEqual([says(3), says(2), says(1), says(undefined), says(2, [], 'Common'), says(3, ['avatar-people'])].map((one) => one.split('：').at(-1)),
      ['圖沒有一張變了', 'avatar-people（dark）', 'avatar-people', 'avatar-people', 'avatar-people（dark）', '全部'])
    writeFileSync(join(folder, 'avatar-people/standard.png'), 'another')
    assert.match(says(3), /avatar-people（standard）$/, 'Another picture than the one that somebody wrote it of')
  } finally {
    rmSync(folder, { recursive: true })
  }
  const text = '- 名單沒有放好就不能推，要先向使用者要來放好。\n- 改了距離就拿改之前和改之後的圖來比一次。\n'
  const wrong = (now, on = ['不能推', '來比一次']) => wrongRules({ library: { files: { 'a.md': { limit: Buffer.byteLength(text), everyLine: true } }, questions: [{ q: '', on }] } }, () => now).length
  assert.deepEqual([wrong(text), wrong(`${text} `), wrong(text, ['不能推']), wrong(text.slice(text.indexOf('\n')))], [0, 1, 1, 1], 'A rule that is too long, without a question, or gone')
  assert.deepEqual(named(['Avatar,Avatar', 'Avatar'], all).length, 3)
  assert.throws(() => named(['Avatr'], all), /沒有 Avatr/)
  const names = Object.keys(parts())
  assert(names.length > 1 && !names.includes('Components') && !names.includes('Products'), `A folder of parts is one part: ${names}`)
  return '自我檢查：沒有人看過的、看過以後又改的、看的是別版 iOS 的、還有地方要改的、太長和沒有題目的規則都找到；看過以後變了的圖才列，沒有資料就全部看'
}

if (import.meta.filename === process.argv[1]) console.log(reading(process.argv.slice(2)) ?? `${command} --ask | --read。檢查是 npm run ios:clean`)
