#!/usr/bin/env node
import { spawnSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'
import { commands } from './commands.mjs'

const [name, ...rest] = process.argv.slice(2)
if (!Object.hasOwn(commands, name ?? '')) {
  if (name && name !== '--help') console.error(`There is no command ${name}.\n`)
  console.log('npx @qijenchen/app-design-system <command>\n')
  for (const [command, { does }] of Object.entries(commands)) console.log(`  ${command.padEnd(16)} ${does}`)
  process.exit(name && name !== '--help' ? 1 : 0)
}
const { file: path, args = [] } = commands[name]
const file = fileURLToPath(new URL(path, import.meta.url))
const { status, error } = spawnSync(process.execPath, [file, ...args, ...rest], { stdio: 'inherit' })
if (error) throw error
process.exit(status ?? 1)
