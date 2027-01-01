// The Macs of GitHub for `npm run ios:record`, when this is no Mac and recordOn in app-design-system.json names a repository there.
// It can be empty, and several people and products can share it.
//
// What handoff.mjs would pack goes there as a branch, with record-on-github.yml beside it. What comes back is taken in,
// and the branch is deleted. It has the name of its content, so after an interruption the same command goes on with it. When something
// did not come back, for whatever reason, the same command sends only that.
// The result comes with gh: git would need a Mac that may write, and gh has to say anyway whether the repository is public.
import { spawnSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { existsSync, globSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'
import { createInterface } from 'node:readline/promises'
import { setTimeout as wait } from 'node:timers/promises'
import { fileURLToPath } from 'node:url'
import { own, read, run, stop } from './product.mjs'

const here = resolve('build/on-github')
const [repository, back, sent, open, agreed, listed] = ['git', 'back', 'sent.json', 'open.json', 'agreed.json', 'to-publish.txt'].map((name) => join(here, name))
const file = (path) => fileURLToPath(new URL(path, import.meta.url))
const hash = (text) => createHash('sha256').update(text).digest('hex').slice(0, 12)

/** What a program answers, or nothing when it fails. */
function ask(command, args, more) {
  const { status, stdout, stderr, error } = spawnSync(command, args, { encoding: 'utf8', maxBuffer: 1e9, ...more })
  if (status !== 0) ask.said = error?.message ?? stderr.trim()
  return status === 0 ? stdout.trim() : undefined
}
/** Git in a repository of its own, so that nothing of the product's goes along: no history, no hook, no name of a person. */
const git = (args, more) => ask('git', ['-c', 'core.autocrlf=false', '-c', 'credential.helper=!gh auth git-credential', ...args], {
  ...more, env: { ...process.env, GIT_DIR: repository, GIT_TERMINAL_PROMPT: '0', ...Object.fromEntries(['AUTHOR', 'COMMITTER'].flatMap((who) => [[`GIT_${who}_NAME`, 'app-design-system'], [`GIT_${who}_EMAIL`, 'app-design-system@invalid']])), ...more?.env },
})
const need = (answer, message) => answer ?? stop(`${message}\n${ask.said}`)
const address = (repo) => `https://github.com/${repo}.git`

/** Deletes the branch of a recording that is over, or that nobody waits for any more because the app has changed since. */
function tidy(but) {
  if (!existsSync(sent)) return
  const { repo, branch } = read(sent)
  if (branch === but) return
  if (!existsSync(repository)) git(['init', '--quiet', '--bare'])
  const isThere = need(git(['ls-remote', address(repo), `refs/heads/${branch}`]), `${repo} does not answer, and the branch ${branch} is still there.`)
  if (isThere) need(git(['push', '--quiet', address(repo), `:refs/heads/${branch}`]), `The branch ${branch} of ${repo} is still there.`)
  rmSync(sent)
}

/** Whether this was asked before, and some of it has not come back. */
export const goesOn = (asked) => existsSync(open) && readFileSync(open, 'utf8') === asked
/** Nothing of it is left. */
export function close() {
  tidy()
  rmSync(open, { force: true })
}
/** Which code the recordings of an app show. */
const sources = (app) => join(app, 'build/recordings/sources.json')
const recorded = (app) => (existsSync(sources(app)) ? read(sources(app)) : {})

/** Every text in a file that a person could mind: in code what it says and what its authors wrote beside it, elsewhere every line. */
function wordsIn(path, text) {
  const found = /\.(?:swift|json|xcstrings)$/.test(path)
    ? [...text.matchAll(/"""([^]*?)"""|"((?:[^"\\\n]|\\.)+)"|(?<!:)\/\/+(.*)|\/\*([^]*?)\*\//g)].map((match) => match.slice(1).find(Boolean) ?? '')
    : text.split('\n')
  return found.map((one) => one.trim().replace(/\s+/g, ' ')).filter((one) => /\p{L}/u.test(one))
}

/** Asks once whether everybody may see this, and not again until some of it is another one. */
async function agree(files, repo, stage, answer) {
  const before = existsSync(agreed) ? read(agreed) : {}
  const fresh = files.filter(([path, id]) => before.repo !== repo || before.files[path] !== id)
  if (fresh.length === 0) return
  const contents = fresh.map(([path]) => ({ path, bytes: readFileSync(join(stage, path)) }))
  const isText = ({ bytes }) => !bytes.subarray(0, 8000).includes(0)
  const part = (title, lines) => `${title}: ${lines.length}\n${lines.map((line) => `  ${line}\n`).join('')}`
  const words = (isXcodes) => [...new Set(contents.filter((one) => isText(one) && /\.(?:pbxproj|xcscheme)$/.test(one.path) === isXcodes).flatMap(({ path, bytes }) => wordsIn(path, bytes.toString())))]
  // What somebody wrote comes last, because that is what one sees first in a terminal.
  const list = [
    part('What Xcode wrote into the project', words(true)),
    part('Files', contents.filter(isText).map(({ path }) => path)),
    part('Pictures and other files. Look at each', contents.filter((one) => !isText(one)).map(({ path, bytes }) => `${path}, ${Math.ceil(bytes.length / 1000)} KB`)),
    part('Words', words(false)),
  ].join('\n')
  writeFileSync(listed, list)
  console.log(`\n${list}\nEverybody can read this in https://github.com/${repo} from then on, and may keep it, also when the branch is deleted again.
${before.repo === repo ? 'It is only what is new since somebody last said yes. ' : ''}The library and its tools go along, and they are public already. ${read('package.json').scripts?.['ios:private'] ? '' : 'A check of your own for what has to stay inside can run before it is sent, with the folder as its argument: call it ios:private in package.json. '}The list is also in ${listed}\n`)
  const id = hash(JSON.stringify([repo, files]))
  if (answer !== id) {
    if (!process.stdin.isTTY || process.env.CI) stop(`Nothing was sent: nobody can answer here. Show the list to somebody who may decide it. After a yes, the same command with --publish ${id}`)
    const line = createInterface({ input: process.stdin, output: process.stdout })
    const said = await line.question('Publish it? yes or no: ')
    line.close()
    if (said.trim().toLowerCase() !== 'yes') stop('Nothing was sent.')
  }
  writeFileSync(agreed, JSON.stringify({ repo, files: { ...(before.repo === repo && before.files), ...Object.fromEntries(files) } }))
}

/** @param stage The folder that `handoff` has filled, with all of it in `folder`. @param answer The value of --publish. @param asked The words of the command. */
export async function recordOnGitHub({ stage, folder, apps, repo, mayCost, answer, asked }) {
  const seen = need(ask('gh', ['api', `repos/${repo}`, '--jq', '.visibility']), `GitHub does not show ${repo}. Is there such a repository, and is gh installed and signed in? gh auth login -s workflow`)
  if (seen !== 'public' && !mayCost) stop(`Nothing was sent: ${repo} is ${seen}, and there every minute of a Mac costs money. Make it public, or write "recordingMayCost": true into app-design-system.json.`)

  const wanted = apps.map((app) => ({ app, list: join(stage, folder, app, 'build/to-record.json') })).filter(({ list }) => existsSync(list)).flatMap(({ app, list }) => read(list).map((one) => ({ app, ...one })))
  let workflow = readFileSync(file('record-on-github.yml'), 'utf8').replace(/(?<=\bdevice: )\[.*\]/, `[${[...new Set(wanted.map(({ device }) => device))].join(', ')}]`)
  if (mayCost) workflow = workflow.replace(/^.*free in a public.*\n.*\bif: .*\n/m, '')
  mkdirSync(join(stage, '.github/workflows'), { recursive: true })
  writeFileSync(join(stage, '.github/workflows/record.yml'), workflow)
  mkdirSync(here, { recursive: true })
  rmSync(repository, { recursive: true, force: true })
  need(git(['init', '--quiet', '--bare']), 'git')
  // All of it, whatever somebody has told git to leave out.
  need(git(['add', '--all', '--force', '.'], { cwd: stage, env: { GIT_WORK_TREE: stage } }), 'git')
  const tree = need(git(['write-tree']), 'git')
  const branch = `record-${tree.slice(0, 12)}`
  tidy(branch)
  const branches = need(git(['ls-remote', address(repo)]), `${repo} does not answer.`).split('\n').filter(Boolean).map((line) => line.split('\t'))
  let commit = branches.find(([, name]) => name === `refs/heads/${branch}`)?.[0]
  if (commit) console.log('This was sent already, so it goes on from there.')
  else {
    for (const app of apps) run(app, [process.execPath, file('../tools/check-app.mjs')])
    // Whatever else goes along is asked about.
    const isOurs = (path) => ['.github', ...['node_modules', 'record.sh', ...apps.map((app) => join(app, 'build'))].map((one) => join(folder, one))].some((one) => path === one || path.startsWith(`${one}/`))
    const files = git(['ls-tree', '-r', '-z', tree]).split('\0').filter(Boolean).map((line) => /^\S+ \S+ (\S+)\t([^]*)$/.exec(line).slice(1).reverse())
    await agree(files.filter(([path]) => !isOurs(path)), repo, stage, answer)
    if (read('package.json').scripts?.['ios:private']) run('.', ['npm', 'run', '--silent', 'ios:private', '--', stage])
  }
  // Also of what another computer sent, because whoever takes it in deletes the branch.
  writeFileSync(sent, JSON.stringify({ repo, branch }))
  // An earlier recording of these does not count any more, so what is left is what has not come back.
  for (const app of new Set(wanted.map((one) => one.app))) {
    if (existsSync(sources(app))) writeFileSync(sources(app), JSON.stringify(Object.fromEntries(Object.entries(recorded(app)).filter(([name]) => !wanted.some((one) => one.app === app && one.name === name))), null, 1))
  }
  writeFileSync(open, asked)
  if (!commit) {
    const send = (content, message, name) => {
      const made = need(git(['commit-tree', content, '-m', message]), 'git')
      need(git(['push', '--quiet', address(repo), `${made}:refs/heads/${name}`]), `GitHub did not take it. When it misses the scope “workflow”: gh auth refresh -s workflow`)
      return made
    }
    // The first branch of an empty repository becomes its main one, and that cannot be deleted.
    if (branches.length === 0) send(git(['mktree'], { input: '' }), 'Each recording has a branch of its own for as long as it takes', 'main')
    commit = send(tree, `Record with ${own.name} ${own.version}`, branch)
  }

  console.log(`\nStopping this loses nothing: the same command goes on with it.`)
  let found
  for (let silent = 0, last; found?.status !== 'completed'; await wait(found?.status === 'completed' ? 0 : 15_000)) {
    const line = ask('gh', ['api', `repos/${repo}/actions/runs?head_sha=${commit}&event=push&per_page=1`, '--jq', '.workflow_runs[0] // {} | {id, status, conclusion, html_url}'])
    const now = line ? JSON.parse(line) : {}
    silent = now.id ? 0 : silent + 1
    if (silent > 20) stop(`GitHub says nothing about it for five minutes. ${line ? `May Actions run there? https://github.com/${repo}/settings/actions` : ask.said}`)
    if (!now.id) continue
    found = now
    if (last !== (last = now.status)) console.log(`${new Date().toTimeString().slice(0, 5)} ${now.status.replace('_', ' ')}: ${now.html_url}`)
  }
  rmSync(back, { recursive: true, force: true })
  const isBack = ask('gh', ['run', 'download', String(found.id), '--repo', repo, '--dir', back]) !== undefined
  // Without its branch nobody could fetch it again. What GitHub has thrown away by now has to be recorded again.
  if (!isBack && found.conclusion === 'success' && !/no valid artifacts/.test(ask.said)) stop(`It did not come. The same command fetches it again.\n${ask.said}`)
  const files = isBack ? globSync('**/*-from-mac.tgz', { cwd: back }).sort() : []
  const failed = files.filter((one) => spawnSync(process.execPath, [file('app-design-system.mjs'), 'import', join(back, one)], { stdio: 'inherit' }).status !== 0)
  tidy()
  rmSync(back, { recursive: true, force: true })
  const left = wanted.filter(({ app, name, all }) => recorded(app)[name]?.all !== all).length
  if (left > 0) stop(`Recorded ${wanted.length - left} of ${wanted.length}. The same command again records only the ${left} that ${left > 1 ? 'are' : 'is'} left. What the Mac said: ${found.html_url}`)
  close()
  if (found.conclusion !== 'success' || failed.length > 0) stop(`Everything is recorded, but not everything worked there: ${found.html_url}`)
  console.log('Everything is recorded. Next: npm run ios:storybook')
}
