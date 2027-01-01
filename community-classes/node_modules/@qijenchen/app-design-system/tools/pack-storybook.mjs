#!/usr/bin/env node
// Packs the finished Storybook into one npm package, for people in a network where only npm packages get in. It has the
// pages, the recorded screens and a small server, and needs no other package: `npm exec <name>` shows it. So does the file
// alone, unpacked, on Windows and on a Mac also without Node.js. A product says: npm run ios:build-storybook -- --package
//
//   node scripts/ios/pack-storybook.mjs [--registry=https://npm.my-company.example --name=@my-company/my-app-storybook] [--version=1.2.3]
//
// Without --registry nobody can publish it, only hand the file over. A Storybook shows what is not public yet, so it says
// itself where it may go, and that is never npmjs.com. Without --version the time says it: 2027.104.905 is 4 January 2027, 9:05.
import { chmodSync, cpSync, existsSync, mkdirSync, rmSync, writeFileSync } from 'node:fs'
import { basename, join, relative } from 'node:path'
import { pathToFileURL } from 'node:url'
import { pack } from './npm-pack.mjs'
import { app, build, root, site } from './project.mjs'

const given = (name) => process.argv.find((one) => one.startsWith(`--${name}=`))?.slice(name.length + 3)
function stop(message) {
  console.error(message)
  process.exit(1)
}

/** What shows it: with Node.js, on Windows, on a Mac. */
const ways = [
  new URL('./serve.mjs', import.meta.url), new URL('./open.cmd', import.meta.url), new URL('./serve.ps1', import.meta.url), new URL('./open.command', import.meta.url),
]

/** What the package is called and where it may go, from the options. Stops when that cannot be. */
export function readOptions() {
  const registry = given('registry')
  const name = given('name') ?? `${app.split('/').filter((part) => part !== 'apps').join('-').toLowerCase()}-storybook`
  const now = new Date()
  const version = given('version') ?? [now.getFullYear(), (now.getMonth() + 1) * 100 + now.getDate(), now.getHours() * 100 + now.getMinutes()].join('.')
  if (!registry) return { name, version }
  if (!URL.canParse(registry) || !/^https?:/.test(registry)) stop(`--registry is an address, such as https://npm.my-company.example, not ${registry}`)
  if (/(^|\.)(npmjs\.(org|com)|yarnpkg\.com)$/.test(new URL(registry).hostname)) stop('That is the public registry, where everybody could read this Storybook. Give the one of your company.')
  // A name without a company can belong to somebody else on npmjs.com, and many registries of a company ask there as well.
  if (!/^@[^/]+\/./.test(name)) stop(`With --registry it needs a name of your company: --name=@my-company/${name}`)
  return { registry, name, version }
}

export function packStorybook({ registry, name, version }) {
  if (!existsSync(join(site, 'index.json'))) stop(`There is no Storybook in ${relative(root, site)} yet.`)
  const target = join(build, 'storybook-package')
  const stage = join(target, 'package')
  rmSync(target, { recursive: true, force: true })
  mkdirSync(stage, { recursive: true })
  cpSync(site, join(stage, 'site'), { recursive: true })
  for (const way of ways) cpSync(way, join(stage, basename(way.pathname)))
  chmodSync(join(stage, 'open.command'), 0o755)
  writeFileSync(join(stage, 'package.json'), JSON.stringify({
    name, version, type: 'module', bin: { [name.split('/').at(-1)]: 'serve.mjs' }, ...(registry ? { publishConfig: { registry } } : { private: true }),
  }, null, 2) + '\n')
  const file = relative(root, pack(stage, target))
  rmSync(stage, { recursive: true, force: true })
  console.log(registry
    ? `To ${registry}:\n  npm publish ${file}\nThen, where that can be reached:\n  npm exec --yes ${name}@${version}`
    : `Where the file is, without any network:\n  tar -xzf ${basename(file)}\n  Windows: open package\\open.cmd    Mac: bash package/open.command    with Node.js: node package/serve.mjs`)
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) packStorybook(readOptions())
