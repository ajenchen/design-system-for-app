#!/usr/bin/env node
// Runs a command of the package. What is about an app runs in the folder of each app, one after the other, or with
// --app <folder> only there. An app that has a fault does not keep the next one from being looked at.
import { spawnSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'
import { chosen, sayWhich, whichOf } from './apps.mjs'
import { commands } from './commands.mjs'
import { stop } from './product.mjs'

const [name, ...given] = process.argv.slice(2)
if (!Object.hasOwn(commands, name ?? '')) {
  if (name && name !== '--help') console.error(`There is no command ${name}.\n`)
  console.log('npx @qijenchen/app-design-system <command>\n')
  for (const [command, { does }] of Object.entries(commands)) console.log(`  ${command.padEnd(16)} ${does}`)
  process.exit(name && name !== '--help' ? 1 : 0)
}
// Whoever has no Mac records on another one.
const isAway = name === 'record' && process.platform !== 'darwin' && !given.includes('--list')
if (isAway) given.push('--send')
const { file, isOfAll } = commands[isAway ? 'handoff' : name]
const { apps, rest } = isOfAll ? { apps: ['.'], rest: given } : chosen(given)
// A flow, a part, the name of a package and an address belong to one app. So does a Storybook that stays open.
const isOfOne = rest.some((one) => /^--(?:only|read|name|at)\b/.test(one)) || (name === 'storybook' && !rest.includes('--build'))
if (isOfOne && apps.length > 1) stop(whichOf(apps))

for (const app of apps) {
  sayWhich(app, apps)
  const { status, error } = spawnSync(process.execPath, [fileURLToPath(new URL(file, import.meta.url)), ...rest], { cwd: app, stdio: 'inherit' })
  if (error) throw error
  process.exitCode ||= status ?? 1
}
