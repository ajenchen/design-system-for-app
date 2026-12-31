#!/usr/bin/env node
// Makes a new product: the product repository of the design system, in the version this package was made with, plus an
// iOS app in apps/<name>. Nothing here goes past npm, so it works with a company mirror as well, and writes down which one.
import { readFileSync, writeFileSync } from 'node:fs'
import { basename, join, resolve } from 'node:path'
import { moduleOf, planApp, readOptions, template, writeApp } from './app.mjs'
import { lock, named, own, packageRoot, read, run, stop } from './product.mjs'
import { registryHere, writeRegistry } from './registry.mjs'

const [target, ...rest] = process.argv.slice(2)
if (!target || target.startsWith('-')) stop('Usage: npx @qijenchen/app-design-system init my-app [--closed-network] [--setup]')
const given = readOptions(rest, ['--closed-network', '--setup'])

const folder = resolve(target)
const name = basename(folder)
const module = moduleOf(name)

const { config, question } = registryHere({ isClosed: given['--closed-network'], isSetUp: given['--setup'] })
const designSystem = own.peerDependencies['@qijenchen/design-system']
// It prints next steps for a web product. The steps for an app are at the end of this file.
run(process.cwd(), ['npm', 'exec', '--yes', `--package=@qijenchen/design-system@${designSystem}`, '--', 'qijenchen-ds-init', target], 'ignore')

const plan = planApp(folder, name, given)
if (plan.problems.length) stop(plan.problems.join('\n'))
writeApp(folder, plan)
if (config) writeRegistry(folder, config)
// What the app is comes first, the text of the design system stays below it.
const readme = join(folder, 'README.md')
writeFileSync(readme, named(readFileSync(join(template, 'README.md'), 'utf8'), name, module) + readFileSync(readme, 'utf8'))
if (plan.raised.length) {
  // The lines for package-lock.json were worked out when this package was made, so every new product gets the same versions.
  const path = join(folder, 'package-lock.json')
  const locked = read(path)
  for (const [place, entry] of Object.entries(read(join(packageRoot, 'security-pins.json')).lock)) {
    if (entry) locked.packages[place] = entry
    else delete locked.packages[place]
  }
  writeFileSync(path, JSON.stringify(locked, null, 2) + '\n')
}

const steps = [
  ['git', 'init'],
  lock,
  ['npm', 'run', 'setup:all'],
]
if (given['--setup']) for (const step of steps) run(folder, step)
console.log(`
The iOS app is in ${target}/apps/${name}. Next:

  cd ${target}${given['--setup'] ? '' : steps.map((step) => `\n  ${step.join(' ')}`).join('')}
  open apps/${name}/${module}.xcodeproj

${question ? `${question}\n\n` : ''}Open ${target} itself in your AI agent, so that it reads the rules. governance/overlay.md says how to work on the app.`)
