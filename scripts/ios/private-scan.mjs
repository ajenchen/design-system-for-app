// The second comparison before something gets public: with the list in the owner's private repository, which nobody can read
// from here. The commits go there as one file on the branch `outgoing`, the workflow of that repository compares them, also
// the words in new pictures, and only the answer comes back. The design system does the same in the same place
// (`public-push-check.mjs` there), so both have one list, one workflow and one way to hand things over.
//
// Only somebody with access to that repository can do it. To try a change of the workflow before it is merged there, name
// its branch: PUBLIC_PUSH_SCAN_REF=<branch> git push
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { mkdtempSync, readFileSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { basename, join } from 'node:path'
import { setTimeout as sleep } from 'node:timers/promises'

const home = 'ajenchen/workspace'
const workflow = 'denylist.yml'
const branch = process.env.PUBLIC_PUSH_SCAN_REF || 'main'
const seconds = { between: Number(process.env.PUBLIC_PUSH_SCAN_POLL ?? 5), atMost: 600 }

const run = (command, args, input) => execFileSync(command, args, { input, maxBuffer: 1 << 28, stdio: ['pipe', 'pipe', 'pipe'] }).toString().trim()
const git = (args, input) => run('git', args, input)
const api = (...args) => run('gh', ['api', ...args])
const reason = (error) => (error.code === 'ENOENT' ? 'gh is not installed' : String(error.stderr || error.message).trim().split('\n')[0])

/** The same things to compare have the same name, so an answer counts for as long as nothing changes. */
export function nameOf({ repository, heads, names, texts }) {
  const all = JSON.stringify([repository, [...heads].sort(), [...names].sort(), texts.map(({ body }) => body)])
  return [...heads.slice(0, 3).map((sha) => sha.slice(0, 12)), createHash('sha256').update(all).digest('hex').slice(0, 16)].join('-')
}

/**
 * @param base What is public already. Only the commits after it are compared.
 * @returns `passed`, or undefined with the reason in `says` when nobody can be asked from here.
 */
export async function privateScan({ repository, base, heads, names = [], texts = [] }) {
  const name = nameOf({ repository, heads, names, texts })
  const runs = () => JSON.parse(api(`repos/${home}/actions/workflows/${workflow}/runs?event=workflow_dispatch&per_page=100`))
    .workflow_runs.filter((one) => one.display_title?.includes(name))
  let known
  try {
    const text = api(`repos/${home}/contents/.github/workflows/${workflow}?ref=${branch}`, '-H', 'Accept: application/vnd.github.raw')
    if (!/^ {6}repository:/m.test(text)) return { says: `${home} does not compare this repository yet` }
    known = runs()
  } catch (error) {
    return { says: `${home} cannot be reached: ${reason(error)}` }
  }
  const good = known.find(({ conclusion }) => conclusion === 'success')
  if (good) return { passed: true, says: good.html_url }
  const before = new Set(known.filter(({ status }) => status === 'completed').map(({ id }) => id))
  try {
    if (before.size === known.length) submit({ repository, base, heads, names, texts }, name)
    for (const until = Date.now() + seconds.atMost * 1000; Date.now() < until;) {
      await sleep(seconds.between * 1000)
      const done = runs().find(({ id, status }) => status === 'completed' && !before.has(id))
      if (done) return { passed: done.conclusion === 'success', says: done.conclusion === 'success' ? done.html_url : `${places(done.id)}\n  ${done.html_url}` }
    }
  } catch (error) {
    return { passed: false, says: `  ${home} gave no answer: ${reason(error)}` }
  }
  return { passed: false, says: `  ${home} gave no answer in ${seconds.atMost} seconds` }
}

function submit({ repository, base, heads, names, texts }, name) {
  const folder = mkdtempSync(join(tmpdir(), 'private-scan-'))
  const refs = heads.map((sha, index) => [`refs/private-scan/${name}-${index}`, sha])
  try {
    const blob = (body) => git(['hash-object', '-w', '--stdin'], body)
    const files = [...texts.map((text, index) => [`text-${index + 1}-${basename(text.name)}`, blob(text.body)]), ['names.txt', blob(`${names.join('\n')}\n`)]]
    if (heads.length > 0) {
      const file = join(folder, 'outgoing.bundle')
      for (const [ref, sha] of refs) git(['update-ref', ref, sha])
      git(['bundle', 'create', file, ...refs.map(([ref]) => ref), '--not', base])
      files.push(['outgoing.bundle.uri', blob(`data:application/octet-stream;base64,${readFileSync(file).toString('base64')}\n`)])
    }
    const tree = git(['mktree'], files.map(([file, sha]) => `100644 blob ${sha}\t${file}\n`).join(''))
    const commit = git(['commit-tree', tree, '-m', `outgoing ${name}`])
    git(['push', '--quiet', '--no-verify', `https://github.com/${home}.git`, `+${commit}:refs/heads/outgoing`])
    api('-X', 'POST', `repos/${home}/actions/workflows/${workflow}/dispatches`, '-f', `ref=${branch}`,
      '-f', `inputs[outgoing]=${commit}`, '-f', `inputs[repository]=${repository}`, '-f', `inputs[receipt]=${name}`)
  } finally {
    for (const [ref] of refs) git(['update-ref', '-d', ref])
    rmSync(folder, { recursive: true, force: true })
  }
}

/** Where it found something. The workflow names the place and the line of its list, never the term. */
function places(id) {
  const job = JSON.parse(api(`repos/${home}/actions/runs/${id}/jobs`)).jobs.find(({ conclusion }) => conclusion === 'failure')
  if (!job) return '  No job says why.'
  const log = api(`repos/${home}/actions/jobs/${job.id}/logs`).split('\n').map((line) => line.replace(/^[0-9TZ:.-]+ /, ''))
  const start = log.findIndex((line) => line.startsWith('✗'))
  return start < 0 ? '  Its log says no place.' : log.slice(start, start + 40).filter((line) => !line.startsWith('##[')).map((line) => `  ${line}`).join('\n')
}
