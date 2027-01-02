#!/usr/bin/env node
// Gets the newest recordings of this branch from GitHub Actions (or of main when the branch has none) and converts them for
// Storybook. A merge does not record again what its branch has recorded: main starts from the recordings of that branch.
// Needs the GitHub command line, signed in. On a Mac, `npm run ios:record` makes a recording without waiting.
//
//   --if-any     it is no fault when there is none yet
import { execFileSync } from 'node:child_process'
import { mkdirSync, rmSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'
import { root } from './project.mjs'

const run = (command, ...args) => execFileSync(command, args, { cwd: root, maxBuffer: 1 << 30 })
const text = (command, ...args) => run(command, ...args).toString().trim()

function repository() {
  if (process.env.GITHUB_REPOSITORY) return process.env.GITHUB_REPOSITORY
  const remote = text('git', 'remote', 'get-url', 'origin')
  const name = /([^/:]+\/[^/]+?)(?:\.git)?$/.exec(remote)?.[1]
  if (!name) throw Error(`Cannot tell the repository from ${remote}`)
  return name
}

/** The branch of this repository whose merge made this commit of main. */
function mergedBranch(commit) {
  const pulls = JSON.parse(text('gh', 'api', `repos/${repository()}/commits/${commit}/pulls`))
  return pulls.find(({ merged_at: merged, base, head }) => merged && base.ref === 'main' && head.repo?.full_name === base.repo.full_name)?.head.ref
}

/** The newest complete set of recordings of this branch, or else of main. */
export function newestRecordings() {
  const branch = process.env.GITHUB_HEAD_REF || process.env.GITHUB_REF_NAME || text('git', 'branch', '--show-current')
  const { artifacts } = JSON.parse(text('gh', 'api', `repos/${repository()}/actions/artifacts?name=recordings&per_page=100`))
  // A pull request from a fork can come from a branch that is also called main. Its pictures are not ours.
  const usable = artifacts
    .filter(({ expired, workflow_run: run }) => !expired && run.head_repository_id === run.repository_id)
    .sort((a, b) => b.created_at.localeCompare(a.created_at))
  const merged = branch === 'main' && process.env.GITHUB_SHA && mergedBranch(process.env.GITHUB_SHA)
  return [merged, branch, 'main'].map((name) => usable.find((one) => one.workflow_run.head_branch === name)).find(Boolean)
}

/** What the Macs of the run that made these recordings wrote while they worked, by device and part. They are kept for a week. */
export const logsOf = ({ workflow_run: run }) => JSON.parse(text('gh', 'api', `repos/${repository()}/actions/runs/${run.id}/artifacts?per_page=100`))
  .artifacts.filter(({ name, expired }) => name.startsWith('logs-') && !expired)

export function download({ id }, folder) {
  mkdirSync(folder, { recursive: true })
  const zip = `${folder}.zip`
  writeFileSync(zip, run('gh', 'api', `repos/${repository()}/actions/artifacts/${id}/zip`))
  run('unzip', '-q', '-o', zip, '-d', folder)
  rmSync(zip)
}

/** What to do about it, instead of a stack trace. */
function explain(error) {
  if (error.code === 'ENOENT' && error.path === 'gh') return 'The command line of GitHub is missing. Get it from https://cli.github.com, then run: gh auth login'
  if (/^Command failed: git remote/.test(error.message)) return 'This folder is not connected to GitHub yet (git remote add origin …), so there are no recordings of CI.'
  if (/^Command failed: gh /.test(error.message)) return 'GitHub did not give the recordings. Are you signed in? Run: gh auth login'
  return error.message
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  try {
    const newest = newestRecordings()
    if (!newest && process.argv.includes('--if-any')) {
      console.log('There are no recordings yet.')
      process.exit()
    }
    if (!newest) throw Error('No recordings of this branch or main. Wait until CI has recorded this branch.')
    const folder = join(root, 'build/recordings')
    rmSync(folder, { recursive: true, force: true })
    download(newest, folder)
    console.log(`Recordings of ${newest.workflow_run.head_branch} at ${newest.workflow_run.head_sha.slice(0, 8)}, ${newest.created_at}`)
    execFileSync(process.execPath, [join(dirname(fileURLToPath(import.meta.url)), 'convert-recordings.mjs')], { cwd: root, stdio: 'inherit' })
  } catch (error) {
    console.error(explain(error))
    process.exitCode = 1
  }
}
