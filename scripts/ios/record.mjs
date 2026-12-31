#!/usr/bin/env node
// Records the flows of a product: here, when this is a Mac, or on another one that gets everything in one file. Here it
// only decides which flows; scripts/ios/on-mac.sh does the rest, and that needs no Node and no network.
//
//   npm run ios:record                          every flow, on every device that it asks for
//   npm run ios:record -- --changed             only the flows whose code or flow.json has changed since they were recorded
//   npm run ios:record -- --only loan           these flows on iPhone; with --device all on every device that they ask for
//   npm run ios:record -- --device ipad         iphone, ipad, duo, duo-folded or all
//   npm run ios:record -- --changed --list      only says which ones, on any computer
//   npm run ios:handoff                         packs the app for a Mac into build/<product>-for-mac.tgz, with the flows that
//                                               have changed. --all, --only and --device choose others
import { spawnSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { chmodSync, cpSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs'
import { basename, join, relative } from 'node:path'
import { fileURLToPath } from 'node:url'
import { parseArgs } from 'node:util'
import { devices } from '../../apps/template/src/ios/graph.ts'
import { outdated, sourcesOfFlows } from './flow-sources.mjs'
import { app, root, stories, storybook } from './project.mjs'
import { plan } from './states.mjs'

const stop = (message) => {
  console.error(message)
  process.exit(1)
}

function options() {
  try {
    return parseArgs({ options: {
      handoff: { type: 'boolean' }, all: { type: 'boolean' }, changed: { type: 'boolean' }, list: { type: 'boolean' }, only: { type: 'string' }, device: { type: 'string' },
    } }).values
  } catch (error) {
    return stop(error.message)
  }
}
const { handoff, list, only, all: everything = !handoff, changed = !everything && !only, device = only ? 'iphone' : 'all' } = options()
if (device !== 'all' && !devices[device]) stop(`A device is ${Object.keys(devices).join(', ')} or all, not ${device}.`)

const all = sourcesOfFlows()
const names = only?.split(',')
const unknown = names?.filter((one) => !all.some(({ name, flow }) => [name, flow].includes(one)))
if (unknown?.length) stop(`There is no flow ${unknown.join(', ')}. The flows: ${[...new Set(all.map(({ flow }) => flow))].join(', ')}`)
const wanted = (changed ? outdated(all) : all)
  .filter((one) => (device === 'all' || one.device === device) && (!names || names.includes(one.name) || names.includes(one.flow)))
if (wanted.length === 0) {
  console.log(!changed ? `No flow asks for ${device}. Add it to "devices" in its flow.json.`
    : `No flow has changed since it was recorded.${handoff ? ' To record all of them again: npm run ios:handoff -- --all' : ''}`)
  process.exit()
}
if (list) {
  console.log(wanted.map(({ name }) => name).join('\n'))
  process.exit()
}

const toRecord = JSON.stringify(wanted.map(({ name, device: on, all: print }) => ({ name, device: on, all: print })), null, 1)
const build = join(root, 'build')
mkdirSync(build, { recursive: true })
if (handoff) pack()
else {
  writeFileSync(join(build, 'to-record.json'), toRecord)
  const { status } = spawnSync('bash', [fileURLToPath(new URL('./on-mac.sh', import.meta.url))], { cwd: root, stdio: 'inherit' })
  if (status === 0) console.log('Next: npm run ios:convert')
  process.exitCode = status ?? 1
}

function pack() {
  const own = 'node_modules/@qijenchen/app-design-system'
  if (!existsSync(join(root, own))) stop('Nothing is installed here yet: npm run setup:all')
  const folder = basename(root)
  const stage = join(build, 'for-mac')
  const inside = join(stage, folder)
  rmSync(stage, { recursive: true, force: true })
  const made = [join(storybook, 'ui-flow'), stories]
  for (const path of [app, 'app-design-system.json', own]) {
    // The package can be a link to somewhere else.
    cpSync(join(root, path), join(inside, path), { recursive: true, dereference: true, filter: (from) => !made.includes(from) && basename(from) !== 'node_modules' })
  }
  mkdirSync(join(inside, 'build'))
  writeFileSync(join(inside, 'build/to-record.json'), toRecord)
  writeFileSync(join(inside, 'build/states-to-take.json'), JSON.stringify(plan()))
  // The Mac says when somebody has changed one of them there.
  const sums = readdirSync(join(inside, app), { recursive: true, withFileTypes: true }).filter((entry) => entry.isFile()).map((entry) => relative(inside, join(entry.parentPath, entry.name)))
    .map((path) => `${createHash('sha256').update(readFileSync(join(inside, path))).digest('hex')}  ${path}\n`)
  writeFileSync(join(inside, 'build/sources.sha256'), sums.join(''))
  writeFileSync(join(inside, 'record.sh'), `#!/bin/bash
# Records the app in this folder. This Mac needs Xcode 27 with the simulators of iOS 27, and no network.
cd "$(dirname "$0")" && exec bash ${own}/tools/on-mac.sh --pack
`)
  chmodSync(join(inside, 'record.sh'), 0o755)
  const file = join(build, `${folder}-for-mac.tgz`)
  // Without it, a Mac adds a file for every file.
  const { status, stderr, error } = spawnSync('tar', ['-czf', file, '-C', stage, folder], { encoding: 'utf8', env: { ...process.env, COPYFILE_DISABLE: '1' } })
  if (status !== 0) stop(`tar: ${error?.message ?? stderr}`)
  rmSync(stage, { recursive: true, force: true })
  console.log(`${Math.ceil(statSync(file).size / 1e5) / 10} MB: ${file}
It records ${wanted.map(({ name }) => name).join(', ')}.
On the Mac, with Xcode 27 and without any network:

  tar -xzf ${basename(file)} && bash ${folder}/record.sh

It says where the file for the way back is. Then here: npm run ios:import -- <that file>`)
}
