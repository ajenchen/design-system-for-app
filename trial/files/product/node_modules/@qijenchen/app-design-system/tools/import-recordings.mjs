#!/usr/bin/env node
// Takes in the file that a Mac made with what npm run ios:handoff had packed, and converts the recordings for Storybook.
// When something did not work there, it says what: nobody here can ask Xcode.
//
//   npm run ios:import -- <product>-from-mac.tgz
import { spawnSync } from 'node:child_process'
import { cpSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs'
import { join, relative, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { outdated, recordedSources, recordingsFolder, writtenSources } from './flow-sources.mjs'
import { root } from './project.mjs'

const stop = (message) => {
  console.error(message)
  process.exit(1)
}
function tar(...args) {
  const { status, stdout, stderr, error } = spawnSync('tar', args, { encoding: 'utf8', maxBuffer: 1e9 })
  if (status !== 0) stop(`tar ${args.join(' ')}\n${error?.message ?? stderr}`)
  return stdout
}

const [given] = process.argv.slice(2)
if (!given || !existsSync(given)) stop('Usage: npm run ios:import -- <the file that the Mac made>')
const file = resolve(given)
const wrong = tar('-tzf', file).split('\n').filter(Boolean).find((path) => !/^(?:recordings|logs)(?:\/|$)/.test(path) || path.split('/').includes('..'))
if (wrong) stop(`This file is not from a Mac that recorded: it has ${wrong}`)
const incoming = join(root, 'build/from-mac')
rmSync(incoming, { recursive: true, force: true })
mkdirSync(incoming, { recursive: true })
tar('-xzf', file, '-C', incoming)

const from = join(incoming, 'recordings')
const names = (existsSync(from) ? readdirSync(from) : []).filter((name) => existsSync(join(from, name, 'recording.json')))
const said = join(incoming, 'logs/said.txt')
const says = existsSync(said) ? readFileSync(said, 'utf8').trim() : ''
const failed = /^Not everything worked\.$/m.test(says)
if (failed) console.log(`The Mac said:\n\n${says}\n\nAll of it, also from Xcode: ${relative(root, join(incoming, 'logs'))}\n`)
else if (says.includes('Changed on this Mac')) console.log(says.slice(says.indexOf('Changed on this Mac'), says.indexOf('\nBuilding')) + '\n')
if (names.length === 0) stop('There is no recording in this file.')

const sources = { ...recordedSources(), ...Object.fromEntries(names.map((name) => [name, undefined])), ...recordedSources(join(from, 'sources.json')) }
for (const name of names) {
  rmSync(join(recordingsFolder, name), { recursive: true, force: true })
  cpSync(join(from, name), join(recordingsFolder, name), { recursive: true })
}
writeFileSync(writtenSources, JSON.stringify(sources, null, 1))
rmSync(from, { recursive: true, force: true })
const older = outdated().map(({ name }) => name).filter((name) => names.includes(name))
console.log(`${names.length} recordings${older.length > 0 ? `. The code here is not the one they show: ${older.join(', ')}` : ''}`)
const { status } = spawnSync(process.execPath, [fileURLToPath(new URL('./convert-recordings.mjs', import.meta.url))], { cwd: root, stdio: 'inherit' })
process.exitCode = failed ? 1 : status
