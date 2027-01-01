#!/usr/bin/env node
// What .github/workflows/release.yml asks npm, before and after it publishes the file it packed.
//
//   previous               downloads the version before this one and prints the option for scripts/verify-registry-install.mjs
//   read-back <file …>     waits until npm hands out this version and checks that it is these files, with their proof of origin
//   token                  says whether npm accepts NODE_AUTH_TOKEN, without handing anything in. Only the first version needs it
//   --selftest             what it says about each token, that no job of release.yml has one or publishes outside of main, and
//                          that publishing waits for every job that checks something
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'
import { readPackageJsonFromTarball } from '../lib/fake-npm-mirror.mjs'
import { picturesOf } from '../../packaging/cli/product.mjs'

const { name, version } = JSON.parse(readFileSync('packaging/package.json', 'utf8'))
const integrityOf = (bytes) => `sha512-${createHash('sha512').update(bytes).digest('base64')}`

/** Every version that people can install, oldest first. */
async function published(name) {
  const response = await fetch(`https://registry.npmjs.org/${name.replace('/', '%2f')}`, { cache: 'no-store' })
  if (response.status === 404) return []
  if (!response.ok) throw new Error(`npm answers ${response.status}.`)
  const { versions, time } = await response.json()
  // npm keeps the name of a package that waits for its first approval with this version.
  return Object.values(versions).filter((one) => one.version !== '0.0.0-stage')
    .sort((a, b) => time[a.version].localeCompare(time[b.version]))
}

/**
 * What is known about the token. npm has no question that proves it may hand in a name that nobody has yet, and handing one
 * in shows the name to everybody. So it is asked for the staged versions of a package that the same scope has already.
 */
function tokenSays({ isFirst, hasToken, account, answers }) {
  if (!isFirst) return { says: 'npm trusts this workflow by now, so no token is needed.' }
  const secret = 'The secret NPM_STAGE_TOKEN'
  if (!hasToken) return { isWrong: true, says: `${secret} is missing. docs/ios-release.md says how the owner makes it.` }
  if (account.status === 401) return { isWrong: true, says: `${secret} is there, but npm does not accept it. It is too old, or was not copied completely. A new one: docs/ios-release.md.` }
  const list = Object.entries(answers).map(([name, status]) => `${name} ${status === 200 ? 'yes' : `no (${status})`}`).join(', ')
  return { isOpen: !Object.values(answers).includes(200), says: `${secret} is there, and npm accepts it${account.name ? ` as ${account.name}` : `, but does not say whose it is (${account.status})`}. May it see staged versions? ${list}. Whether it may hand in a new name shows only when it does.` }
}

async function askAboutToken() {
  const ask = (path) => fetch(`https://registry.npmjs.org/${path}`, { headers: { authorization: `Bearer ${process.env.NODE_AUTH_TOKEN}` } })
  const who = await ask('-/whoami')
  const account = { status: who.status, name: who.ok ? (await who.json()).username : undefined }
  const names = ['@qijenchen/design-system', picturesOf(name), name]
  const answer = async (name) => [name, (await ask(`-/stage?page=0&perPage=1&package=${encodeURIComponent(name)}`)).status]
  return { account, answers: Object.fromEntries(await Promise.all(names.map(answer))) }
}

const actions = {
  async token() {
    const isFirst = !(await published(name)).some((one) => one.version !== version)
    const hasToken = Boolean(process.env.NODE_AUTH_TOKEN)
    const { isWrong, isOpen, says } = tokenSays({ isFirst, hasToken, ...(isFirst && hasToken ? await askAboutToken() : {}) })
    console.log(`::${isWrong ? 'error' : isOpen ? 'warning' : 'notice'}::${says}`)
    if (isWrong) process.exitCode = 1
  },

  async previous() {
    const last = (await published(name)).findLast((one) => one.version !== version)
    if (!last) return console.log('--first-release')
    const bytes = Buffer.from(await (await fetch(last.dist.tarball)).arrayBuffer())
    if (integrityOf(bytes) !== last.dist.integrity) throw new Error(`${last.dist.tarball} is not the file npm describes.`)
    const folder = resolve('build/npm/previous')
    mkdirSync(folder, { recursive: true })
    const file = join(folder, `${last.version}.tgz`)
    writeFileSync(file, bytes)
    console.log(`--previous=${file}`)
  },

  async 'read-back'(...files) {
    for (const file of files) await readBack(file)
  },
}

