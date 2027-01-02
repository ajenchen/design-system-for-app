#!/usr/bin/env node
// Proves the package where nothing can be reached but one npm registry: http, with a token, without DNS. That is the mode
// http-closed of the design system, whose own check makes a new product (scripts/verify-registry-install.mjs). This one makes
// a new product with the lines of docs/ios-use.md and nothing else, as a person does. Then it puts an app beside the web
// app of a product with rules of its own, and a second one into a folder of its own, does everything there that needs no Mac,
// packs the apps for one and moves the product to the next version. A Storybook that was built outside comes in as a package and is looked at there. Needs
// Linux, sudo without a password and `ip`.
//
//   node scripts/ios/check-closed.mjs <package.tgz> <pictures.tgz>
//
// What the Mac does with the file is check-handoff.sh. release.yml takes in what comes back.
import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, resolve } from 'node:path'
import { readPackageJsonFromTarball, spawnFakeNpmMirror } from '../lib/fake-npm-mirror.mjs'
import { which } from '../lib/registry-install-runner.mjs'
import {
  CONNECT_PROBE_SOURCE, inNamespaceArgv, isolationPlan, isolationSetupCommands, isolationTeardownCommands, simulatedNextVersion,
} from '../lib/registry-install-verification.mjs'

const [candidate, pictures] = process.argv.slice(2).map((one) => resolve(one))
const { name, version } = readPackageJsonFromTarball(readFileSync(candidate))
const pictured = readPackageJsonFromTarball(readFileSync(pictures))
const designSystem = JSON.parse(readFileSync('package.json', 'utf8')).dependencies['@qijenchen/design-system']
assert.equal(pictured.version, version, 'The two packages always have the same version')
const next = simulatedNextVersion(version)
const work = mkdtempSync(join(tmpdir(), 'closed-'))
const repo = join(work, 'shop')
const inRepo = (path) => readFileSync(join(repo, path), 'utf8')

function outside(command, more = {}) {
  const { status, stdout, stderr, error } = spawnSync(command[0], command.slice(1), { encoding: 'utf8', maxBuffer: 1e9, ...more })
  assert.equal(status, 0, `${command.join(' ')}\n${error?.message ?? ''}${stdout}${stderr}`)
  return stdout
}

/** The same file as the next version, to have something to update to. */
function nextVersion(file, change) {
  const folder = mkdtempSync(join(work, 'next-'))
  outside(['tar', '-xzf', file, '-C', folder])
  const manifest = join(folder, 'package/package.json')
  const { name } = JSON.parse(readFileSync(manifest, 'utf8'))
  writeFileSync(manifest, JSON.stringify({ ...JSON.parse(readFileSync(manifest, 'utf8')), version: next }, null, 2))
  change?.(join(folder, 'package'))
  outside(['npm', 'pack', '--ignore-scripts', '--pack-destination', work], { cwd: join(folder, 'package') })
  return join(work, `${name.replace('@', '').replace('/', '-')}-${next}.tgz`)
}

const plan = isolationPlan({ index: 7, tag: 'app' })
const token = createHash('sha256').update(work).digest('hex')
// Whoever has no GitHub has no gh either, and nothing here may ask for it.
const askedGitHub = join(work, 'asked-github')
const programs = join(work, 'bin')
mkdirSync(programs)
writeFileSync(join(programs, 'gh'), `#!/bin/sh\necho "gh $*" >> ${askedGitHub}\nexit 1\n`, { mode: 0o755 })
const env = {
  PATH: `${programs}:${process.env.PATH}`, HOME: join(work, 'home'), LANG: 'C.UTF-8', TERM: 'dumb', CI: 'true',
  npm_config_cache: join(work, 'npm-cache'), npm_config_update_notifier: 'false', npm_config_fund: 'false',
}
mkdirSync(env.HOME)

