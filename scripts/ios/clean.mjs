#!/usr/bin/env node
// Everything that keeps the repository small and in one piece, in one command. A part is a file with `check()`, which gives
// back lists of what is wrong by their titles, and `selftest()`, which writes each fault once on purpose and fails unless it
// is found. `notes()` is what somebody should look at, and never red. A new kind of tidying is a new part, not a new
// command.
//
//   npm run ios:clean
//   npm run ios:clean -- --release      also what has to be done before a release
//   npm run ios:clean -- --selftest
//   npm run ios:clean -- leftovers      only this part
import * as account from './account.mjs'
import * as leftovers from './leftovers.mjs'
import * as oneHome from './one-home.mjs'
import * as origins from './origins.mjs'
import * as reading from './reading.mjs'
import * as ruleText from './rule-text.mjs'

const all = { 'one-home': oneHome, 'rule-text': ruleText, leftovers, origins, account, reading }
const wanted = process.argv.slice(2).filter((one) => !one.startsWith('--'))
const parts = (wanted.length > 0 ? wanted : Object.keys(all)).map((name) => all[name])

const isRelease = process.argv.includes('--release')
const show = (title, list, what) => console.log(`\n${title}：${list.length} ${what}\n${list.map((one) => `  ${one}`).join('\n')}`)

if (process.argv.includes('--selftest')) for (const { selftest } of parts) console.log(selftest())
else {
  const found = parts.flatMap(({ check }) => Object.entries(check({ isRelease }))).filter(([, list]) => list.length > 0)
  for (const [title, list] of parts.flatMap(({ notes }) => Object.entries(notes?.({ isRelease }) ?? {}))) if (list.length > 0) show(`看一看：${title}`, list, '項')
  for (const [title, list] of found) show(title, list, '處')
  console.log(found.length > 0 ? `\n${found.length} 種要修` : '\n沒有要修的')
  process.exitCode = found.length > 0 ? 1 : 0
}
