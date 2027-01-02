#!/usr/bin/env node
// This repository is public. Before anything leaves this machine, compare it with a list of private terms.
//
//   npm run ios:private                     every file git would add, the recordings and packages made here, and the commits
//                                           that are not public yet
//   npm run ios:private -- --file <path>…   anything else about to be published: a description, a folder, a package (.tgz)
//   npm run ios:private -- --pr <number>    for the maintainer, before merging: the commits and the text of a pull request
//   git push                                the hook in git-hooks/ runs this with the commits being pushed
//
// Two lists can answer. The one of this computer has one term per line and stays outside the repository (PRIVATE_TERMS_FILE,
// or the path below). The other is in the owner's private repository, and is compared as well wherever somebody has access
// to it (private-scan.mjs). With neither, nothing goes to the public repository from here. Output names the place and the
// line of the list, never the term.
import { execFileSync } from 'node:child_process'
import { existsSync, mkdtempSync, readdirSync, readFileSync, rmSync, statSync } from 'node:fs'
import { homedir, tmpdir } from 'node:os'
import { join as joinPath, relative } from 'node:path'
import { gunzipSync } from 'node:zlib'
import './hook.mjs'
import { privateScan } from './private-scan.mjs'

const LIST = process.env.PRIVATE_TERMS_FILE ?? joinPath(homedir(), '.config/app-library/private-terms.txt')
const NOTHING = '0000000000000000000000000000000000000000'
const git = (...args) => execFileSync('git', args, { maxBuffer: 1 << 30 })
const rows = (text) => text.toString().split('\n').filter(Boolean)
const lines = (buffer) => buffer.toString('utf8').split('\0').filter(Boolean)
const repository = /github\.com\/(.+?)(\.git)?$/.exec(JSON.parse(readFileSync('packaging/package.json', 'utf8')).repository.url)[1]
const isPublic = (url) => url.replace(/(\.git)?\/?$/, '').toLowerCase().split(/[:/]/).slice(-2).join('/') === repository.toLowerCase()
/** What the public repository is called in this clone. A commit that only a fork has is still compared. */
const remotes = rows(git('remote')).filter((name) => isPublic(git('remote', 'get-url', name).toString().trim()))
const published = remotes.length > 0 ? ['--not', ...remotes.map((name) => `--remotes=${name}`)] : []

// Full-width letters, capitals, spaces and line breaks must not hide a term. One Latin word is the exception: it is only
// looked for where it is written in one piece, because the end of a word and the start of the next can spell it by chance.
const fold = (text) => text.normalize('NFKC').toLowerCase().replace(/[\u200b-\u200d\ufeff]/gu, '')
const join = (text) => text.replace(/\s+/gu, '')
const isOneLatinWord = (text) => /^[\x21-\x7e]+$/.test(text)

const terms = !existsSync(LIST) ? [] : readFileSync(LIST, 'utf8')
  .split('\n')
  .map((line, index) => ({ line: index + 1, text: fold(line).trim() }))
  .filter(({ text }) => text && !text.startsWith('#'))
  .map(({ line, text }) => ({ line, text: join(text), isWord: isOneLatinWord(text) }))
if (existsSync(LIST) && terms.length === 0) fail(`The list of private terms is empty (${LIST}). Refusing.`)

/** Each text of the recorded screens once, because the screens of one example say nearly the same. */
const recorded = new Set()
function textsOf(measures) {
  const found = []
  JSON.parse(measures, (key, value) => {
    for (const one of [key, value]) {
      if (typeof one !== 'string' || recorded.has(one)) continue
      recorded.add(one)
      found.push(one)
    }
    return value
  })
  return found.join('","')
}

/** What a PNG or a WebP says about itself, which is quick to read. A recorded screen is a WebP. */
function withoutPixels(content) {
  if (content[0] === 0x89) return content.subarray(0, content.indexOf('IDAT'))
  if (content.toString('latin1', 8, 12) !== 'WEBP') return content
  const kept = []
  for (let at = 12; at + 8 <= content.length;) {
    const size = content.readUInt32LE(at + 4)
    if (!/^(VP8|ALPH|ICCP)/.test(content.toString('latin1', at, at + 4))) kept.push(content.subarray(at + 8, at + 8 + size))
    at += 8 + size + (size % 2)
  }
  return Buffer.concat(kept)
}

