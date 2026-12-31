#!/usr/bin/env node
// Keeps the rules short, and keeps them answering what they answered before. Everybody reads them before every work, so
// each file has a limit: its size after somebody made it as short as it can be. A rule that comes in pushes another one
// out, or goes to where it is needed. Shorter is only better when a reader who knows nothing still decides the same, so
// rule-questions.json has real situations with the right answers, also some that no rule names. Each question says on
// which words it rests, and `read` is the hash of those lines when somebody last answered it right from the text alone. In
// the files that everybody reads each line has a question: a line that no question needs is not needed.
//
// Whoever changes a line sees what it said before beside what it says now and its questions, and judges that alone. A
// reader who did not write it costs an agent about 125,000 tokens before the first question and next to nothing for each
// one, so one reader answers everything that is open, once, before a release.
//
//   npm run ios:clean                                   too long, without a question; and what changed, to look at
//   npm run ios:clean -- --release                      red while something that changed has not been answered again
//   node scripts/ios/rule-text.mjs --ask                what the reader gets: the files and the questions that are open
//   node scripts/ios/rule-text.mjs --answers            the right answers, for whoever compares
//   node scripts/ios/rule-text.mjs --read library:3,7   the ones that were right: writes that down
//
// A wrong answer is not written down: the sentence is repaired, and another reader gets the question.
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { root } from './project.mjs'

const home = 'scripts/ios/rule-questions.json'
const readHome = () => JSON.parse(readFileSync(join(root, home), 'utf8'))
const textOf = (file) => readFileSync(join(root, file), 'utf8')