/** Runs a command where nothing but the registry can be reached, or nothing at all: `alone`. */
function inside(command, { cwd = repo, fails = false, more = {}, alone = false } = {}) {
  const start = Date.now()
  const wanted = { uid: process.getuid(), gid: process.getgid(), env: { ...env, ...more }, command: which(command[0]), args: command.slice(1) }
  // Whoever has only the documents can do nothing else.
  for (const [, script] of command.join(' ').matchAll(/\bnpm run (?!setup:all|verify:consumer|create-app)([\w:-]+)/g)) {
    assert.ok(told.some((text) => text.includes(`npm run ${script}`)), `npm run ${script} is in no document`)
  }
  const argv = [...inNamespaceArgv(plan, wanted)]
  if (alone) argv.splice(argv.indexOf('ip'), argv.indexOf(plan.name) - argv.indexOf('ip') + 1, 'unshare', '--net')
  const { status, stdout, stderr } = spawnSync(argv[0], argv.slice(1), { cwd, encoding: 'utf8', maxBuffer: 1e9 })
  console.log(`${status === 0 ? '·' : '!'} ${command.join(' ').replace(/\s+/g, ' ').slice(0, 110)}, ${((Date.now() - start) / 1000).toFixed(1)} s`)
  assert.equal(status === 0, !fails, `${command.join(' ')} ended with ${status}:\n${(stdout + stderr).slice(-6000)}`)
  return stdout + stderr
}
const npm = (...rest) => inside(['npm', ...rest])

