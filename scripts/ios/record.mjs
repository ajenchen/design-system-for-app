#!/usr/bin/env node
// Records the flows of an app: here, when this is a Mac, or on another one that gets everything (packaging/cli/handoff.mjs). Here
// it only decides which flows; scripts/ios/on-mac.sh does the rest, and that needs no Node and no network.
//
//   npm run ios:record                          every flow, on every device that it asks for
//   npm run ios:record -- --changed             only the flows whose code or flow.json has changed since they were recorded
//   npm run ios:record -- --only loan           these flows on iPhone; with --device all on every device that they ask for
//   npm run ios:record -- --device ipad         iphone, ipad, duo, duo-folded or all
//   npm run ios:record -- --changed --list      only says which ones, on any computer
//   … --into=<folder>                           only puts there what a Mac needs of this app, for npm run ios:handoff. That is
//                                               only what has changed: --all, --only and --device choose others
import { spawnSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { cpSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { basename, join, relative } from 'node:path'
import { fileURLToPath } from 'node:url'
import { parseArgs } from 'node:util'
import { devices } from '../../apps/template/src/ios/graph.ts'
import { outdated, sourcesOfFlows } from './flow-sources.mjs'
import { app, build, root, storybook } from './project.mjs'
import { plan } from './states.mjs'

const stop = (message) => {
  console.error(message)
  process.exit(1)
}

function options() {
  try {
    return parseArgs({ options: {
      into: { type: 'string' }, all: { type: 'boolean' }, changed: { type: 'boolean' }, list: { type: 'boolean' }, only: { type: 'string' }, device: { type: 'string' },
    } }).values
  } catch (error) {
    return stop(error.message)
  }
}
const { into, list, only, all: everything = !into, changed = !everything && !only, device = only ? 'iphone' : 'all' } = options()
if (device !== 'all' && !devices[device]) stop(`A device is ${Object.keys(devices).join(', ')} or all, not ${device}.`)

const all = sourcesOfFlows()
const names = only?.split(',')
const unknown = names?.filter((one) => !all.some(({ name, flow }) => [name, flow].includes(one)))
if (unknown?.length) stop(`There is no flow ${unknown.join(', ')}. The flows: ${[...new Set(all.map(({ flow }) => flow))].join(', ')}`)
const wanted = (changed ? outdated(all) : all)
  .filter((one) => (device === 'all' || one.device === device) && (!names || names.includes(one.name) || names.includes(one.flow)))
if (wanted.length === 0) {
  console.log(!changed ? `No flow asks for ${device}. Add it to "devices" in its flow.json.`
    : `No flow has changed since it was recorded.${into ? ' To record all of them again: npm run ios:record -- --all' : ''}`)
  process.exit()
}
if (list) {
  console.log(wanted.map(({ name }) => name).join('\n'))
  process.exit()
}

const toRecord = JSON.stringify(wanted.map(({ name, device: on, all: print }) => ({ name, device: on, all: print })), null, 1)
if (into) pack()
else {
  mkdirSync(build, { recursive: true })
  writeFileSync(join(build, 'to-record.json'), toRecord)
  const { status } = spawnSync('bash', [fileURLToPath(new URL('./on-mac.sh', import.meta.url))], { stdio: 'inherit' })
  if (status === 0) console.log('Next: npm run ios:convert')
  process.exitCode = status ?? 1
}

function pack() {
  // Nor what only people read, because it can go to a place where everybody can.
  const stays = [build, storybook, ...['plan.md', 'custom.json', 'README.md'].map((name) => join(root, app, name))]
  cpSync(join(root, app), join(into, app), { recursive: true, dereference: true, filter: (from) => !stays.includes(from) && basename(from) !== 'node_modules' })
  const toMac = join(into, app, 'build')
  // The Mac says when somebody has changed one of them there.
  const sums = readdirSync(join(into, app), { recursive: true, withFileTypes: true }).filter((entry) => entry.isFile()).map((entry) => join(entry.parentPath, entry.name))
    .map((path) => `${createHash('sha256').update(readFileSync(path)).digest('hex')}  ${relative(join(into, app), path)}\n`)
  mkdirSync(toMac)
  writeFileSync(join(toMac, 'sources.sha256'), sums.join(''))
  writeFileSync(join(toMac, 'to-record.json'), toRecord)
  writeFileSync(join(toMac, 'states-to-take.json'), JSON.stringify(plan()))
  console.log(`To record: ${wanted.map(({ name }) => name).join(', ')}`)
}
