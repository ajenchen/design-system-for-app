#!/usr/bin/env node
// Checks on Linux what scripts/ios/on-mac.sh does on a Mac, with programs that only answer as those of Xcode do: what it says
// when something is missing, and what it packs for the way back. release.yml runs it on a Mac.
//
//   node scripts/ios/check-on-mac.mjs
import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { devices } from '../../apps/template/src/ios/graph.ts'

const here = fileURLToPath(new URL('.', import.meta.url))
const models = Object.fromEntries([...readFileSync(join(here, 'record.sh'), 'utf8').matchAll(/^ {2}([a-z-]+)\) model="([^"]+)"/gm)].map(([, device, model]) => [device, model]))
for (const device of Object.keys(devices)) assert.ok(models[device], `record.sh has no simulator for ${device}`)

const work = mkdtempSync(join(tmpdir(), 'on-mac-'))
const product = join(work, 'garden-club')
const app = join(product, 'apps/garden-club')
const [tools, programs, build] = [join(work, 'tools'), join(work, 'programs'), join(app, 'build')]
const write = (path, text) => writeFileSync(path, text, { mode: 0o755 })
const program = (name, text) => write(join(programs, name), `#!/bin/bash\n${text}\n`)
for (const folder of [tools, programs, build]) mkdirSync(folder, { recursive: true })
cpSync(join(here, 'on-mac.sh'), join(tools, 'on-mac.sh'))

/** A recorder that leaves files instead of pictures. The flow `broken` does not get to its end, `slow` starts the second time, `hangs` never. */
const recorder = `#!/bin/bash
${Object.entries(models).map(([device, model]) => `  ${device}) model="${model}" ;;`).map((line) => `: '\n${line}\n'`).join('\n')}
if [ "$2" = build ]; then
  [ ! -f broken-swift ] || { echo "$PWD/A.swift:3:5: error: cannot find 'Tga' in scope"; exit 1; }
  echo "all of what Xcode said" > build/build.log
  exit
fi
for name in \${6//,/ }; do
  [ $name != broken ] || { echo "The UI tests failed."; exit 1; }
  [[ $name != endless* ]] || sleep 60
  echo "$name" >> build/tried
  if [ $name = hangs ] || { [ $name = slow ] && [ "$(grep -c slow build/tried)" = 1 ]; }; then echo "error: Timed out while launching application via Xcode" > build/test.log; exit 1; fi
  mkdir -p build/recordings/$name && echo '{}' > build/recordings/$name/recording.json
  # The Bash of macOS sees no time shorter than a second.
  touch -d '2 seconds' build/recordings/$name/recording.json
done`

const runtime = (more) => ({ platform: 'iOS', version: '27.0', isAvailable: true, identifier: 'ios-27', supportedDeviceTypes: Object.values(models).map((name) => ({ name })), ...more })
const flows = [{ name: 'loan', device: 'iphone', all: 'a1' }, { name: 'loan-duo', device: 'duo', all: 'a2' }]
function record({ system = 'Darwin', only = '', seconds = '', xcode = 'Xcode 27.0\nBuild version 27A1', runtimes = [runtime()], simulators = [models.iphone], list = flows } = {}, ...args) {
  for (const path of ['recordings', 'logs', 'said.txt', 'build.log', 'test.log', 'tried']) rmSync(join(build, path), { recursive: true, force: true })
  rmSync(join(work, 'made'), { force: true })
  write(join(tools, 'record.sh'), recorder)
  writeFileSync(join(build, 'to-record.json'), JSON.stringify(list))
  program('uname', `echo ${system}`)
  program('caffeinate', 'while kill -0 $3 2> /dev/null; do sleep 0.1; done')
  program('xcodebuild', xcode ? `echo '${xcode}'` : 'exit 1')
  program('xcrun', `case "$3" in
    runtimes) ${runtimes ? `echo '${JSON.stringify({ runtimes })}'` : 'exit 72'} ;;
    devices) echo '${JSON.stringify({ devices: { 'ios-27': simulators.map((name) => ({ name })) } })}' ;;
    *) echo "$*" >> ${join(work, 'made')} ;;
  esac`)
  // Nothing of what this computer has besides: a Mac without Node has these.
  const { status, stdout, stderr } = spawnSync('/bin/bash', [join(tools, 'on-mac.sh'), ...args], { cwd: args.length > 0 ? product : app, encoding: 'utf8', env: { HOME: work, RECORD_DEVICE: only, RECORD_SECONDS: seconds, PATH: `${programs}:/usr/bin:/bin` } })
  return { status, says: stdout + stderr, made: existsSync(join(work, 'made')) ? readFileSync(join(work, 'made'), 'utf8').trim().split('\n') : [] }
}

