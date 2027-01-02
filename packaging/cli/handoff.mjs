// Packs the apps that have something to record, the library and what records them into build/<folder>-for-mac.tgz. A Mac needs
// nothing else. tools/record.mjs says which flows, tools/on-mac.sh does the rest there, and tools/import-recordings.mjs takes
// in what comes back. `npm run ios:record` on a computer that is no Mac does the same with --send: then a Mac of GitHub does it
// at once, when app-design-system.json says where (github.mjs).
import { spawnSync } from 'node:child_process'
import { chmodSync, cpSync, existsSync, mkdirSync, rmSync, statSync, writeFileSync } from 'node:fs'
import { basename, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { chosen, sayWhich, settings, whichOf } from './apps.mjs'
import { close, goesOn, recordOnGitHub } from './github.mjs'
import { own, read, stop } from './product.mjs'

let { apps, rest } = chosen(process.argv.slice(2))
const isSent = rest.includes('--send') && rest.splice(rest.indexOf('--send'), 1)
const [, answer] = rest.includes('--publish') ? rest.splice(rest.indexOf('--publish'), 2) : []
const places = isSent ? apps.map((app) => read(join(app, settings))) : []
const [{ recordOn: repo, recordingMayCost: mayCost } = {}] = places
if (places.some((one) => one.recordOn !== repo || one.recordingMayCost !== mayCost)) stop(`These apps do not say the same about where to record (recordOn, recordingMayCost). ${whichOf(apps)}`)
if (apps.length > 1 && rest.some((one) => one.startsWith('--only'))) stop(whichOf(apps))
// What was asked with the same words and is not finished goes on with what is left.
const asked = JSON.stringify([apps, rest])
if (repo && goesOn(asked)) rest = ['--changed', ...rest.filter((one) => one !== '--all')]
const withoutMac = `

Without a Mac, one of GitHub can do it, when everybody may see the app. That costs nothing. Once: install gh (https://cli.github.com)
and sign in with gh auth login -s workflow. Make a public repository there. It stays empty, and all your apps can share it. Write it into
app-design-system.json, "recordOn": "<owner>/<repository>", and run this again. It shows what becomes public before it sends anything.`
const library = join('node_modules', own.name)
if (!existsSync(library)) stop('Run this in the main folder of the product, after npm run setup:all.')

const folder = basename(resolve('.'))
const stage = resolve('build/for-mac')
const inside = join(stage, folder)
rmSync(stage, { recursive: true, force: true })
for (const app of apps) {
  sayWhich(app, apps)
  const { status } = spawnSync(process.execPath, [fileURLToPath(new URL('../tools/record.mjs', import.meta.url)), `--into=${inside}`, ...rest], { cwd: app, stdio: 'inherit' })
  if (status !== 0) process.exit(status ?? 1)
}
if (!existsSync(inside)) {
  if (repo) close()
  process.exit()
}

// The package can be a link to somewhere else.
cpSync(library, join(inside, library), { recursive: true, dereference: true, filter: (from) => basename(from) !== 'node_modules' })
writeFileSync(join(inside, 'record.sh'), `#!/bin/bash
# Records the apps in this folder. This Mac needs Xcode 27.1 or later with the simulators of iOS 27, and no network.
cd "$(dirname "$0")" && exec bash ${library}/tools/on-mac.sh --pack
`)
chmodSync(join(inside, 'record.sh'), 0o755)
if (repo) {
  await recordOnGitHub({ stage, folder, apps, repo, mayCost, answer, asked })
  process.exit()
}
const file = resolve('build', `${folder}-for-mac.tgz`)
// Without the variable, a Mac adds a file for every file.
const { status, stderr, error } = spawnSync('tar', ['-czf', file, '-C', stage, folder], { encoding: 'utf8', env: { ...process.env, COPYFILE_DISABLE: '1' } })
if (status !== 0) stop(`tar: ${error?.message ?? stderr}`)
rmSync(stage, { recursive: true, force: true })
console.log(`
${Math.ceil(statSync(file).size / 1e5) / 10} MB: ${file}
On the Mac, with Xcode 27.1 or later and without any network:

  tar -xzf ${basename(file)} && bash ${folder}/record.sh

It says where the file for the way back is. Then here: npm run ios:import -- <that file>${isSent ? withoutMac : ''}`)
