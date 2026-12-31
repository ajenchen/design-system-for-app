#!/usr/bin/env node
// Keeps the checks themselves few and quick. checks.json has a row for each: how long it takes, which breakages it finds
// (breakages.mjs), and how often it was red on GitHub. A check is named when it
//
//   - finds nothing that no other check finds: it goes, or becomes part of the other one
//   - is new, or was changed since somebody measured it
//   - takes more than 10 seconds before a push, or all of them together more than a minute
//
// and all of them are named when they are more files or more lines than in the last release. What is named needs a decision
// beside it, with the reason: `keep` in its row, `more` for the whole. It holds until the code changes. Without it nothing is
// released; until then `npm run ios:clean` only lists it.
//
//   node scripts/ios/account.mjs                         the account, to read
//   node scripts/ios/account.mjs --measure [check …]     makes every breakage in a copy of the last commit and runs the checks that
//                                                        changed, or these. Needs the recordings, gh, and some minutes
import assert from 'node:assert/strict'
import { execFile, execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, realpathSync, renameSync, rmSync, symlinkSync, writeFileSync } from 'node:fs'
import { availableParallelism, tmpdir } from 'node:os'
import { join } from 'node:path'
import { promisify } from 'node:util'
import { breakages } from './breakages.mjs'
import { root } from './project.mjs'

const file = join(root, 'scripts/ios/checks.json')
const account = JSON.parse(readFileSync(file, 'utf8'))
const [patience, together] = [10, 60]
const unknown = '量不到'

// What it says

const codeOf = ({ files }) => createHash('sha1').update(files.map((name) => readFileSync(join(root, 'scripts/ios', name), 'utf8')).join('\0')).digest('hex').slice(0, 8)
const aloneIn = (checks, name) => checks[name].finds?.filter((what) => !Object.entries(checks).some(([other, { finds }]) => other !== name && finds?.includes(what))) ?? []
const beforePush = (checks) => Object.values(checks).filter(({ cloud }) => !cloud).reduce((sum, { seconds = 0 }) => sum + seconds, 0)

function sizeOf(names, read) {
  const code = names.filter((name) => /\.(?:mjs|sh|py|ps1)$/.test(name))
  return { files: code.length, lines: code.reduce((sum, name) => sum + read(name).split('\n').length - 1, 0) }
}
const sizeNow = () => sizeOf(readdirSync(join(root, 'scripts/ios')), (name) => readFileSync(join(root, 'scripts/ios', name), 'utf8'))

/** As long as nothing was released, there is nothing to compare with. */
function sizeThen() {
  const git = (...args) => execFileSync('git', args, { cwd: root, encoding: 'utf8', maxBuffer: 1 << 26 })
  const version = git('tag', '--list', 'v*', '--sort=-v:refname').split('\n')[0]
  return version && { version, ...sizeOf(git('ls-tree', '--name-only', `${version}:scripts/ios`).split('\n'), (name) => git('show', `${version}:scripts/ios/${name}`)) }
}

