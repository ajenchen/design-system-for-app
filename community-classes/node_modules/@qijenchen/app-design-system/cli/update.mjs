#!/usr/bin/env node
// Run in the folder of a product: npm exec --package=@qijenchen/app-design-system@<version> -- app-design-system-update
// Every app in the product comes along, because they share one package.json.
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { basename, dirname, join } from 'node:path'
import { rules, sectionIn, sectionOf, template } from './app.mjs'
import { chosen, settings } from './apps.mjs'
import { lock, named, own, read, run, usePackage } from './product.mjs'

const { apps } = chosen([])

// What a product has from the template follows the library until the product changes it. The first screen, the README and
// the settings are the product's own from the start. The accent colour is not, because iOS itself draws with it.
const isOurs = /^apps\/starter\/(?:\.storybook\/|Starter\/Assets\.xcassets\/AccentColor\.colorset\/)/
const files = readdirSync(template, { recursive: true, withFileTypes: true })
  .filter((entry) => entry.isFile()).map((entry) => join(entry.parentPath, entry.name).slice(template.length + 1)).filter((file) => isOurs.test(file))
/** The template that the files of an app are from. Who has installed the new version before has the old one no more. */
const templates = {}
function templateBefore(version) {
  const inProduct = join('node_modules', own.name)
  if (!version || read(join(inProduct, 'package.json')).version === version) return join(inProduct, 'template')
  const old = mkdtempSync(join(tmpdir(), 'template-'))
  run('.', ['npm', 'pack', `${own.name}@${version}`, '--pack-destination', old], 'ignore')
  run(old, ['tar', '-xzf', readdirSync(old)[0]])
  return join(old, 'package/template')
}
const contents = (path) => (existsSync(path) ? readFileSync(path, 'utf8') : undefined)

const changed = []
const kept = []
for (const app of apps) {
  const before = read(join(app, settings))
  const installed = templates[before.version] ??= templateBefore(before.version)
  const module = basename(readdirSync(app).find((name) => name.endsWith('.xcodeproj')), '.xcodeproj')
  // Nothing that an update writes has the name of the app in it, only its folder and its module.
  const inProduct = (text) => named(text, { name: basename(app), module, app })
  for (const file of files) {
    const next = inProduct(contents(join(template, file)))
    const old = contents(join(installed, file))
    const path = inProduct(file)
    const current = contents(path)
    if (current === next) continue
    // The version that is installed until now tells whether the product changed the file.
    if (old === undefined ? current === undefined : current === inProduct(old)) {
      mkdirSync(dirname(path), { recursive: true })
      writeFileSync(path, next)
      changed.push(path)
    } else if (old === undefined || inProduct(old) !== next) {
      kept.push(`${path}\n    compare with ${join(installed, file)}`)
    }
  }
  writeFileSync(join(app, settings), JSON.stringify({ ...before, version: own.version }, null, 2) + '\n')
}

// The rules stand in a file of the product, between two marks, once for all apps.
const written = contents(rules) ?? ''
const section = sectionIn(written)
const next = sectionOf()
const before = Object.values(templates).map((installed) => sectionOf(installed))
if (section !== next && before.includes(section)) {
  writeFileSync(rules, written.replace(section, () => next))
  changed.push(rules)
} else if (section !== next && !before.includes(next)) {
  kept.push(`${rules}\n    compare with ${join(template, rules)}`)
}

const { manifest, raised } = usePackage(read('package.json'), existsSync('package-lock.json') ? read('package-lock.json').packages : undefined)
writeFileSync('package.json', JSON.stringify(manifest, null, 2) + '\n')
run('.', lock)
const list = (title, lines) => lines.length && console.log(`\n${title}\n${lines.map((line) => `  ${line}`).join('\n')}`)
list('Brought to the new version:', changed)
list('Raised in overrides of package.json, because the older version has a known vulnerability:', raised)
list('Not touched, because this product has its own version, but the template has something new:', kept)
console.log(`\nThis product now uses ${own.name} ${own.version}. Run npm run setup:all, then build the app.`)
