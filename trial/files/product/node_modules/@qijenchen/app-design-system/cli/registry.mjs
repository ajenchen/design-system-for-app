// Where a new product gets its packages from. npm reads ~/.npmrc, and the checks of the design system read
// governance/npm-registry.json, so that nobody's own settings decide what is installed. In a company network both have to
// say the same before the first npm run setup:all.
import { spawnSync } from 'node:child_process'
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { stop } from './product.mjs'

const official = 'https://registry.npmjs.org/'
const file = 'governance/npm-registry.json'
const npm = (...args) => spawnSync('npm', args, { encoding: 'utf8' })

/** How ~/.npmrc signs in at this registry. The token itself goes nowhere. */
function authIn(npmrc, registry) {
  const start = registry.replace(/^https?:/, '')
  const line = npmrc.split('\n').map((one) => one.trim()).find((one) => one.startsWith(`${start}:_auth`))
  if (!line) return {}
  const variable = /=\s*"?\$\{([A-Z][A-Z0-9_]*)\}"?$/.exec(line)?.[1]
  return { auth: variable ? { kind: 'environment-variable', name: variable } : { kind: 'user-npmrc' } }
}

/** What the file has to say in this network, or nothing when npm gets its packages from npm itself. */
export function registryHere({ isClosed, isSetUp }) {
  const registry = npm('config', 'get', 'registry').stdout.trim().replace(/\/*$/, '/')
  if (registry === official && !isClosed) return {}
  // Checks are never left out by themselves: somebody has to say that this network is closed.
  const isUnclear = registry !== official && !isClosed && npm('ping', `--registry=${official}`, '--fetch-retries=0', '--fetch-timeout=10000').status !== 0
  const unclear = isUnclear && `${official} cannot be reached from here. If that is how this network is, `
  const then = 'npm run setup:all then leaves out the checks that\nneed the internet, and says each time which ones.'
  if (isUnclear && isSetUp) stop(`Nothing was written. ${unclear}run the same command with\n--closed-network. ${then}`)
  const npmrc = npm('config', 'get', 'userconfig').stdout.trim()
  return {
    config: { schemaVersion: 1, registry, ...(existsSync(npmrc) && registry !== official ? authIn(readFileSync(npmrc, 'utf8'), registry) : {}), ...(isClosed && { closedNetwork: true }) },
    question: isUnclear && `${unclear}first write\n"closedNetwork": true into ${file}. ${then}`,
  }
}

export function writeRegistry(folder, config) {
  mkdirSync(dirname(join(folder, file)), { recursive: true })
  writeFileSync(join(folder, file), JSON.stringify(config, null, 2) + '\n')
  const auth = { 'user-npmrc': 'It signs in with the line in your ~/.npmrc.', 'environment-variable': `It signs in with the variable ${config.auth?.name}.` }[config.auth?.kind]
  console.log(`${file} says where the packages come from: ${config.registry}${auth ? ` ${auth} No token is in the repository.` : ''}`)
}