try {
  const missing = [
    [{ system: 'Linux' }, /needs a Mac/],
    [{ xcode: '' }, /Xcode 27 is missing/],
    [{ xcode: 'Xcode 26.4' }, /This is Xcode 26/],
    [{ runtimes: null }, /has not been set up/],
    [{ runtimes: [] }, /simulators of iOS 27 are missing/],
    [{ runtimes: [runtime({ version: '26.4' })] }, /simulators of iOS 27 are missing/],
    [{ runtimes: [runtime({ isAvailable: false })] }, /simulators of iOS 27 are missing/],
    [{ runtimes: [runtime({ platform: 'watchOS' })] }, /simulators of iOS 27 are missing/],
    [{ runtimes: [runtime({ supportedDeviceTypes: [] })] }, /have no iPhone Duo/],
  ]
  for (const [mac, pattern] of missing) {
    const { status, says } = record(mac)
    assert.match(says, pattern)
    assert.equal(status, 1)
  }

  const sources = () => JSON.parse(readFileSync(join(build, 'recordings/sources.json'), 'utf8'))
  const good = record()
  assert.equal(good.status, 0, good.says)
  assert.deepEqual(good.made, [`simctl create ${models.duo} ${models.duo} ios-27`])
  assert.match(good.says, /iPhone 18 Pro: 1 of 1 in .*\niPhone Duo: 1 of 1 in /)
  assert.deepEqual(sources(), { loan: { all: 'a1' }, 'loan-duo': { all: 'a2' } })
  assert.deepEqual(record({ simulators: Object.values(models) }).made, [])

  const back = join(work, 'garden-club-from-mac.tgz')
  const inside = (path, of = 'apps/garden-club') => spawnSync('tar', ['-xzOf', back, `${of}/build/${path}`], { encoding: 'utf8' }).stdout
  const packed = (more) => {
    rmSync(back, { force: true })
    return record(more, '--pack')
  }
  assert.equal(packed().status, 0)
  assert.match(inside('logs/said.txt'), /^Everything is recorded\.$/m)
  assert.match(inside('logs/build.log'), /what Xcode said/)
  assert.equal(inside('recordings/loan/recording.json'), '{}\n')

  // One flow does not work: the other one still goes back.
  const some = packed({ list: [...flows, { name: 'broken', device: 'iphone', all: 'a3' }] })
  assert.equal(some.status, 1)
  assert.match(inside('logs/said.txt'), /iPhone 18 Pro: 1 of 2 in .*[^]*^Not everything worked\.$/m)
  assert.deepEqual(Object.keys(JSON.parse(inside('recordings/sources.json'))), ['loan', 'loan-duo'])

  // The time is up: what is finished goes back, and nothing begins any more.
  const half = packed({ seconds: '3', list: [flows[0], { name: 'endless', device: 'iphone', all: 'a5' }, { name: 'endless-duo', device: 'duo', all: 'a6' }] })
  assert.equal(half.status, 1)
  assert.match(inside('logs/said.txt'), /^The time is up\.$[^]*iPhone 18 Pro: 1 of 2 in [^]*iPhone Duo: 0 of 1 in [^]*^Not everything worked\.$/m)
  assert.doesNotMatch(half.says, /in \d\d+ seconds/)
  assert.deepEqual(Object.keys(JSON.parse(inside('recordings/sources.json'))), ['loan'])

  // Several Macs get the same file, and each records one device.
  assert.equal(packed({ only: 'duo' }).status, 0)
  assert.deepEqual(Object.keys(JSON.parse(inside('recordings/sources.json'))), ['loan-duo'])
  assert.match(packed({ only: 'ipad' }).says, /No flow is recorded on ipad/)

  // Xcode gives up while it starts the app: once more, and only once.
  const again = (name) => record({ list: [{ name, device: 'iphone', all: 'a4' }] })
  assert.equal(again('slow').status, 0)
  assert.equal(again('hangs').status, 1)
  assert.equal(readFileSync(join(build, 'tried'), 'utf8'), 'hangs\nhangs\n')

  // Another app in the same product: both are recorded, each in its own folder, and one that fails does not stop the other.
  const second = 'apps/shop/app'
  mkdirSync(join(product, second, 'build'), { recursive: true })
  writeFileSync(join(product, second, 'build/to-record.json'), JSON.stringify([{ name: 'loan', device: 'iphone', all: 'b1' }]))
  const both = packed({ list: [flows[0], { name: 'broken', device: 'iphone', all: 'a3' }] })
  assert.equal(both.status, 1)
  assert.match(both.says, /^== apps\/garden-club$[^]*^Not everything worked\.$[^]*^== apps\/shop\/app$[^]*^Everything is recorded\.$/m)
  assert.deepEqual([undefined, second].map((of) => JSON.parse(inside('recordings/sources.json', of))), [{ loan: { all: 'a1' } }, { loan: { all: 'b1' } }])
  rmSync(join(product, second), { recursive: true })

  // Swift that does not compile: nothing is recorded, and the file says where the mistake is, as the repository names it.
  writeFileSync(join(app, 'broken-swift'), '')
  assert.equal(packed().status, 1)
  assert.match(inside('logs/said.txt'), /^apps\/garden-club\/A\.swift:3:5: error/m)
  assert.equal(inside('recordings/loan/recording.json'), '')
  rmSync(join(app, 'broken-swift'))

  // Something was repaired on the Mac: the pictures do not count as those of the code in the repository.
  writeFileSync(join(build, 'sources.sha256'), `${'0'.repeat(64)}  A.swift\n`)
  writeFileSync(join(app, 'A.swift'), 'let a = 1\n')
  assert.match(packed().says, /^Changed on this Mac.*\nA\.swift$/m)
  assert.equal(inside('recordings/sources.json'), '')
  console.log(`自我檢查：少了東西的 ${missing.length} 種 Mac，每一種都說得出少了什麼；錄到的和 Xcode 說的都會帶回來`)
} finally {
  rmSync(work, { recursive: true, force: true })
}
