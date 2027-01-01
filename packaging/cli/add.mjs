#!/usr/bin/env node
// Puts an iOS app into a product of the design system that exists, such as one with web apps or with an iOS app already. It
// says what it will write, and writes it only with --yes. The other apps and the rules of the product stay as they are.
import { spawnSync } from 'node:child_process'
import { existsSync } from 'node:fs'
import { basename, join } from 'node:path'
import { options, planApp, readOptions, writeApp } from './app.mjs'
import { settings } from './apps.mjs'
import { lock, run, stop } from './product.mjs'

const [name, ...rest] = process.argv.slice(2)
if (!name || name.startsWith('-')) {
  stop(`Usage, in the main folder of the product: app-design-system add my-app

${Object.entries(options).map(([option, { takes, does }]) => `  ${option}${takes ? ` ${takes}` : ''}\n      ${does}`).join('\n')}`)
}
const given = readOptions(rest, Object.keys(options))

const folder = process.cwd()
const plan = planApp(folder, name, given)
const { stdout: open, status } = spawnSync('git', ['status', '--porcelain'], { cwd: folder, encoding: 'utf8' })
if (status !== 0) plan.problems.push('This folder is not in git. Commit it first, so that you see what changes and can take it back.')
else if (open) plan.problems.push('Some changes are not committed. Commit them first, so that you see what changes and can take it back.')
if (plan.problems.length) stop(`Nothing was written. This is in the way:\n${plan.problems.map((problem) => `\n- ${problem}`).join('')}`)

const list = (lines) => lines.map((line) => `  ${line}`).join('\n')
console.log(`New:\n${list(plan.files.map(({ path }) => path).sort())}\n`)
console.log(`Changed:\n${list(plan.changes.flatMap(({ path, says }) => [path, ...says.map((line) => `  ${line}`)]))}\n`)
console.log(`Names that this repository can choose:${plan.packageName ? `\n  --package-name ${plan.packageName}` : ''}
  --stories '${plan.stories}'
  --components '${plan.pages}'
`)
if (plan.owners) console.log(`${plan.owners} says who looks at which folder. Add a line for the app, with the right owner: /${plan.app}/ @…\n`)
console.log(`${plan.app} is an iOS app. A check of your own that takes everything in apps/ for a web app has to leave it out: the folders with ${settings}.\n`)
if (!given['--yes']) {
  console.log(`Nothing is written yet. To do it, run the same command with --yes.`)
  process.exit()
}

writeApp(folder, plan)
// The steps begin with plan.md. With one, the check wants its screens instead of the sample, and they are still to be made.
const isPlanned = existsSync(join(folder, plan.app, 'plan.md'))
const steps = [lock, ['npm', 'run', 'setup:all'], ...(isPlanned ? [] : [['npm', 'run', 'verify:consumer']])]
if (given['--setup']) for (const step of steps) run(folder, step)
console.log(`The iOS app is in ${basename(folder)}/${plan.app}. Next:
${given['--setup'] ? '' : steps.map((step) => `\n  ${step.join(' ')}`).join('')}
  open ${plan.app}/${plan.module}.xcodeproj

${plan.app}/README.md says how to run, record and look at it, and governance/overlay.md which rules count in which folder.${isPlanned ? '\nplan.md is there already, so npm run verify:consumer passes when its screens are there and the sample is gone: WorkshopRegistration/.' : ''}`)
