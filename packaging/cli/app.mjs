// The iOS app that `init` and `add` put into a repository of the design system. Everything is worked out first, and nothing
// is written while something is in the way.
import { cpSync, existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, relative } from 'node:path'
import { appsIn, settings } from './apps.mjs'
import { designSystem, named, newer, own, ownScripts, packageRoot, read, stop, usePackage } from './product.mjs'

export const template = join(packageRoot, 'template')

// A module with the name of one of Apple's hides that one, and the app does not compile.
const taken = [
  'App', 'Template', 'Swift', 'AppDesignSystem', 'SpecRecorder', 'Accessibility', 'Accounts', 'Charts', 'Cinematic',
  'Combine', 'Compression', 'Contacts', 'Darwin', 'Dispatch', 'Distributed', 'Foundation', 'Intents', 'Matter', 'Messages',
  'Metal', 'Network', 'Observation', 'Photos', 'Security', 'Social', 'Spatial', 'Speech', 'Symbols', 'Synchronization',
  'System', 'Testing', 'Translation', 'Vision',
]

/** The Xcode target of the app, which is also the name of its Swift module: `garden-club` is `GardenClub`. */
export function moduleOf(name) {
  if (!/^[a-z][a-z0-9-]*$/.test(name)) stop(`The app needs a name of small letters, digits and hyphens, not ${name}.`)
  const module = name.split('-').filter(Boolean).map((word) => word[0].toUpperCase() + word.slice(1)).join('')
  if (taken.includes(module) || /(Kit|UI)$|^Core[A-Z]/.test(module)) stop(`${name} is also the name of something in iOS or here. Choose another one.`)
  return module
}

// ── The rules, in a file that belongs to the product ──────────────────────────────────────────────────────────────────

export const rules = 'governance/overlay.md'
const marks = [
  `<!-- ${own.name}: from here to the end mark, \`app-design-system-update\` writes. Rules of the product stand outside. -->`,
  `<!-- ${own.name}: end -->`,
]

/** The section for the apps as this version of the package, or the one in `from`, writes it. */
export const sectionOf = (from = template) => `${marks[0]}\n\n${readFileSync(join(from, rules), 'utf8').trim()}\n\n${marks[1]}`

/** What stands between the marks, with them. */
export function sectionIn(text) {
  const [start, end] = marks.map((mark) => text.indexOf(mark))
  return start >= 0 && end > start ? text.slice(start, end + marks[1].length) : undefined
}

// ── What the repository can choose ────────────────────────────────────────────────────────────────────────────────────

export const options = {
  '--in': { takes: 'apps/my-product/app', does: 'the folder of the app, to have it beside the web app of the same product. Without it, apps/my-app' },
  '--package-name': { takes: '@product/my-app', does: 'the name in the package.json of the app' },
  '--stories': { takes: 'Apps/my-app/{product}/{flow}', does: 'the title of a flow in Storybook, for a repository with a fixed list of sections' },
  '--components': { takes: 'Apps/my-app/元件/{group}/{component}', does: 'the title of a page about a component of the design system in Storybook' },
  '--yes': { does: 'writes what is listed' },
  '--setup': { does: 'also installs and checks' },
}

/** Reads `--name value` and `--name=value`, and stops at anything that is not in `known`. */
export function readOptions(args, known) {
  const given = {}
  for (let index = 0; index < args.length; index += 1) {
    const [option, ...rest] = args[index].split('=')
    if (!known.includes(option)) stop(`What is ${args[index]}?`)
    given[option] = options[option]?.takes ? (rest.length ? rest.join('=') : args[index += 1]) : true
    if (!given[option]) stop(`${option} needs a value, such as ${options[option].takes}`)
  }
  return given
}

// ── What changes ──────────────────────────────────────────────────────────────────────────────────────────────────────

// npm leaves files with this name out of a package, so its lines are here.
const ignored = (app) => ['xcuserdata/', '/build/', `${app}/build/`, `${app}/.storybook/ui-flow/`, `${app}/.storybook/flows/`]

/** What makes `npm run build`, and with it verify:consumer, check the apps of a product. */
const checked = 'app-design-system check'

/**
 * What the app `name` in the repository `folder` needs: `files` that are new, `changes` of files that are there, each with
 * its new text and what is said about it, and `problems` that somebody has to solve before.
 */