function textOf(content) {
  if (typeof content === 'string') return content
  // The measures of a recorded screen are packed.
  if (content[0] === 0x1f && content[1] === 0x8b) return textsOf(gunzipSync(content).toString('utf8'))
  // The sum of a file spells a short term by chance.
  return withoutPixels(content).toString('utf8').replace(/\b[0-9a-f]{12,}\b/g, '')
}

// The terms are never made into one pattern: an error or a measurement of this program would show the pattern, and so the list.
const findings = new Set()
/** Pictures that are new. No list of this computer can read them. */
const pictures = new Set()
let checked = 0
function check(place, content) {
  checked += 1
  const written = fold(textOf(content))
  const joined = join(written)
  for (const term of terms) if ((term.isWord ? written : joined).includes(term.text)) findings.add(`${place} (line ${term.line} of the list)`)
}

/** A file, a folder with everything in it, or a package with everything in it. */
function checkPath(path) {
  const checkFolder = (folder, place) => {
    for (const entry of readdirSync(folder, { recursive: true, withFileTypes: true })) {
      const file = joinPath(entry.parentPath, entry.name)
      if (entry.isFile()) checkFile(file, joinPath(place, relative(folder, file)))
    }
  }
  const checkFile = (file, place) => {
    check('file name', place)
    if (!/\.(tgz|tar\.gz)$/.test(file)) return check(place, readFileSync(file))
    const folder = mkdtempSync(joinPath(tmpdir(), 'private-terms-'))
    try {
      execFileSync('tar', ['-xzf', file, '-C', folder])
      checkFolder(folder, place)
    } finally {
      rmSync(folder, { recursive: true, force: true })
    }
  }
  if (statSync(path).isDirectory()) checkFolder(path, path)
  else checkFile(path, path)
}

/** Everything in the commits, also what a later commit removed again. */
function checkCommits(commits) {
  for (const sha of commits) {
    check(`message of ${sha.slice(0, 8)}`, git('log', '-1', '--format=%an%n%cn%n%B', sha))
    const changes = lines(git('diff-tree', '-r', '-z', '-m', '--root', '--no-commit-id', '--no-renames', sha))
    for (let index = 0; index < changes.length; index += 2) {
      const [, mode, , blob] = changes[index].split(' ')
      const path = changes[index + 1]
      if (blob === NOTHING || mode === '160000') continue
      check(`file name in ${sha.slice(0, 8)}`, path)
      check(`${path} in ${sha.slice(0, 8)}`, git('cat-file', 'blob', blob))
      if (/\.(png|jpe?g|gif|webp|heic|pdf|mov|mp4)$/i.test(path)) pictures.add(`${path} in ${sha.slice(0, 8)}`)
    }
  }
}

/** A title gets public in more places than the commit: the runs of GitHub Actions are named after it. */
function checkTitles(commits) {
  const empty = commits.map((sha) => [sha, git('log', '-1', '--format=%s', sha).toString().trim()])
    .filter(([, title]) => title.split(/\s+/).length < 2 && !/\p{Script=Han}{6}/u.test(title)).map(([sha]) => sha.slice(0, 8))
  if (empty.length > 0) fail(`Nothing was sent: the title of ${empty.join(', ')} is a single word, which tells nobody anything. Write in one sentence what changes for a person, such as “Slider: the value stays readable at the largest text” (git commit --amend, or git rebase for an earlier one).`)
}

const commitsOf = (tips) => (tips.length > 0 ? rows(git('rev-list', ...tips, ...published)) : [])

/** What both lists say about something that gets public. */
async function answer({ heads = [], names = [], texts = [] }) {
  if (findings.size > 0) fail(`Private terms found. Nothing was sent.\n${[...findings].map((finding) => `  ${finding}`).join('\n')}`)
  const base = `refs/remotes/${remotes.includes('origin') ? 'origin' : remotes[0]}/main`
  const scan = heads.length + texts.length > 0 ? await privateScan({ repository, base, heads, names, texts }) : { says: 'nothing new for the private repository' }
  if (scan.passed === false) fail(`The private repository did not let it pass. Nothing was sent.\n${scan.says}`)
  if (terms.length === 0 && !scan.passed) fail(withNeither(scan.says))
  if (terms.length > 0) console.log(`Compared ${checked} texts with ${terms.length} private terms: none found.`)
  console.log(scan.passed ? `The private repository found none either: ${scan.says}` : `Only this computer's list was compared: ${scan.says}.`)
  if (!scan.passed && pictures.size > 0) console.log(`Nobody has read what is written in these pictures. Look at them:\n${[...pictures].map((one) => `  ${one}`).join('\n')}`)
}

