// What a product has as a copy, and where the two are not the same any more. All of it is here on the disk, so the check of
// the app says it at once: no command of its own, no Mac and no network, and not a word while everything is the same.
import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { dirname, join, relative } from 'node:path'
import { definitions, readJson, root, settings } from './project.mjs'
import { differences, readWeb } from './web-colors.mjs'

const own = '@qijenchen/app-design-system'
const inPackage = (path) => join(root, 'node_modules', own, path)
const versionOf = (name) => {
  const file = join(root, 'node_modules', name, 'package.json')
  return existsSync(file) ? readJson(file).version : undefined
}
const isNewer = (one, other) => one.localeCompare(other, 'en', { numeric: true }) > 0

/** `update` brings the files of the template and the pictures with the package. Who raises only one of them has old rules, scripts and settings. */
export function notOfOneVersion() {
  const version = versionOf(own)
  const pictures = versionOf(`${own}-pictures`) ?? version
  const others = [
    ...(settings.version === version ? [] : [`範本來的檔案是 ${settings.version ?? '更早'} 的`]),
    ...(pictures === version ? [] : [`圖片套件是 ${pictures}`]),
  ]
  const update = `npm exec --package=${own}@${isNewer(pictures, version) ? pictures : version} -- app-design-system-update`
  return { title: '版本不一樣', lines: others.length > 0 ? [`元件庫是 ${version}，${others.join('，')}。跑 ${update}`] : [] }
}

// ── The colours of the web ────────────────────────────────────────────────────────────────────────────────────────────

/** The colours and the names of the hues, as the design system had them when the package was made. */
const taken = readJson(new URL('./web-colors.json', import.meta.url))
const version = versionOf('@qijenchen/design-system')
/** Nothing to compare without a design system, and with the same one. */
const web = version && version !== taken.version ? await readWeb(join(root, 'node_modules/@qijenchen/design-system')).catch(() => 'unknown') : undefined

/** An app may have an accent of its own, and then the one of the web says nothing about it. */
function colors() {
  const accent = 'Assets.xcassets/AccentColor.colorset/Contents.json'
  const [theirs, ours] = [join(definitions, accent), inPackage(`template/apps/starter/Starter/${accent}`)].map((file) => existsSync(file) && readFileSync(file, 'utf8'))
  const { AccentColor, ...others } = taken.colors
  return theirs === ours ? taken.colors : others
}

/** The library can only follow the web, so this is said and stops nobody. */
export function changedOnTheWeb() {
  if (web === 'unknown') return { title: '沒有比對網頁的顏色', lines: [`設計系統 ${version} 換了放顏色的地方，下一版元件庫會跟上`] }
  const lines = web ? differences({ ...taken, colors: colors() }, web) : []
  if (lines.length === 0 || isNewer(version, taken.version)) return { title: '網頁改了這些顏色，iOS 還沒有。下一版元件庫會帶上，這裡不用改', lines }
  return { title: '網頁的設計系統比較舊，顏色跟 iOS 不一樣', lines: [...lines, `跑 npm run sync-all -- --apply --to ${taken.version}`] }
}

/** Every text in a JSON file, with the key that it stands under. */
const textsIn = (part, key = '') => (part && typeof part === 'object' ? Object.entries(part).flatMap(([name, value]) => textsIn(value, Array.isArray(part) ? key : name)) : [[key, part]])
/** `Hue(rawValue:)` has nothing for a name that it does not know, so the app shows no colour, or that of another category. */
export function unknownHues() {
  const known = Object.keys(taken.hues)
  const onTheWeb = Object.keys(web?.hues ?? {})
  const files = readdirSync(definitions, { recursive: true }).filter((file) => file.endsWith('.json') && !file.endsWith('.flow.json') && !dirname(file).includes('.xcassets'))
  return {
    title: `\`Hue\` 沒有這些分類色。有的是 ${known.join('、')}`,
    lines: files.flatMap((file) => {
      const unknown = textsIn(readJson(join(definitions, file))).filter(([key, text]) => typeof text === 'string' && !known.includes(text) && (onTheWeb.includes(text) || /hue$/i.test(key)))
      return [...new Set(unknown.map(([, text]) => text))].map((text) => `${relative(root, join(definitions, file))}｜${text}`)
    }),
  }
}
