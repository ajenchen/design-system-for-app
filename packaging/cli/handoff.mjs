// Packs the apps that have something to record, the library and what records them into build/<folder>-for-mac.tgz. A Mac needs
// nothing else. tools/record.mjs says which flows, tools/on-mac.sh does the rest there, and tools/import-recordings.mjs takes
// in what comes back.
import { spawnSync } from 'node:child_process'
import { chmodSync, cpSync, existsSync, mkdirSync, rmSync, statSync, writeFileSync } from 'node:fs'
import { basename, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { chosen, sayWhich, whichOf } from './apps.mjs'
import { own, stop } from './product.mjs'

const { apps, rest } = chosen(process.argv.slice(2))
if (apps.length > 1 && rest.some((one) => one.startsWith('--only'))) stop(whichOf(apps))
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
if (!existsSync(inside)) process.exit()

// The package can be a link to somewhere else.
cpSync(library, join(inside, library), { recursive: true, dereference: true, filter: (from) => basename(from) !== 'node_modules' })
writeFileSync(join(inside, 'record.sh'), `#!/bin/bash
# Records the apps in this folder. This Mac needs Xcode 27 with the simulators of iOS 27, and no network.
cd "$(dirname "$0")" && exec bash ${library}/tools/on-mac.sh --pack
`)
chmodSync(join(inside, 'record.sh'), 0o755)
const file = resolve('build', `${folder}-for-mac.tgz`)
// Without the variable, a Mac adds a file for every file.
const { status, stderr, error } = spawnSync('tar', ['-czf', file, '-C', stage, folder], { encoding: 'utf8', env: { ...process.env, COPYFILE_DISABLE: '1' } })
if (status !== 0) stop(`tar: ${error?.message ?? stderr}`)
rmSync(stage, { recursive: true, force: true })
console.log(`
${Math.ceil(statSync(file).size / 1e5) / 10} MB: ${file}
On the Mac, with Xcode 27 and without any network:

  tar -xzf ${basename(file)} && bash ${folder}/record.sh

It says where the file for the way back is. Then here: npm run ios:import -- <that file>`)