async function readBack(file) {
  const bytes = readFileSync(file)
  const { name } = readPackageJsonFromTarball(bytes)
  const expected = integrityOf(bytes)
  for (let minute = 0; minute < 60; minute += 1) {
    const found = (await published(name)).find((one) => one.version === version)
    if (found) {
      if (found.dist.integrity !== expected) throw new Error(`npm has another file for ${name} ${version}.`)
      if (!found.dist.attestations?.provenance) throw new Error(`npm has no proof of origin for ${name} ${version}.`)
      return console.log(`npm has ${name} ${version}: ${expected}`)
    }
    await new Promise((done) => setTimeout(done, 60_000))
  }
  throw new Error(`npm does not have ${name} ${version} yet. If it waits for approval, approve it and run this job again.`)
}

const jobsOf = (workflow) => workflow.slice(workflow.indexOf('\njobs:')).split(/^(?= {2}[\w-]+:$)/m).slice(1).map((text) => ({ name: /[\w-]+/.exec(text)[0], text }))
/** A job whose text can publish, or read a secret, and that does not say itself that it is only for main. */
const openJobs = (workflow) => jobsOf(workflow)
  .filter(({ text }) => /secrets\.|id-token: write|contents: write/.test(text) && !/^ {4}if: \$\{\{ (?:inputs\.publish && )?github\.ref == 'refs\/heads\/main' \}\}$/m.test(text) && !/^ {4}needs: .*\b(?:publish|read-back)\b/m.test(text))
  .map(({ name }) => name)
/** A job for which publishing does not wait: it could fail, and the version would go out. */
function unheardJobs(workflow) {
  const jobs = jobsOf(workflow)
  const at = jobs.findIndex(({ name }) => name === 'publish')
  const waitsFor = /^ {4}needs: \[(.*)\]$/m.exec(jobs[at].text)[1].split(', ')
  return jobs.slice(0, at).map(({ name }) => name).filter((name) => !waitsFor.includes(name))
}

function selftest() {
  const workflow = readFileSync('.github/workflows/release.yml', 'utf8')
  assert.deepEqual(openJobs(workflow), [])
  assert.deepEqual(unheardJobs(workflow), [])
  for (const job of ['ready', 'mac']) assert.deepEqual(unheardJobs(workflow.replace(`, ${job},`, ',')), [job])
  assert.match(workflow, /if: \$\{\{ inputs\.publish && github\.ref != 'refs\/heads\/main' \}\}\n +run: [^]*?exit 1/, 'Whoever starts it with publish on another branch is not told')
  const broken = [
    [/^ {4}if: .*inputs\.publish && github\.ref == .*\n/m, 'publish'],
    [/^ {4}if: \$\{\{ github\.ref == 'refs\/heads\/main' \}\}\n/m, 'token'],
    [/(?<=inputs\.publish && github\.ref == 'refs\/heads\/)main/, 'publish'],
  ]
  for (const [text, job] of broken) assert.deepEqual(openJobs(workflow.replace(text, (all) => (all === 'main' ? 'claude' : ''))), [job])

  const says = (more) => tokenSays({ isFirst: true, hasToken: true, account: { status: 200, name: 'owner' }, answers: { a: 200, b: 404 }, ...more })
  assert.deepEqual(says({ isFirst: false, hasToken: false }).isWrong, undefined)
  assert.match(says({ hasToken: false }).says, /is missing/)
  assert.match(says({ account: { status: 401 } }).says, /does not accept it/)
  assert.match(says({ account: { status: 403 } }).says, /does not say whose it is \(403\)/)
  assert.ok(says({ hasToken: false }).isWrong && says({ account: { status: 401 } }).isWrong)
  assert.match(says().says, /accepts it as owner.* a yes, b no \(404\)/)
  assert.ok(!says().isOpen && says({ answers: { a: 403 } }).isOpen)
  console.log(`自我檢查：只有 main 發布得出去，而且等每一項檢查；弄壞的 ${broken.length} 種都找到；權杖的 5 種情形都說得對`)
}

const [action, ...files] = process.argv.slice(2)
if (action === '--selftest') selftest()
else if (!Object.hasOwn(actions, action ?? '')) throw new Error(`Use one of: ${Object.keys(actions).join(', ')}`)
else await actions[action](...files)
