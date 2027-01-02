#!/usr/bin/env node
// Proves check-private-terms.mjs and the hook before a push, with real pushes between folders of its own. The words, the
// private repository, gh and curl are made up here, so it needs no list and no network, and shows nothing of the real one.
//
//   node scripts/ios/check-private-terms-selftest.mjs
import assert from 'node:assert/strict'
import { execFileSync, spawnSync } from 'node:child_process'
import { chmodSync, cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { gzipSync } from 'node:zlib'
import { nameOf } from './private-scan.mjs'

const here = resolve(fileURLToPath(new URL('../..', import.meta.url)))
const work = mkdtempSync(join(tmpdir(), 'private-terms-selftest-'))
const at = (...path) => join(work, ...path)
const clone = at('clone')
const terms = ['# made up', 'Quillmere Lamp', '霜糖電台', 'zorbly']
const secret = /quillmere|霜糖|zorbly/i
const state = (change) => {
  const now = { ...(existsSync(at('gh.json')) ? JSON.parse(readFileSync(at('gh.json'), 'utf8')) : {}), ...change }
  writeFileSync(at('gh.json'), JSON.stringify(now))
  return now
}
const put = (path, text) => {
  mkdirSync(dirname(join(clone, path)), { recursive: true })
  writeFileSync(join(clone, path), text)
}

const gh = `#!${process.execPath}
import { execFileSync } from 'node:child_process'
import { readFileSync, writeFileSync } from 'node:fs'
const state = JSON.parse(readFileSync('${at('gh.json')}', 'utf8'))
const args = process.argv.slice(3)
const path = args.find((one) => one.startsWith('repos/'))
if (!state.access) { console.error('gh: Not Found (HTTP 404)'); process.exit(1) }
if (path.includes('/contents/')) console.log(state.knows ? 'on:\\n  workflow_dispatch:\\n    inputs:\\n      repository:' : 'on: push')
else if (path.includes('/runs?')) console.log(JSON.stringify({ workflow_runs: state.runs }))
else if (path.endsWith('/jobs')) console.log(JSON.stringify({ jobs: [{ id: 1, conclusion: 'failure' }] }))
else if (path.endsWith('/logs')) console.log('2027-01-04T10:00:00.0Z checking\\n2027-01-04T10:00:01.0Z ✗ line 3 of the list: notes.md')
else {
  const input = Object.fromEntries(args.filter((one) => one.startsWith('inputs[')).map((one) => /^inputs\\[(\\w+)\\]=(.*)$/s.exec(one).slice(1)))
  const git = (...args) => execFileSync('git', ['--git-dir=${at('ajenchen/workspace.git')}', ...args], { maxBuffer: 1e9 }).toString()
  input.files = git('ls-tree', '--name-only', input.outgoing).trim().split('\\n')
  input.names = git('show', input.outgoing + ':names.txt').trim()
  if (input.files.includes('outgoing.bundle.uri')) {
    writeFileSync('${at('got.bundle')}', Buffer.from(git('show', input.outgoing + ':outgoing.bundle.uri').split(',')[1], 'base64'))
    input.heads = git('bundle', 'list-heads', '${at('got.bundle')}').trim().split('\\n').map((line) => line.split(' ')[0])
  }
  if (state.meanwhile) {
    delete process.env.GIT_DIR
    execFileSync('git', ['commit', '--quiet', '--allow-empty', '--message', 'Nobody has compared this page'], { cwd: '${clone}' })
  }
  state.sent = [...state.sent, input]
  state.runs.unshift({ id: state.sent.length, display_title: 'Before a public push ' + input.receipt, status: 'completed', conclusion: state.verdict, html_url: 'https://example.com/run/' + state.sent.length })
  writeFileSync('${at('gh.json')}', JSON.stringify(state))
}
`
const curl = `#!${process.execPath}
import { readFileSync } from 'node:fs'
console.log(JSON.stringify(JSON.parse(readFileSync('${at('gh.json')}', 'utf8')).pull))
`

const env = { ...process.env, HOME: work, PATH: `${at('bin')}:${process.env.PATH}`, GIT_CONFIG_GLOBAL: '/dev/null', GIT_CONFIG_NOSYSTEM: '1', PUBLIC_PUSH_SCAN_POLL: '0.01',
  ...Object.fromEntries(['AUTHOR', 'COMMITTER'].flatMap((who) => [[`GIT_${who}_NAME`, 'Robin'], [`GIT_${who}_EMAIL`, 'robin@example.com']])) }
// In a hook git says where the repository is, and this has its own.
for (const name of ['CI', 'PUBLIC_PUSH_SCAN_REF', 'PRIVATE_TERMS_FILE', 'GIT_DIR', 'GIT_WORK_TREE', 'GIT_INDEX_FILE', 'GIT_PREFIX']) delete env[name]
const withList = { PRIVATE_TERMS_FILE: at('terms.txt') }
const run = (command, args, more = {}) => {
  const { status, stdout, stderr } = spawnSync(command, args, { cwd: clone, env: { ...env, ...more }, encoding: 'utf8' })
  assert.doesNotMatch(stdout + stderr, secret, 'It shows a term.')
  return { passed: status === 0, says: stdout + stderr }
}
const git = (...args) => execFileSync('git', args, { cwd: clone, env, stdio: ['ignore', 'pipe', 'pipe'] }).toString().trim()
const check = (args, more) => run(process.execPath, ['scripts/ios/check-private-terms.mjs', ...args], more)
const push = (more, to = 'origin') => run('git', ['push', to, 'HEAD:refs/heads/work'], more)
const commit = (title, files = {}) => {
  for (const [path, text] of Object.entries(files)) put(path, text)
  git('add', '--all')
  git('commit', '--quiet', '--allow-empty', '--message', title)
}
const expect = (answer, passed, says) => {
  assert.equal(answer.passed, passed, answer.says)
  assert.match(answer.says, says)
}
/** What must not get out, tried and taken back. */
const refused = (says, title, files, more = withList) => {
  commit(title, files)
  expect(push(more), false, says)
  git('reset', '--quiet', '--hard', 'HEAD~1')
}

try {
  mkdirSync(at('bin'), { recursive: true })
  writeFileSync(at('package.json'), '{ "type": "module" }')
  for (const [name, text] of Object.entries({ gh, curl })) {
    writeFileSync(at('bin', name), text)
    chmodSync(at('bin', name), 0o755)
  }
  writeFileSync(at('terms.txt'), terms.join('\n'))
  state({ access: false, knows: true, verdict: 'success', runs: [], sent: [] })
  const all = ['ajenchen/design-system-for-app', 'ajenchen/workspace', 'somebody/design-system-for-app']
  for (const one of all) execFileSync('git', ['init', '--quiet', '--bare', '--initial-branch=main', at(`${one}.git`)], { env })
  execFileSync('git', ['clone', '--quiet', at(`${all[0]}.git`), clone], { env, stdio: 'ignore' })
  git('config', `url.${at('ajenchen')}/.insteadOf`, 'https://github.com/ajenchen/')
  git('remote', 'add', 'fork', at(`${all[2]}.git`))
  for (const file of ['hook.mjs', 'private-scan.mjs', 'check-private-terms.mjs', 'git-hooks/pre-push'].map((name) => `scripts/ios/${name}`).concat('packaging/package.json')) {
    cpSync(join(here, file), join(clone, file))
  }
  commit('The first screen of the garden club')
  git('push', '--quiet', 'origin', 'HEAD:refs/heads/main')

  // The first command turns the hook on, and a hook that somebody has already stays.
  expect(check([], withList), true, /From now on, what you push is compared/)
  assert.equal(git('config', 'core.hooksPath'), 'scripts/ios/git-hooks')
  git('config', 'core.hooksPath', '.husky')
  expect(check([], withList), true, /is not compared with the private terms: core\.hooksPath is \.husky/)
  assert.equal(git('config', 'core.hooksPath'), '.husky')
  git('config', 'core.hooksPath', 'scripts/ios/git-hooks')

  // The list of this computer alone.
  commit('The plants stand in the order of the season', { 'notes.md': 'Tulips, then roses.' })
  expect(push(withList), true, /Only this computer's list was compared: .*cannot be reached: gh: Not Found/)
  refused(/notes\.md in \w{8} \(line 2 of the list\)/, 'The lamp of the greenhouse has a name', { 'notes.md': 'The ＱＵＩＬＬＭＥＲＥ\n  lamp' })
  refused(/message of \w{8} \(line 3 of the list\)/, 'The radio is 霜糖 電台 now')
  refused(/a\.spec\.bin in \w{8} \(line 2 of the list\)/, 'A recorded screen', { 'a.spec.bin': gzipSync(JSON.stringify({ text: 'Quillmere\nLamp' })) })
  refused(/title of \w{8} is a single word, .*Write in one sentence/, 'stuff')
  commit('The radio has a name', { 'notes.md': 'zorbly' })
  refused(/notes\.md in \w{8} \(line 4 of the list\)/, 'The radio has no name any more', { 'notes.md': 'radio' })
  // Whoever takes over the commits of a fork makes them public here.
  git('push', '--quiet', '--no-verify', 'fork', 'HEAD:refs/heads/theirs')
  git('fetch', '--quiet', 'fork')
  expect(push(withList), false, /notes\.md in \w{8} \(line 4 of the list\)/)
  git('reset', '--quiet', '--hard', 'HEAD~1')

  // A package, and what is recorded but not in git.
  mkdirSync(at('package'))
  writeFileSync(at('package/a.spec.bin'), gzipSync(JSON.stringify([{ text: '霜糖電台' }])))
  execFileSync('tar', ['-czf', at('package.tgz'), '-C', work, 'package'])
  expect(check(['--file', at('package.tgz')], withList), false, /package\.tgz\/package\/a\.spec\.bin \(line 3 of the list\)/)
  put('build/npm/a.json', '"zorbly"')
  put('.gitignore', 'build/')
  expect(check([], withList), false, /build\/npm\/a\.json \(line 4 of the list\)/)
  rmSync(join(clone, 'build'), { recursive: true })
  rmSync(join(clone, '.gitignore'))

  // Neither the list nor access: a fork is the way.
  commit('The roses have a page of their own', { 'roses.md': 'Red and white.' })
  expect(push(), false, /push to your own fork and open a pull request/)
  expect(push({}, 'fork'), true, /The maintainer compares your pull request before merging/)

  // Before the private repository knows this one, nothing goes there.
  state({ access: true, knows: false })
  expect(push(), false, /does not compare this repository yet/)
  assert.equal(state().sent.length, 0)
  // Access instead of the list. The same thing is not asked twice.
  state({ knows: true })
  expect(push(), true, /The private repository found none either: https:\/\/example\.com\/run\/1/)
  const [sent] = state().sent
  assert.deepEqual([sent.repository, sent.names, sent.heads, sent.files], [all[0], 'work', [git('rev-parse', 'HEAD')], ['names.txt', 'outgoing.bundle.uri']])
  git('push', '--quiet', '--no-verify', 'origin', ':refs/heads/work')
  expect(push(), true, /example\.com\/run\/1/)
  assert.equal(state().sent.length, 1)
  const same = { heads: [sent.heads[0]], names: ['work'], texts: [] }
  assert.notEqual(nameOf({ repository: all[0], ...same }), nameOf({ repository: all[1], ...same }))
  assert.equal(git('for-each-ref', 'refs/private-scan'), '')
  // What somebody commits during the comparison does not go along.
  commit('The lilies have a page of their own', { 'lilies.md': 'White.' })
  const sentSoFar = () => git('ls-remote', 'origin', 'refs/heads/work')
  const before = sentSoFar()
  state({ meanwhile: true })
  expect(push(), false, /somebody committed to \S+ during the comparison/)
  assert.equal(sentSoFar(), before)
  state({ meanwhile: false })
  expect(push(), true, /The private repository found none either/)
  // Both have to pass.
  state({ verdict: 'failure' })
  refused(/did not let it pass[^]*✗ line 3 of the list: notes\.md/, 'The tulips have a page of their own')

  // The pull request of a fork, in one command.
  state({ verdict: 'success', pull: { title: 'A page for the herbs', body: null, head: { ref: 'herbs' } } })
  commit('The herbs have a page of their own', { 'herbs.png': 'not really a picture' })
  git('push', '--quiet', '--no-verify', 'origin', 'HEAD:refs/pull/7/head')
  const head = git('rev-parse', 'HEAD')
  git('reset', '--quiet', '--hard', 'HEAD~1')
  expect(check(['--pr', '7'], withList), true, new RegExp(`gh pr merge 7 --match-head-commit ${head}`))
  assert.deepEqual(state().sent.at(-1).files, ['names.txt', 'outgoing.bundle.uri', 'text-1-description.md'])
  state({ access: false })
  expect(check(['--pr', '7'], withList), true, /Look at them:\n {2}herbs\.png/)
  state({ pull: { title: 'A page for the herbs', body: 'As in zorbly', head: { ref: 'herbs' } } })
  expect(check(['--pr', '7'], withList), false, /title and description \(line 4 of the list\)/)
  console.log('The comparison finds what must not get out, and lets the rest pass.')
} finally {
  rmSync(work, { recursive: true, force: true })
}
