#!/usr/bin/env node
// Makes the npm packages: collects the files in build/npm/package and packs them into build/npm/*.tgz, and the pictures of
// the components beside it (pack-pictures.mjs), when there are converted recordings. A release needs both, with everything
// in them: --complete.
//
// The version is in packaging/package.json and nowhere else. Every list here is read from the sources: the Swift files and
// the specs from git, the tools from the commands of the package, the version of the design system from package.json.
import { execFileSync } from 'node:child_process'
import { cpSync, mkdirSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { basename, dirname, join, relative } from 'node:path'
import { commands } from '../../packaging/cli/commands.mjs'
import { lock, picturesOf, raisePins } from '../../packaging/cli/product.mjs'
import { components, groups } from './definitions.mjs'
import { pack } from './npm-pack.mjs'
import { withoutSource } from './origins.mjs'
import { hasRecordings, packPictures } from './pack-pictures.mjs'
import { filesOfGit as files, root, specs } from './project.mjs'
import { reasons } from './swift-rules.mjs'

const target = join(root, 'build/npm')
const stage = join(target, 'package')
const read = (path) => readFileSync(join(root, path), 'utf8')
const put = (path, text) => {
  mkdirSync(dirname(join(stage, path)), { recursive: true })
  writeFileSync(join(stage, path), text)
}

const unknown = withoutSource()
if (unknown.length) throw Error(unknown.join('\n'))

rmSync(target, { recursive: true, force: true })

for (const file of files('Package.swift', 'LICENSE', 'Sources')) {
  // What is compared with the recordings of iOS in this repository is of no use without them.
  if (!/\.(?:measures|pairs)\.json$/.test(file)) cpSync(join(root, file), join(stage, file))
}
for (const file of files('packaging')) cpSync(join(root, file), join(stage, relative('packaging', file)))

// A new app starts with the Xcode project of the catalog, under its own name and without what the catalog asks people for.
for (const file of files('Catalog/Catalog.xcodeproj')) {
  const inApp = file.replace(/^Catalog\//, '').replaceAll('Catalog', 'Starter')
  put(join('template/apps/starter', inApp), read(file)
    .replace(/^.*INFOPLIST_KEY_NS\w+UsageDescription.*\n/gm, '')
    .replaceAll('dev.example.catalog', 'dev.example.starter')
    .replaceAll('Catalog', 'Starter')
    .replaceAll('"元件庫"', '"Starter"')
    .replaceAll('XCLocalSwiftPackageReference ".."', 'XCLocalSwiftPackageReference "app-design-system"')
    .replace('relativePath = ..;', 'relativePath = "../../node_modules/@qijenchen/app-design-system";'))
}

// Node and Vite do not read TypeScript inside node_modules.
const helpers = 'apps/template/src/ios'
execFileSync(process.execPath, [
  join(root, 'node_modules/typescript/bin/tsc'), ...['stories.tsx', 'graph.ts', 'pages/component.tsx'].map((file) => join(helpers, file)),
  '--outDir', join(stage, 'storybook'), '--rootDir', helpers, '--declaration', '--rewriteRelativeImportExtensions',
  '--target', 'es2022', '--module', 'esnext', '--moduleResolution', 'bundler', '--jsx', 'react-jsx', '--strict',
  '--skipLibCheck',
], { cwd: root, stdio: 'inherit' })
// In a product the pages about the components read the package with the pictures, and not the files of this repository.
cpSync(join(root, 'packaging/storybook/pages/library.js'), join(stage, 'storybook/pages/library.js'))

const tools = new Set()
const besides = files('scripts/ios').map((path) => relative('scripts/ios', path))
function addTool(file) {
  if (tools.has(file)) return
  tools.add(file)
  const text = read(join('scripts/ios', file)).replaceAll(`../../${helpers}/graph.ts`, '../storybook/graph.js')
  put(join('tools', file), text)
  // A shell script names the files that it uses: "$(dirname "$0")/hinge.m".
  if (file.endsWith('.sh')) for (const name of besides) if (text.includes(`/${name}`)) addTool(name)
  for (const [, name] of text.matchAll(/new URL\('\.\/([\w-]+\.\w+)'/g)) addTool(name)
  for (const [, from] of text.matchAll(/\bfrom '(\.[^']+)'/g)) {
    if (from.startsWith('./')) addTool(from.slice(2))
    else if (from !== '../storybook/graph.js') throw new Error(`${file} imports ${from}, which is not in the package.`)
  }
}
for (const { file } of Object.values(commands)) if (file.startsWith('../tools/')) addTool(basename(file))
// The colours have been compared with the design system that is installed here, so a new product gets that one.
const colors = 'tools/web-colors.json'
put(colors, readFileSync(join(stage, colors), 'utf8').replace(/(?<="version": ")[^"]+/, JSON.parse(read('package.json')).dependencies['@qijenchen/design-system']))

const manifest = JSON.parse(read('packaging/package.json'))
put('README.md', `# ${manifest.name}\n\n給 iPhone、iPad、iPhone Duo 用的 SwiftUI 元件。\n\n${read('docs/ios-use.md')}`)
const own = JSON.parse(read('package.json'))
// An app that only uses the components installs nothing else. A product made with `init` has all of these, and raises the
// design system when it wants: with a version here, `npm ci` stops as soon as it has another one. `add` says when it is too old.
const fromWeb = ['@qijenchen/design-system', '@qijenchen/storybook-config']
const used = [...fromWeb, 'playwright', 'react', 'storybook']
manifest.peerDependencies = Object.fromEntries(used.map((name) => [name, '*']))
manifest.peerDependenciesMeta = Object.fromEntries(used.map((name) => [name, { optional: true }]))
put('package.json', JSON.stringify(manifest, null, 2) + '\n')

// The security pins of a new product are those of this repository: repair them in package.json and products get them too.
// The lock changes only while the template of the design system still has something older.
const pins = { overrides: own.overrides ?? {}, lock: {} }
const product = join(target, 'security-pins')
execFileSync(process.execPath, [join(root, 'node_modules/@qijenchen/design-system/cli-init.mjs'), product], { stdio: 'ignore' })
const productManifest = JSON.parse(readFileSync(join(product, 'package.json'), 'utf8'))
const raised = raisePins(productManifest, pins.overrides, JSON.parse(readFileSync(join(product, 'package-lock.json'), 'utf8')).packages)
if (raised.length) {
  const locked = () => {
    execFileSync(lock[0], lock.slice(1), { cwd: product, stdio: ['ignore', 'ignore', 'inherit'] })
    return JSON.parse(readFileSync(join(product, 'package-lock.json'), 'utf8')).packages
  }
  const before = locked()
  writeFileSync(join(product, 'package.json'), JSON.stringify(productManifest, null, 2) + '\n')
  const after = locked()
  for (const place of new Set([...Object.keys(before), ...Object.keys(after)])) {
    if (place && JSON.stringify(before[place]) !== JSON.stringify(after[place])) pins.lock[place] = after[place] ?? null
  }
  console.log(`Newer than in the template of the design system: ${raised.join(', ')}`)
}
put('security-pins.json', JSON.stringify(pins, null, 2) + '\n')

// Everything that a new product installs, for a network without a mirror that asks npm itself. npm run setup:all has a lock
// of its own, for the command line tools of the design system.
const registry = 'https://registry.npmjs.org'
const locks = ['package-lock.json', ...readdirSync(join(product, 'governance')).filter((file) => file.endsWith('package-lock.json')).map((file) => `governance/${file}`)]
  .flatMap((file) => Object.values({ ...JSON.parse(readFileSync(join(product, file), 'utf8')).packages, ...(file === 'package-lock.json' ? pins.lock : {}) }))
const fileOf = (name, version) => `${registry}/${name}/-/${name.split('/').at(-1)}-${version}.tgz`
put('npm-files.txt', [...new Set([
  fileOf(manifest.name, manifest.version), fileOf(picturesOf(manifest.name), manifest.version), ...fromWeb.map((name) => fileOf(name, own.dependencies[name])),
  ...locks.flatMap((entry) => (entry?.resolved?.startsWith(`${registry}/`) ? [entry.resolved] : [])),
])].sort().join('\n') + '\n')
rmSync(product, { recursive: true, force: true })

const summaryOf = (file) => {
  const [, name, summary] = /^# (.+)\n+(.+)/.exec(read(file)) ?? []
  if (!name) throw new Error(`${file} has to start with a title and one paragraph that says what it is.`)
  return `- [${name}](${file}): ${summary.split('。')[0]}。`
}
const specFiles = files(specs).filter((file) => file.endsWith('.spec.md'))
const groupOf = (file) => components.find(({ component }) => component === basename(file, '.spec.md'))?.group
const ungrouped = specFiles.filter((file) => !groups.includes(groupOf(file)))
if (ungrouped.length) throw new Error(`No group in the catalog has these: ${ungrouped.join(', ')}`)
const index = groups.map((group) =>
  `## ${group}\n\n${specFiles.filter((file) => groupOf(file) === group).map(summaryOf).join('\n')}`)
put('llms.txt', `# ${manifest.name} ${manifest.version}

> iPhone、iPad、iPhone Duo（iOS 26 以上）的 SwiftUI 元件。先讀第一組「${groups[0]}」的每一份，再讀要用的元件的規格；「${reasons.join('」「')}」是依據，改元件時才讀，規則後面的「實測」「測試」「模擬器的畫面」也是。

做 iOS app、改畫面，或要流程圖、原型、交付，先讀[做 iOS app 的步驟](skills/ios-app/SKILL.md)，新的和從網頁來的都一樣。只裝元件的 Xcode 專案也照它，但那裡沒有 \`governance/overlay.md\` 和 \`npm run ios:…\`：規則看下面的「做產品的規則」，\`plan.md\` 放在 app 的資料夾，第 6 步用模擬器看，第 7 步的五題照問、不用記。流程圖用 Mermaid 寫在 \`plan.md\` 旁邊的 \`flows.md\`，交付也是這兩個檔案，每個畫面附模擬器的截圖。

app 要用 Swift 6，或打開 Forward Trailing Closures；不然尾隨的 \`{ … }\` 會放到別的位置，見 README.md。

- [怎麼安裝、怎麼開新產品](README.md)
- [做產品的規則](template/governance/overlay.md)
- [顏色](Sources/AppDesignSystem/Colors/ColorToken.swift)

${index.join('\n\n')}
`)

pack(stage, target)

const needsAll = process.argv.includes('--complete')
if (!hasRecordings()) {
  const says = 'The package with the pictures of the components needs the converted recordings: npm run ios:recordings, npm run ios:convert'
  if (needsAll) throw Error(says)
  console.log(says)
} else {
  const pictures = join(target, 'pictures')
  const missing = await packPictures(pictures, manifest, specFiles)
  if (missing.length) {
    const says = `Not recorded yet, so not in the package with the pictures: ${missing.length}, such as ${missing.slice(0, 5).join(', ')}`
    if (needsAll) throw Error(says)
    console.log(says)
  }
  pack(pictures, target)
}