export function planApp(folder, name, given = {}) {
  const module = moduleOf(name)
  const app = given['--in'] ?? `apps/${name}`
  const names = { name, module, app }
  const inFolder = (path) => join(folder, path)
  const contents = (path) => (existsSync(inFolder(path)) ? readFileSync(inFolder(path), 'utf8') : undefined)
  const problems = []
  const manifest = contents('package.json') && read(inFolder('package.json'))
  const wanted = designSystem()
  const current = manifest?.dependencies?.['@qijenchen/design-system']
  if (!current || !existsSync(inFolder('governance/lock.json'))) {
    return { problems: ['This is not the main folder of a product of the design system. A new product: npx @qijenchen/app-design-system init my-app'] }
  }
  if (!/^\d+\.\d+\.\d+(-[\w.]+)?$/.test(current) || newer(wanted, current)) {
    problems.push(`The design system here is ${current}, and the app needs ${wanted} or newer. First upgrade it, as docs/04-ds-upgrade.md says: npm run sync-all -- --apply --to ${wanted}`)
  }

  // Only the folders right in apps/ are packages of their own, so an app beside a web app uses the package.json of both.
  const manifestOfProduct = `${app.split('/').slice(0, 2).join('/')}/package.json`
  const isBeside = app.split('/').length === 3
  if (!/^apps(\/[a-z0-9][a-z0-9._-]*){1,2}$/.test(app)) problems.push(`--in is apps/<product>/<folder> or apps/<folder>, in small letters, not ${app}.`)
  else if (isBeside && !contents(manifestOfProduct)) problems.push(`${manifestOfProduct} is not there. An app beside a web app uses the package.json of their product.`)
  const same = appsIn(folder).find((other) => existsSync(join(other, `${module}.xcodeproj`)))
  if (same && relative(folder, same) !== app) problems.push(`${name} is also the name of ${relative(folder, same)}, and one phone takes only one app of a name. Choose another one.`)
  if (isBeside && given['--package-name']) problems.push(`--package-name is for an app with a package.json of its own. ${app} uses ${manifestOfProduct}.`)

  const files = readdirSync(template, { recursive: true, withFileTypes: true }).filter((entry) => entry.isFile())
    .map((entry) => join(entry.parentPath, entry.name).slice(template.length + 1))
    .filter((file) => file !== 'README.md' && file !== rules && !(isBeside && file === 'apps/starter/package.json'))
    .map((from) => ({ from: join(template, from), path: named(from, names) }))
  const packageName = given['--package-name'] ?? `@product/${name}`
  const stories = given['--stories'] ?? `Apps/${name}/{product}/{flow}`
  if (!/^(@[a-z0-9~-][\w.~-]*\/)?[a-z0-9~-][\w.~-]*$/.test(packageName)) problems.push(`npm does not take ${packageName} as the name of a package.`)
  if (!stories.includes('{flow}')) problems.push(`Each flow has a page of its own, so --stories needs {flow}: ${stories}/{flow}`)
  const pages = given['--components'] ?? `Apps/${name}/元件/{group}/{component}`
  if (!pages.includes('{component}')) problems.push(`Each component has a page of its own, so --components needs {component}: ${pages}/{component}`)
  const chosen = { [`${app}/package.json`]: { name: packageName }, [`${app}/${settings}`]: { version: own.version, storyTitle: stories, componentTitle: pages } }
  for (const { path } of files) {
    if (existsSync(inFolder(path))) problems.push(`${path} is there already, and the app needs a file with this name.`)
  }

  const changes = []
  const change = (path, text, says) => text !== contents(path) && changes.push({ path, text, says })
  const scripts = Object.entries(ownScripts).filter(([script, command]) => ![undefined, command].includes(manifest.scripts?.[script]))
  for (const [script] of scripts) problems.push(`package.json has a script ${script} of its own, and the app needs this name.`)
  const next = usePackage(manifest, contents('package-lock.json') && read(inFolder('package-lock.json')).packages)
  change('package.json', JSON.stringify(next.manifest, null, 2) + '\n', [
    `${own.name} ${own.version}, with its pictures for Storybook`, `the scripts ${Object.keys(ownScripts).join(', ')}`,
    ...(next.raised.length ? [`overrides, because the older version has a known vulnerability: ${next.raised.join(', ')}`] : []),
  ])

  if (isBeside && contents(manifestOfProduct)) {
    const product = read(inFolder(manifestOfProduct))
    const build = product.scripts?.build
    const scripts = { ...product.scripts, build: build ? `${build} && ${checked}` : checked }
    if (!build?.includes(checked)) change(manifestOfProduct, JSON.stringify({ ...product, scripts }, null, 2) + '\n', ['build checks the app too, so verify:consumer does'])
  }

  const text = contents(rules)
  // One section is for all apps.
  if (!text?.includes(marks[0])) change(rules, `${(text ?? '# 這個產品的規則').trimEnd()}\n\n${sectionOf()}\n`, [`one section at the end, between two marks: ${text ? 'nothing of yours changes' : 'the file is new'}`])

  const ignore = contents('.gitignore') ?? ''
  const lines = ignored(app).filter((line) => !ignore.split('\n').includes(line))
  if (lines.length) change('.gitignore', `${ignore.trimEnd()}\n\n# ${app}: what Xcode builds, the recorded screens and the stories that show them\n${lines.join('\n')}\n`, [lines.join(' ')])
  const owners = ['.github/CODEOWNERS', 'CODEOWNERS', 'docs/CODEOWNERS'].find((path) => existsSync(inFolder(path)))
  return { names, app, module, files, changes, problems, raised: next.raised, chosen, packageName: isBeside ? undefined : packageName, stories, pages, owners }
}

export function writeApp(folder, { names, files, changes, chosen }) {
  for (const { from, path } of files) {
    const to = join(folder, path)
    mkdirSync(dirname(to), { recursive: true })
    const text = readFileSync(from, 'utf8')
    const own = chosen[path] ? JSON.stringify({ ...JSON.parse(named(text, names)), ...chosen[path] }, null, 2) + '\n' : named(text, names)
    // A picture is not text, so only what changes is written as text.
    if (own === text) cpSync(from, to)
    else writeFileSync(to, own)
  }
  for (const { path, text } of changes) writeFileSync(join(folder, path), text)
}