function withNeither(why) {
  return `Nothing was sent. This repository is public, so everything is compared with a list of private terms first, and this computer
has neither the list nor access to it.
- To contribute, push to your own fork and open a pull request. The maintainer compares it before merging.
- The maintainer puts the list into ${LIST}, or signs in with gh auth login (${why}).`
}

const [mode, ...args] = process.argv.slice(2)
if (mode === '--file') {
  if (args.length === 0) fail('--file needs a path.')
  args.forEach(checkPath)
  // A text goes into a description or a comment. What is in a folder or a package comes from the commits.
  const texts = args.filter((path) => statSync(path).isFile() && !/\.(tgz|gz|bin|png|jpe?g)$/.test(path))
  await answer({ texts: texts.map((path) => ({ name: path, body: readFileSync(path, 'utf8') })) })
} else if (mode === '--pr') {
  const [number] = args
  if (!/^\d+$/.test(number ?? '')) fail('--pr needs the number of a pull request.')
  if (remotes.length === 0) fail(`No remote of this clone is ${repository}.`)
  const main = `refs/remotes/${remotes[0]}/main`
  git('fetch', '--quiet', remotes[0], `+refs/heads/main:${main}`)
  git('fetch', '--quiet', '--no-tags', remotes[0], `refs/pull/${number}/head`)
  const head = git('rev-parse', 'FETCH_HEAD').toString().trim()
  const about = JSON.parse(execFileSync('curl', ['-sSfL', `https://api.github.com/repos/${repository}/pulls/${number}`]))
  const text = `${about.title}\n\n${about.body ?? ''}`
  check('branch name', about.head.ref)
  check('title and description', text)
  checkCommits(rows(git('rev-list', head, '--not', main)))
  await answer({ heads: [head], names: [about.head.ref], texts: [{ name: 'description.md', body: text }] })
  console.log(`Merge exactly what was compared: gh pr merge ${number} --match-head-commit ${head}`)
} else if (mode === '--push') {
  const [, url] = args
  const updates = rows(readFileSync(0)).map((update) => update.split(' ')).filter(([, sha]) => sha !== NOTHING)
  const heads = [...new Set(updates.map(([, sha]) => sha))]
  const commits = commitsOf(heads)
  check('branch name', updates.map(([local, , remote]) => `${local}\n${remote}`).join('\n'))
  checkCommits(commits)
  checkTitles(commits)
  const toFork = url !== undefined && !isPublic(url)
  if (toFork && terms.length === 0) {
    console.log('Not compared with the private terms, because this computer has no list. The maintainer compares your pull request before merging.')
  } else {
    const names = updates.map(([, , remote]) => remote.replace(/^refs\/(heads|tags)\//, ''))
    await answer(toFork || commits.length === 0 ? {} : { heads, names })
  }
  // Git sends what the branch has when this is over, not what was compared.
  const moved = updates.filter(([local, sha]) => git('rev-parse', local).toString().trim() !== sha).map(([local]) => local)
  if (moved.length > 0) fail(`Nothing was sent: somebody committed to ${moved.join(', ')} during the comparison. Push again.`)
} else if (mode === undefined) {
  for (const path of lines(git('ls-files', '-z', '--cached', '--others', '--exclude-standard'))) {
    if (!existsSync(path) || !statSync(path).isFile()) continue
    check('file name', path)
    check(path, readFileSync(path))
  }
  // Not in git, but they get public with the packages and the Storybook. A recorded screen has its texts beside it.
  for (const path of ['.storybook/ui-flow', 'build/npm']) if (existsSync(path)) checkPath(path)
  check('branch name', git('branch', '--show-current').toString())
  checkCommits(commitsOf(['HEAD']))
  await answer({})
} else {
  fail(`Unknown argument ${mode}.`)
}

function fail(message) {
  console.error(message)
  process.exit(1)
}