/** Which scripts of ours a step of a workflow runs. */
const { scripts } = JSON.parse(readFileSync(join(root, 'package.json'), 'utf8'))
const scriptsIn = (step) => [...step.replace(/npm run (?:-s )?(ios:[\w:-]+)/g, (all, name) => scripts[name] ?? all).matchAll(/node scripts\/ios\/([\w-]+\.mjs)/g)].map(([, name]) => name)
const stepsOf = (workflow) => readFileSync(join(root, '.github/workflows', workflow), 'utf8').split(/^ {6}- /m).slice(1)
  .map((step) => ({ name: /^(?: {8})?name: (.+)$/m.exec(step)?.[1] ?? `Run ${/run: (.+)/.exec(step)?.[1]}`, scripts: scriptsIn(step.split('\n').filter((line) => !/^\s*#/.test(line)).join('\n')) }))
const workflows = ['ios-checks.yml', 'ios.yml']
/** Its parts have a row each. */
const noChecks = ['clean.mjs']

function named({ checks, more = {} }, codes, now, then, running = []) {
  const rows = Object.entries(checks).flatMap(([name, row]) => {
    // Without `run` it only works in the cloud, and nobody can break something there on purpose.
    const isChanged = Boolean(row.run) && row.code !== codes[name]
    const why = [
      isChanged && '是新的，或改過，還沒有量',
      aloneIn(checks, name).length === 0 && '沒有一種錯是只有它找得到的',
      !row.cloud && row.seconds > patience && `推送前要等它 ${row.seconds} 秒`,
    ].filter(Boolean)
    return why.length > 0 && (isChanged || !row.keep) ? [`${name}｜${why.join('；')}`] : []
  })
  for (const script of new Set(running)) if (!noChecks.includes(script) && !Object.values(checks).some(({ files }) => files?.includes(script))) rows.push(`${script}｜GitHub 會跑它，checks.json 沒有這一列`)
  const seconds = Math.round(beforePush(checks))
  if (seconds > together) rows.push(`全部｜推送前一共要等 ${seconds} 秒，最多 ${together} 秒`)
  if (then && more.since !== then.version && (now.lines > then.lines || now.files > then.files)) {
    rows.push(`全部｜${then.version} 有 ${then.files} 個檔案、${then.lines} 行，現在 ${now.files} 個、${now.lines} 行。checks.json 的 more 要寫 since 和 why`)
  }
  return rows
}
const open = () => named(account, Object.fromEntries(Object.entries(account.checks).map(([name, row]) => [name, codeOf(row)])), sizeNow(), sizeThen(), workflows.flatMap(stepsOf).flatMap((step) => step.scripts))
const title = '檢查自己：要決定留下、合併還是拿掉'

export const check = ({ isRelease = false } = {}) => ({ [title]: isRelease ? open() : [] })
/** Who changes a rule or a screen has nothing to do with this, so it is one line until a release. */
export function notes({ isRelease } = {}) {
  const names = open().map((line) => line.split('｜')[0])
  return { [title]: isRelease || names.length === 0 ? [] : [`${names.join('、')}。發佈前跑 node scripts/ios/account.mjs --measure`] }
}

export function selftest() {
  const row = (finds, more) => ({ run: 'it', code: 'a', seconds: 1, finds, ...more })
  const checks = { one: row(['x', 'y']), two: row(['y', 'z']) }
  const [codes, size, last] = [{ one: 'a', two: 'a' }, { files: 2, lines: 20 }, { version: 'v1', files: 2, lines: 20 }]
  const lines = (change, given = {}) => named({ checks: { ...checks, ...change }, ...given }, codes, given.now ?? size, given.then ?? last, given.running)
  assert.deepEqual(lines({}), [])
  const wrong = [[{ two: row(['y']) }], [{ two: row(['y', 'z'], { code: 'b' }) }], [{ two: row(['y', 'z'], { code: 'b', keep: 'why' }) }], [{ two: row(['z'], { seconds: 11 }) }], [{ two: { files: [] } }], [{}, { now: { files: 3, lines: 20 } }], [{}, { now: { files: 2, lines: 21 } }], [{}, { running: ['three.mjs'] }]]
  for (const one of wrong) assert.equal(lines(...one).length, 1, JSON.stringify(one))
  assert.equal(lines({ one: row(['x'], { seconds: 31, keep: 'why' }), two: row(['z'], { seconds: 31, keep: 'why' }) }).length, 1, 'together')
  for (const one of [[{ two: row(['y'], { keep: 'why' }) }], [{ two: row(['z'], { seconds: 11, cloud: true }) }], [{ two: { files: [], keep: 'why' } }], [{}, { more: { since: 'v1' }, now: { files: 3, lines: 30 } }]]) assert.deepEqual(lines(...one), [])
  return `自我檢查：該決定的 ${wrong.length + 1} 種都點名，決定過的不再問`
}

// How it is measured

const run = promisify(execFile)

/** What it said, line by line, without the numbers that change along with everything, and the seconds of work of one core. */
async function ask(folder, { run: command }) {
  const env = { ...process.env, PRIVATE_TERMS_FILE: join(folder, '../terms') }
  const { stdout, stderr } = await run('nice', ['bash', '-c', `TIMEFORMAT='work %U %S'; time ${command} 2>&1`], { cwd: folder, env, maxBuffer: 1 << 28 }).catch((error) => error)
  const seconds = /^work (\S+) (\S+)$/m.exec(stderr).slice(1).reduce((sum, one) => sum + Number(one), 0)
  return { lines: new Set(stdout.split('\n').map((line) => line.replace(/[\d.,]+/g, '#').trim())), seconds: Math.round(seconds * 10) / 10 }
}

async function measure(wanted) {
  const { checks } = account
  const names = Object.keys(checks).filter((name) => checks[name].run && (wanted.length > 0 ? wanted.includes(name) : checks[name].code !== codeOf(checks[name])))
  const work = mkdtempSync(join(tmpdir(), 'account-'))
  const copy = join(work, 'copy')
  execFileSync('git', ['worktree', 'add', '--detach', '--quiet', copy, 'HEAD'], { cwd: root })
  try {
    writeFileSync(join(work, 'terms'), 'quietly private words\n')
    symlinkSync(realpathSync(join(root, 'node_modules')), join(copy, 'node_modules'))
    mkdirSync(join(copy, 'build'))
    // Only what a breakage changes is really copied, and what the checks find out is kept here.
    execFileSync('cp', ['-al', realpathSync(join(root, 'build/recordings')), join(copy, 'build/recordings')])
    mkdirSync(join(root, 'build/kept'), { recursive: true })
    symlinkSync(join(root, 'build/kept'), join(copy, 'build/kept'))
    const each = async (find) => {
      const [answers, left] = [{}, [...names]]
      await Promise.all(Array.from({ length: Math.ceil(availableParallelism() / 2) }, async () => {
        for (let name = left.shift(); name; name = left.shift()) answers[name] = await find(name)
      }))
      return answers
    }
    // A check that only proves a tool does not have to look at a change of a specification.
    const all = (path = '') => each((name) => (path.startsWith(checks[name].reads ?? '') || !path ? ask(copy, checks[name]) : before[name]))
    let before
    await all()
    before = await all()
    for (const name of names) Object.assign(checks[name], { seconds: before[name].seconds, finds: [], code: codeOf(checks[name]) })
    for (const [of, what, path, change] of breakages) {
      const at = join(copy, path)
      const old = existsSync(at) ? readFileSync(at) : undefined
      const now = typeof change === 'string' ? readFileSync(join(copy, change)) : change(old?.toString() ?? '')
      assert.ok(old === undefined || Buffer.compare(old, Buffer.from(now)) !== 0, `${what}: nothing changes in ${path}`)
      const write = (text) => {
        writeFileSync(`${at}.new`, text)
        renameSync(`${at}.new`, at)
      }
      write(now)
      const after = await all(path)
      if (old === undefined) rmSync(at)
      else write(old)
      const found = names.filter((name) => [...after[name].lines].some((line) => !before[name].lines.has(line)))
      for (const name of found) checks[name].finds.push(what)
      if (found.length > 0 || names.includes(of)) console.log(`${found.includes(of) || !names.includes(of) ? ' ' : '✗'} ${what}：${found.join('、') || '沒有人看到'}`)
      if (process.env.VERBOSE) for (const name of found) console.log([...after[name].lines].filter((line) => !before[name].lines.has(line)).slice(0, 4).map((line) => `      ${name}: ${line.slice(0, 150)}`).join('\n'))
    }
    const end = await all()
    const other = names.filter((name) => [...end[name].lines].join() !== [...before[name].lines].join())
    assert.deepEqual(other, [], 'these say something else than before, so the recordings changed meanwhile: measure again')
  } finally {
    execFileSync('git', ['worktree', 'remove', '--force', copy], { cwd: root })
    rmSync(work, { recursive: true, force: true })
  }
}

/** How often its step was red in the runs that came to it, each run once. A step with several checks counts for all of them. */
async function onGitHub() {
  const api = async (path) => JSON.parse((await run('gh', ['api', `repos/{owner}/{repo}/actions/${path}`], { cwd: root, maxBuffer: 1 << 28 })).stdout)
  const seen = {}
  for (const workflow of workflows) {
    const steps = stepsOf(workflow)
    const ended = (await Promise.all(['success', 'failure'].map((how) => api(`workflows/${workflow}/runs?per_page=50&status=${how}`).catch(() => ({ workflow_runs: [] }))))).flatMap((one) => one.workflow_runs)
    for (const { id } of ended) for (const job of (await api(`runs/${id}/attempts/1/jobs?per_page=100`)).jobs) for (const { name, conclusion } of job.steps) {
      const step = steps.find((one) => one.name === name)
      if (!step || !['success', 'failure'].includes(conclusion)) continue
      for (const [check, { files, run: row }] of Object.entries(account.checks)) if (step.scripts.some((script) => files.includes(script) || (noChecks.includes(script) && row?.includes('ios:clean')))) {
        seen[check] ??= [0, 0]
        seen[check][1] += 1
        if (conclusion === 'failure') seen[check][0] += 1
      }
    }
  }
  for (const [name, row] of Object.entries(account.checks)) row.red = seen[name] ? `${seen[name][0]}/${seen[name][1]}` : unknown
}

function save() {
  const rows = Object.entries(account.checks).map(([name, row]) => `    ${JSON.stringify(name)}: ${JSON.stringify(row)}`)
  writeFileSync(file, `{\n  "more": ${JSON.stringify(account.more ?? {})},\n  "checks": {\n${rows.join(',\n')}\n  }\n}\n`)
}

function table() {
  const { checks } = account
  const now = sizeNow()
  console.log(`${now.files} 個檔案，${now.lines} 行。推送前全部跑一次：${Math.round(beforePush(checks))} 秒\n\n| 檢查 | 秒 | 只有它找得到 | 別的也找得到 | 在 GitHub 紅過 | 決定 |\n|---|---|---|---|---|---|`)
  for (const [name, { seconds = unknown, finds = [], red = unknown, keep = '留', cloud }] of Object.entries(checks).sort(([, one], [, other]) => (other.seconds ?? 0) - (one.seconds ?? 0))) {
    const alone = aloneIn(checks, name)
    const shared = finds.filter((what) => !alone.includes(what)).map((what) => `${what}（${Object.keys(checks).filter((other) => other !== name && checks[other].finds?.includes(what)).join('、')}）`)
    console.log(`| ${name}${cloud ? '，只在雲端' : ''} | ${seconds} | ${alone.join('；') || '—'} | ${shared.join('；') || '—'} | ${red} | ${keep} |`)
  }
}

if (process.argv[1]?.endsWith('account.mjs')) {
  const [mode, ...wanted] = process.argv.slice(2)
  if (mode === '--measure') {
    await measure(wanted)
    await onGitHub()
    save()
  }
  table()
}

