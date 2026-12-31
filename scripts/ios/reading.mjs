#!/usr/bin/env node
// Somebody who did not make it has looked at everything that people see, since it was last changed. The scripts find what has
// a number or a name. Whether something is right for a person takes a person or an agent: of 24 faults that nobody had
// thought of before the scripts found 7. One reader with five questions found all 24, and stopped none of 14 harmless changes.
//
// The questions have one home, the last step of ios-workflow.md. What is read is a component, a product, or a part of the
// app. read.json has who read it last, at which commit, and how many places have to change. A reading holds until the code,
// the words or the specification change; a comment changes nothing.
//
//   npm run ios:clean -- --release                                        red while something is not read. In a product: ios:check
//   node scripts/ios/reading.mjs --ask [part …]                           what the reader gets
//   node scripts/ios/reading.mjs --read <part,part|all> <who> <how many>  what the reader found: 0 when nothing has to change
//   In a product the same words stand behind npm run ios:check --
import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, relative, sep } from 'node:path'
import { app, definitions, root, specs } from './project.mjs'
import { withoutComments } from './swift-names.mjs'

const file = specs ? join(root, 'scripts/ios/read.json') : join(root, app, 'read.json')
const workflow = join(root, specs ? 'packaging/ios-workflow.md' : 'node_modules/@qijenchen/app-design-system/ios-workflow.md')
const command = specs ? 'node scripts/ios/reading.mjs' : 'npm run ios:check --'
const others = '其他'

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
  return Object.fromEntries([...Map.groupBy(files, partOf)].toSorted(([a], [b]) => a.localeCompare(b)).map(([name, its]) => {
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
  return last.wrong > 0 ? [{ name, why: `${last.reader}說有 ${last.wrong} 處要改`, since: last.commit }] : []
})

const title = `沒參與做的人還要看（${command} --ask）`
export const notRead = () => open().map(({ name, why }) => `${name}｜${why}`)
export const check = ({ isRelease } = {}) => (isRelease ? { [title]: notRead() } : {})
export function notes({ isRelease } = {}) {
  const names = isRelease ? [] : open().map(({ name }) => name)
  return names.length > 0 ? { [title]: [`發佈前：${names.join('、')}`] } : {}
}

const git = (...rest) => spawnSync('git', rest, { cwd: root, encoding: 'utf8' })
/** The part with the questions, as it stands in the workflow. */
const questionsIn = (text) => /^## [^\n]*沒參與做的人[^\n]*\n+([\s\S]*?)(?=^## )/m.exec(text)?.[1].match(/^\d\. .*$/gm) ?? []

function ask(wanted) {
  const all = parts()
  const what = open(all).filter(({ name }) => wanted.length === 0 || wanted.includes(name))
  if (what.length === 0) return '每一個改動都有沒參與做的人看過'
  const folderOf = (paths) => [...new Set(paths.map((path) => dirname(path)))]
  const duo = Object.values(JSON.parse(readFileSync(new URL('./duo-rules.json', import.meta.url), 'utf8'))).flat().filter(([, , by]) => by.split(', ').includes('look'))
  return [
    '你沒有參與做這些，也不問做的人為什麼。只看下面的改動、它們的規格、build/recordings 裡的圖和 Apple 的《人機介面指南》。每一個改動都問：',
    ...questionsIn(readFileSync(workflow, 'utf8')),
    `有 iPhone Duo 的圖，也對著 Apple 的這幾句看：\n${duo.map(([, says]) => `  ${says}…`).join('\n')}`,
    '回答：哪一行、誰會遇到什麼事、是哪一題看出來的。只寫你會擋下來的。',
    ...what.map(({ name, why, since }) => {
      const its = folderOf(all[name].files).join(' ')
      return `\n${name}｜${why}\n  ${since && git('cat-file', '-e', since).status === 0 ? `git diff ${since} -- ${its}` : `全部都看：${its}`}`
    }),
    `\n看完由看的人記下來：${command} --read <哪幾個，或 all> <誰> <幾處要改>`,
  ].join('\n')
}

function write([names, reader, wrong]) {
  const all = parts()
  const wanted = names === 'all' ? open(all).map(({ name }) => name) : names?.split(',') ?? []
  assert(wanted.length > 0 && reader && /^\d+$/.test(wrong) && wanted.every((name) => all[name]), `${command} --read <哪幾個，或 all> <誰> <幾處要改>。可以寫的：${Object.keys(all).join('、')}`)
  const changed = git('status', '--porcelain', '--', ...wanted.flatMap((name) => all[name].files)).stdout
  assert(!changed, `先 commit，才說得出看的是哪一個：\n${changed}`)
  const commit = git('rev-parse', '--short', 'HEAD').stdout.trim()
  const now = { ...readings(), ...Object.fromEntries(wanted.map((name) => [name, { reader, date: new Date().toISOString().slice(0, 10), commit, wrong: Number(wrong), sign: all[name].sign }])) }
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
  const [all, last] = [{ Avatar: { sign: 'a' } }, { reader: 'B', commit: '1238180', sign: 'a', wrong: 0 }]
  const count = (read) => open(all, read).length
  assert.deepEqual([count({ Avatar: last }), count({}), count({ Avatar: { ...last, sign: 'b' } }), count({ Avatar: { ...last, wrong: 2 } })], [0, 1, 1, 1])
  assert.equal(questionsIn(readFileSync(workflow, 'utf8')).length, 5, 'The questions are not where the reader gets them from')
  const names = Object.keys(parts())
  assert(names.length > 1 && !names.includes('Components') && !names.includes('Products'), `A folder of parts is one part: ${names}`)
  return '自我檢查：沒有人看過的、看過以後又改的、還有地方要改的都找到'
}

if (import.meta.filename === process.argv[1]) console.log(reading(process.argv.slice(2)) ?? `${command} --ask | --read。檢查是 npm run ios:clean`)