/** What a person has read: the documents, and later what the commands said. */
const told = ['docs/ios-use.md', 'packaging/skills/ios-app/SKILL.md'].map((path) => readFileSync(path, 'utf8'))
/** The lines to type in the part of docs/ios-use.md with this title, with what is there in place of the examples. */
function documented(title, values) {
  const [part] = told[0].split(/^#+ /m).filter((one) => one.startsWith(`${title}\n`))
  assert.ok(part, `docs/ios-use.md has no part ${title}`)
  const lines = [...part.matchAll(/^```text\n([^]*?)^```/gm)].flatMap(([, block]) => block.trim().split('\n'))
  return lines.map((line) => Object.entries(values).reduce((text, [example, value]) => text.replaceAll(example, value), line))
}
/** The lines that a command says come next. */
const nextLines = (says) => says.slice(says.lastIndexOf('Next:')).split('\n').filter((line) => /^ {2}\S/.test(line) && !/^ {2}open /.test(line)).map((line) => line.trim())
/** A command of the package. What looks like a fault where nothing is wrong is one. */
const quiet = (...rest) => {
  const says = npm('run', ...rest)
  const odd = says.split('\n').filter((line) => /\b(?:warn(?:ing)?|error|failed|404|not found)\b|⚠|▲/i.test(line))
  assert.deepEqual(odd, [], `npm run ${rest.join(' ')} says something that looks like a fault`)
  return says
}
const megabytes = (file) => `${(statSync(file).size / 1e6).toFixed(1)} MB`
const commit = (message) => {
  inside(['git', 'add', '-A'])
  inside(['git', '-c', 'user.name=check', '-c', 'user.email=check@invalid', '-c', 'commit.gpgsign=false', 'commit', '-qm', message])
}
/** Every file that git knows, with its content. */
const files = () => new Map(outside(['git', 'ls-files', '-s'], { cwd: repo }).trim().split('\n').map((line) => /^(\S+ \S+) \d\t(.*)$/.exec(line).slice(1).reverse()))
const changedSince = (before) => {
  const now = files()
  return [...new Set([...before.keys(), ...now.keys()])].filter((path) => before.get(path) !== now.get(path)).sort()
}
const verified = () => {
  npm('run', 'setup:all')
  const says = npm('run', 'verify:consumer')
  assert.equal(says.match(/\d+ 個 Swift 檔，.*沒有問題/g)?.length, 2, 'verify:consumer 要檢查每個 app 一次')
  assert.equal(outside(['git', 'status', '--porcelain'], { cwd: repo }), '', '檢查以後有東西沒進 git')
}

let mirror
let shelf
try {
  for (const command of isolationSetupCommands(plan)) outside(['sudo', '-n', ...command])
  for (const [file, text] of [['hosts', plan.hostsFile], ['resolv.conf', plan.resolvConf]]) {
    writeFileSync(join(work, file), text)
    outside(['sudo', '-n', 'install', '-D', '-m', '644', join(work, file), `/etc/netns/${plan.name}/${file}`])
  }
  const targets = JSON.stringify(['github.com', 'registry.npmjs.org'].map((host) => ({ label: host, host, port: 443 })))
  const reached = (says) => JSON.parse(says.trim().split('\n').at(-1)).filter(({ ok }) => ok).map(({ label }) => label)
  assert.deepEqual(reached(outside([process.execPath, '-e', CONNECT_PROBE_SOURCE, targets])), ['github.com', 'registry.npmjs.org'], 'The probe sees no network outside either, so it proves nothing.')
  assert.deepEqual(reached(inside(['node', '-e', CONNECT_PROBE_SOURCE, targets], { cwd: work })), [])

  const upgrades = [nextVersion(candidate, (folder) => {
    // A rule of the template that changed.
    const rules = join(folder, 'template/governance/overlay.md')
    writeFileSync(rules, `${readFileSync(rules, 'utf8')}\n新版的一句。\n`)
  }), nextVersion(pictures)]
  mirror = await spawnFakeNpmMirror({
    host: plan.hostAddress, requireToken: token, localTarballs: [candidate, pictures, ...upgrades], endpoints: { keys: false, attestations: false, advisories: false },
  }, { workDir: work, env: { ...process.env, NODE_USE_ENV_PROXY: '1' } })
  const { registry } = mirror
  const lock = ['install', '--package-lock-only', '--no-audit', '--no-fund']
  // npm exec and npx have no lock: they take the newest version that the registry has, and a registry filled by hand has those of the list.
  const byName = new Set()
  const withoutLock = (...of) => {
    const start = mirror.requests().length
    const says = inside(...of)
    for (let index = start; index < mirror.requests().length; index += 1) byName.add(index)
    return says
  }
  const run = (program, of, ...rest) => withoutLock(['npm', 'exec', '--yes', `--package=${of}`, '--', program, ...rest], { cwd: existsSync(repo) ? repo : work })

  console.log('== A new product, with the lines of docs/ios-use.md')
  const typed = documented('封閉網路', { 'http://npm.example.com/': registry, '//npm.example.com/': registry.replace(/^https?:/, ''), '<權杖>': token })
  const start = typed.findIndex((line) => line.startsWith('npm config set registry'))
  const type = (line, cwd, more) => (line.startsWith('npx ') ? withoutLock : inside)(['sh', '-c', line.replace('npx ', 'npx --yes ')], { cwd, ...more })
  const [, , init] = typed.slice(start, start + 3).map((line, index) => (index < 2 ? type(line, work) : line))
  // Whoever leaves that out hears of it before the first thing that needs the internet.
  assert.match(type(init.replace('--closed-network', '--setup'), work, { fails: true }), /run the same command with\s+--closed-network/)
  assert.ok(!existsSync(join(work, 'garden-club')))
  const steps = nextLines(type(init, work))
  assert.equal(steps.shift(), 'cd garden-club')
  for (const line of steps) type(line, join(work, 'garden-club'))
  assert.equal(inside(['git', 'grep', '--no-index', '-l', token, '--', '.', ':!node_modules'], { cwd: join(work, 'garden-club'), fails: true }), '', 'The token is in the repository')
  type('npm run ios:check', join(work, 'garden-club'))

  console.log('== An app that only uses the components, from one file')
  const bare = join(work, 'bare')
  mkdirSync(bare)
  writeFileSync(join(bare, 'package.json'), '{ "private": true }')
  inside(['npm', 'install', '--offline', '--no-audit', '--no-fund', '--cache', join(work, 'empty-cache'), candidate], { cwd: bare, alone: true })
  assert.deepEqual(outside(['npm', 'ls', '--all', '--parseable'], { cwd: bare }).trim().split('\n').slice(1), [join(bare, 'node_modules', name)])
  // The steps are a skill that other packages can find: a folder with its name, and two fields that say when it is for whom.
  const installed = (path) => readFileSync(join(bare, 'node_modules', name, path), 'utf8')
  const skill = installed('skills/ios-app/SKILL.md')
  const [, called, says] = /^---\nname: (.+)\ndescription: ((?:(?!: | #).)+)\n---\n\n# /.exec(skill) ?? []
  assert.equal(called, 'ios-app', 'skills/ios-app/SKILL.md 的開頭要正好是 name 和 description，name 跟資料夾同名')
  assert.ok(says.startsWith('iOS app（') && says.length <= 1024 && /流程圖、原型、交付/.test(says), `description 先寫平台，也說到流程圖、原型、交付，最多 1024 字：${says}`)
  const beside = [...skill.matchAll(/\]\((?!https?:)([^)]+)\)/g)].map(([, path]) => path)
  assert.deepEqual(beside.filter((path) => path.includes('/') || !installed(`skills/ios-app/${path}`)), [], '技能只指到自己資料夾裡的檔案，才能單獨裝')
  assert.ok(installed('llms.txt').split('\n## ')[0].includes('](skills/ios-app/SKILL.md)'), 'llms.txt 開頭沒有指到步驟，只裝元件的人找不到')

  console.log('== A product of the design system with a web app and rules of its own')
  run('qijenchen-ds-init', `@qijenchen/design-system@${designSystem}`, repo)
  // The same file as in the new product. For a product with web apps docs/01-first-time-setup.md says how to write it.
  mkdirSync(join(repo, 'governance'), { recursive: true })
  writeFileSync(join(repo, 'governance/npm-registry.json'), readFileSync(join(work, 'garden-club/governance/npm-registry.json')))
  const ownRules = '# 這個產品的規則\n\n- 價格一律含稅。\n'
  writeFileSync(join(repo, 'governance/overlay.md'), ownRules)
  inside(['git', 'init', '-q'])
  npm('run', 'create-app', 'web-shop')
  // Somebody has begun in the folder of the app.
  mkdirSync(join(repo, 'apps/web-shop/app'))
  writeFileSync(join(repo, 'apps/web-shop/app/notes.md'), '# 會員要什麼\n')
  npm(...lock)
  commit('A web product')
  const before = files()

  console.log('== add')
  const [phone, counter] = ['apps/web-shop/app', 'apps/counter']
  const add = (...more) => run('app-design-system', `${name}@${version}`, 'add', ...more)
  add('phone', '--in', phone)
  assert.deepEqual(changedSince(before), [], 'add 還沒有 --yes 就寫了東西')
  told.push(add('phone', '--in', phone, '--yes'))
  npm(...lock)
  commit('An iOS app')
  const changed = changedSince(before)
  assert.deepEqual(changed.filter((path) => !path.startsWith(`${phone}/`)), ['.gitignore', 'apps/web-shop/package.json', 'governance/overlay.md', 'package-lock.json', 'package.json'])
  assert.ok(inRepo('governance/overlay.md').startsWith(ownRules), '產品自己的規則變了')
  const one = files()
  add('counter', '--yes')
  npm(...lock)
  commit('Another iOS app')
  assert.deepEqual(changedSince(one).filter((path) => !path.startsWith(`${counter}/`)), ['.gitignore', 'package-lock.json'], '第二個 app 改了別的東西')
  verified()
  const pointed = ['governance/overlay.md', `${phone}/README.md`].map((path) => inRepo(path).match(new RegExp(`node_modules/${name}/[\\w./-]+`, 'g')))
  assert.ok(pointed.every((paths) => paths?.some((path) => path.endsWith('/skills/ios-app/SKILL.md'))), `規則和 README 沒有指到步驟：${pointed.join(' ')}`)
  assert.deepEqual(pointed.flat().filter((path) => !existsSync(join(repo, path))), [], '規則指到打不開的檔案')
  assert.match(inside(['npm', 'exec', '--', 'app-design-system', 'add', 'phone'], { fails: true }), /also the name of apps\/web-shop\/app/)

  console.log('== Everything that needs no Mac, before anything is recorded')
  const flows = ['', '-ipad', '-duo', '-duo-folded'].map((one) => `workshop-registration${one}`)
  quiet('ios:stories')
  quiet('ios:convert')
  // Until it answers. There is no internet to ask for a newer version, and no browser to open.
  assert.match(inside(['npm', 'run', 'ios:storybook'], { fails: true }), new RegExp(`--app ${counter}\n +--app ${phone}`))
  const served = inside(['sh', '-c', 'setsid npm run ios:storybook -- --app apps/web-shop/app > ../storybook.log 2>&1 & for second in $(seq 60); do curl -sf http://127.0.0.1:6007/index.json && break; sleep 1; done; kill -- -$!'])
  assert.ok(served.includes('workshop-registration--flow'), 'npm run ios:storybook does not open')
  quiet('ios:build-storybook')
  const titles = [phone, counter].map((app) => Object.values(JSON.parse(inRepo(`${app}/build/storybook/index.json`)).entries).map(({ title }) => title))
  assert.ok(titles[0].every((title) => title.startsWith('Apps/phone/')) && titles[1].every((title) => title.startsWith('Apps/counter/')), `The pages of the two apps: ${titles.map(([first]) => first)}`)
  const opened = quiet('ios:check-storybook', '--', '--library', '--app', phone)
  assert.ok(opened.includes(`Not recorded yet (${flows.length}): ${flows.join(', ')}`))
  const brought = Object.keys(JSON.parse(inRepo('node_modules/@qijenchen/app-design-system-pictures/components.json')).pictures).length
  assert.ok(brought > 0)
  assert.equal(Number(/^(\d+) canvases/m.exec(opened)[1]), brought, `The components of the library are not all in the Storybook:\n${opened}`)
  quiet('ios:check')
  assert.match(inside(['npm', 'run', 'ios:check', '--', '--release'], { fails: true }), /要重錄|還沒錄/)

  console.log('== The file for a Mac')
  const typedAtMac = documented('錄影和檢查', { 'garden-club': 'shop' })
  // Nobody has said where else to record, so it packs the file.
  quiet('ios:record')
  const file = join(repo, 'build/shop-for-mac.tgz')
  console.log(`  ${megabytes(file)} to the Mac`)
  const mac = join(work, 'mac')
  mkdirSync(mac)
  outside(['cp', file, mac])
  // Here it is no Mac, and says so. It has no Node.js either.
  const packedApps = outside(['tar', '-tzf', file]).split('\n').filter((path) => path.endsWith('/build/to-record.json'))
  assert.deepEqual(packedApps.sort(), [counter, phone].map((app) => `shop/${app}/build/to-record.json`))
  const atMac = typedAtMac.find((line) => line.startsWith('tar '))
  assert.match(inside(['env', 'PATH=/usr/bin:/bin', 'sh', '-c', atMac], { cwd: mac, alone: true, fails: true }), /needs a Mac/)
  // What comes back goes to the app that it is of, although the other one has a flow of the same name.
  const back = join(work, 'back')
  const recorded = `${counter}/build/recordings/${flows[0]}/recording.json`
  mkdirSync(join(back, recorded, '..'), { recursive: true })
  writeFileSync(join(back, recorded), '{}')
  outside(['tar', '-czf', join(work, 'shop-from-mac.tgz'), '-C', back, `${counter}/build/recordings`])
  const wrong = inside(['npm', 'run', 'ios:import', '--', '../shop-from-mac.tgz'], { fails: true })
  assert.match(wrong, /^1 recordings/m, wrong)
  assert.deepEqual([counter, phone].map((app) => existsSync(join(repo, app, 'build/recordings', flows[0]))), [true, false], wrong)
  rmSync(join(repo, counter, 'build/recordings'), { recursive: true })

  console.log('== A Storybook that was built outside, as a package')
  const reviewed = '@community/phone-storybook'
  assert.match(inside(['npm', 'run', 'ios:build-storybook', '--', '--package', '--registry=https://registry.npmjs.org'], { fails: true }), /public registry/)
  quiet('ios:build-storybook', '--', '--app', phone, '--package', `--registry=${registry}`, `--name=${reviewed}`, '--version=1.0.0')
  const packed = join(repo, phone, 'build/storybook-package/community-phone-storybook-1.0.0.tgz')
  console.log(`  ${megabytes(packed)}`)
  shelf = await spawnFakeNpmMirror({ host: plan.hostAddress, localTarballs: [packed] }, { workDir: work })
  // Whoever looks at it has neither the product nor its packages.
  const reader = join(work, 'reader')
  mkdirSync(reader)
  const reads = inside(['sh', '-c', `cd ${reader} && setsid npm exec --yes --registry=${shelf.registry} ${reviewed}@1.0.0 > opened.txt 2>&1 &
    for second in $(seq 60); do grep -q ^Storybook: ${reader}/opened.txt 2> /dev/null && break; sleep 1; done
    cat ${reader}/opened.txt
    npm run ios:check-storybook -- --app ${phone} --at=http://127.0.0.1:6106/
    status=$?
    kill -- -$!
    exit $status`])
  assert.match(reads, /^Storybook: http:\/\/127\.0\.0\.1:6106\/$/m)
  assert.ok(Number(/, (\d+) clicks in Dev Mode/.exec(reads)[1]) > 0)
  assert.deepEqual(shelf.requests().filter(({ method, path }) => method === 'GET' && !decodeURIComponent(path).startsWith(`/${reviewed}`)), [], 'It asks the registry for something else')

  console.log('== update')
  const view = `${phone}/Phone/WorkshopRegistration/WorkshopsView.swift`
  writeFileSync(join(repo, view), inRepo(view).replace('"工作坊"', '"活動"'))
  commit('A screen of the product')
  assert.equal(npm('run', 'ios:record', '--', '--changed', '--list').split(flows.join('\n')).length, 3, '兩個 app 都還沒錄')
  const added = files()
  // Who has raised only the package hears what to run, and that brings the rest all the same.
  npm('install', '--save-exact', '--ignore-scripts', `${name}@${next}`)
  const [, program] = /版本不一樣.*\n.*跑 (npm exec .*)/.exec(inside(['npm', 'run', 'ios:check'], { fails: true }))
  withoutLock(['sh', '-c', program.replace('npm exec', 'npm exec --yes')])
  commit('The next version')
  assert.deepEqual(changedSince(added), [`${counter}/app-design-system.json`, `${phone}/app-design-system.json`, 'governance/overlay.md', 'package-lock.json', 'package.json'])
  assert.ok(inRepo('governance/overlay.md').startsWith(ownRules) && inRepo('governance/overlay.md').includes('新版的一句。'), '規則那一節沒有跟著升級')
  const { dependencies, devDependencies } = JSON.parse(inRepo('package.json'))
  assert.deepEqual([dependencies[name], devDependencies[pictured.name]], [next, next])
  verified()
  assert.equal(JSON.parse(inRepo(`node_modules/${name}/package.json`)).version, next)

  console.log('== The list of files for a registry that nobody fills by itself')
  const listed = new Set(inRepo(`node_modules/${name}/npm-files.txt`).trim().split('\n').map((address) => decodeURIComponent(new URL(address).pathname)))
  // What npm would install on another computer, from the same lock.
  for (const [os, cpu] of [['darwin', 'arm64'], ['win32', 'x64']]) {
    const other = join(work, os)
    outside(['git', 'clone', '-q', repo, other])
    const cache = { npm_config_cache: join(work, `npm-cache-${os}`) }
    const start = mirror.requests().length
    inside(['npm', 'ci', '--ignore-scripts', '--no-audit', `--os=${os}`, `--cpu=${cpu}`], { cwd: other, more: cache })
    const built = mirror.requests().slice(start).filter(({ path }) => path.includes(`${os}-${cpu}`))
    assert.ok(built.length > 0, `${os} 的檔案一個也沒有拿`)
    console.log(`  ${os} ${cpu}: ${built.map(({ path }) => path.split('/').at(-1)).join(' ')}`)
  }
  for (const of of [name, pictured.name]) assert.ok([...listed].some((file) => file.startsWith(`/${of}/-/`) && file.endsWith(`-${version}.tgz`)), `npm-files.txt 沒有 ${of}`)
  const nameOf = (path) => path.split('/-/')[0]
  const names = new Set([...listed].map(nameOf))
  const asked = new Set()
  const missing = new Set()
  mirror.requests().forEach(({ path, status }, index) => {
    const file = decodeURIComponent(path)
    if (!file.endsWith('.tgz') || status !== 200 || [name, pictured.name].includes(nameOf(file).slice(1))) return
    asked.add(file)
    if (byName.has(index) ? !names.has(nameOf(file)) : !listed.has(file)) missing.add(file)
  })
  assert.deepEqual([...missing], [], 'npm-files.txt 少了這些')
  assert.ok(!existsSync(askedGitHub), `有步驟要用 GitHub：${existsSync(askedGitHub) && readFileSync(askedGitHub, 'utf8')}`)
  console.log(`封閉網路：加兩個 app（一個在產品的網頁旁邊）、升級、檢查和 Storybook 都做得到，網頁的程式和產品自己的規則一個字都沒有變。拿了 ${asked.size} 個檔案，npm-files.txt 都有`)
} finally {
  await mirror?.stop()
  await shelf?.stop()
  for (const command of isolationTeardownCommands(plan)) spawnSync('sudo', ['-n', ...command])
}