const plain = (text) => text.replace(/`|\*\*/g, '')
const linesOf = (files, get) => Object.keys(files).flatMap((file) => plain(get(file)).split('\n'))
const restsOn = (words, line) => words.some((one) => line.includes(one))
/** The lines that a question rests on, as one short word. When some of its words are gone there is none. */
function markOf({ on }, lines) {
  if (!on?.length || on.some((one) => !restsOn([one], lines.join('\n')))) return undefined
  return createHash('sha256').update(lines.filter((line) => restsOn(on, line)).join('\n')).digest('hex').slice(0, 12)
}
/** What somebody has to answer again, with its number. */
const open = ({ files, questions }, get) => {
  const lines = linesOf(files, get)
  return questions.map((one, index) => ({ ...one, number: index + 1, mark: markOf(one, lines) })).filter(({ mark, read }) => !mark || mark !== read)
}

const named = ({ number, q }, group) => `${group}:${number}｜${q}`

export function check({ isRelease = false } = {}, groups = readHome(), get = textOf) {
  const of = (find) => Object.entries(groups).flatMap(([group, one]) => find(one, group))
  return {
    '規則變長了：拿掉一句，或移到用得到它的地方': of(({ files }) => Object.entries(files).flatMap(([file, { limit }]) => {
      const size = Buffer.byteLength(get(file))
      return size > limit ? [`${file}｜${size} 位元組，最多 ${limit}`] : []
    })),
    '沒有題目的規則：寫一題真的會遇到的事，或拿掉那一句': of(({ files, questions }) => Object.entries(files).filter(([, one]) => one.everyLine).flatMap(([file]) => {
      const words = questions.flatMap(({ on }) => on)
      return plain(get(file)).split('\n').filter((line) => (line.match(/\p{Script=Han}/gu) ?? []).length >= 12 && !restsOn(words, line))
        .map((line) => `${file}｜${line.slice(0, 60)}`)
    })),
    '題目靠的字不見了：在 rule-questions.json 改 on 和答案，或拿掉那一題': of((one, group) => open(one, get).filter(({ mark }) => !mark).map((question) => named(question, group))),
    ...(isRelease && { '改過的規則，沒有寫它的人還沒有再答（--ask）': of((one, group) => open(one, get).map((question) => named(question, group))) }),
  }
}

/** The lines as they were when somebody last answered the question, from the history. */
function before({ files, questions }, { number, read }) {
  if (!read) return []
  const git = (...rest) => execFileSync('git', rest, { cwd: root, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] })
  for (const commit of git('log', '--format=%h', '-40', '--', home, ...Object.keys(files)).split('\n').filter(Boolean)) {
    try {
      const { on } = Object.values(JSON.parse(git('show', `${commit}:${home}`))).flatMap((group) => group.questions).find((one) => one.read === read) ?? questions[number - 1]
      const lines = linesOf(files, (file) => git('show', `${commit}:${file}`))
      if (markOf({ on }, lines) === read) return lines.filter((line) => restsOn(on, line))
    } catch { /* The files were not there yet. */ }
  }
  return []
}

/** What changed since somebody answered, for whoever changed it. It does not make the check red. */
export function notes() {
  return { '規則改了，只看「現在」那幾行，還會不會這樣答？不會就改那一行。發佈前由沒有寫它的人一次答完': Object.entries(readHome()).flatMap(([group, one]) => {
    const lines = linesOf(one.files, textOf)
    return open(one, textOf).map((question) => [
      named(question, group), `應該答：${question.a}`, ...before(one, question).map((line) => `以前：${line}`),
      ...lines.filter((line) => restsOn(question.on, line)).map((line) => `現在：${line}`),
    ].join('\n    '))
  }) }
}

/** Who asks lives in one of the two repositories, and the files of the other one are not there. */
const roles = { library: '你在改元件庫。', product: '你在用元件庫做一個 iOS app。那個 repo 是另一個，裡面只有下面這幾份，前面的檔案都沒有。' }

function ask(withAnswers) {
  return Object.entries(readHome()).flatMap(([name, group]) => {
    const questions = open(group, textOf)
    if (!questions.length) return []
    if (withAnswers) return questions.map(({ number, q, a }) => `${number}. ${q}\n   → ${a}`)
    const [first, ...rest] = Object.keys(group.files)
    return [
      `${roles[name]}先讀 ${first}；它或題目講到 ${rest.join('、')} 裡的事，就打開那一份找。別的檔案都不看。`,
      `一題一行，開頭寫 ${name}:<第幾題>，用一兩句話寫你會怎麼做，後面寫是照文中的哪幾個字；文中沒有就寫「文中沒有」和你會怎麼做。`,
      ...questions.map(({ number, q }) => `${number}. ${q}`),
    ]
  }).join('\n') || '沒有要再答的題目'
}

/** `library:3,7` or `library:all`. */
function write(which) {
  const all = readHome()
  const [group, numbers] = which?.split(':') ?? []
  if (!all[group] || !numbers) throw Error(`--read ${Object.keys(all).join('|')}:<哪幾題，或 all>`)
  const right = open(all[group], textOf).filter(({ number }) => numbers === 'all' || numbers.split(',').includes(String(number)))
  for (const { number, mark, q } of right) {
    if (!mark) throw Error(`第 ${number} 題的 on 寫的字，文中沒有：${q}`)
    all[group].questions[number - 1].read = mark
  }
  writeFileSync(join(root, home), `${JSON.stringify(all, null, 2)}\n`)
  return `${right.length} 題記下來了`
}

export function selftest() {
  const text = '# 規則\n\n- 名單沒有放好就不能推，要先向使用者要來放好。\n- 改了距離就拿改之前和改之後的圖來比一次。\n'
  const lines = text.split('\n')
  const question = (on, line) => ({ q: '', a: '', on: [on], read: markOf({ on: [on] }, [lines[line]]) })
  const first = question('不能推', 2)
  const second = question('來比一次', 3)
  const count = (now, questions = [first, second], isRelease = true) => Object.values(check({ isRelease }, {
    library: { files: { 'a.md': { limit: Buffer.byteLength(text), everyLine: true } }, questions },
  }, () => now)).map((list) => list.length)
  assert.deepEqual(count(text), [0, 0, 0, 0])
  assert.deepEqual(count(`${text} `), [1, 0, 0, 0], 'A rule file that is too long is not found')
  assert.deepEqual(count(text, [first]), [0, 1, 0, 0], 'A line without a question is not found')
  assert.deepEqual(count(text.replace(`${lines[2]}\n`, '')), [0, 0, 1, 1], 'A rule that is gone does not ask for its question')
  assert.deepEqual(count(text.replace('要先向', '先向')), [0, 0, 0, 1], 'A line that changed does not ask for its question, or asks for others')
  assert.deepEqual(count(text.replace('要先向', '先向'), undefined, false), [0, 0, 0], 'A line that changed is red before a release')
  assert.deepEqual(count(text, [first, { ...second, read: undefined }]), [0, 0, 0, 1], 'A question that nobody answered is not found')
  return '自我檢查：太長的、沒有題目的、改過的、拿掉的和沒有人答過的都找到，沒改到的不用再答'
}

if (import.meta.filename === process.argv[1]) {
  const [mode, which] = process.argv.slice(2)
  if (mode === '--ask' || mode === '--answers') console.log(ask(mode === '--answers'))
  else if (mode === '--read') console.log(write(which))
  else console.log('--ask | --answers | --read <library|product>:<哪幾題>。檢查是 npm run ios:clean')
}
