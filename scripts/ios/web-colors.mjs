// How the web design system (DS) writes the colours that the library took from it, and whether another version of it writes
// them in another way. web-colors.json has what generate-colors.mjs read, and in which version. A product has a DS of its own
// and raises it when it wants, so `app-design-system check` compares the two and says which colours the web has changed since.
//
// It compares how a colour is written, with everything that it is made of put in. So it needs no browser, a new version
// with the same colours says nothing, and neither does one that only calls a step something else.
import assert from 'node:assert/strict'
import { cpSync, mkdtempSync, readFileSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'

const names = (text) => [...text.matchAll(/var\((--[\w-]+)\)/g)].map(([, name]) => name)

/** What an element with `data-theme` sees: for each theme every variable, as it is written. */
function declarationsIn(css) {
  const themes = { light: {}, dark: {} }
  const text = css.replace(/\/\*[^]*?\*\//g, '')
  let depth = 0
  let start = 0
  let opened = 0
  for (const { 0: bracket, index } of text.matchAll(/[{};]/g)) {
    if (bracket === '{' && depth++ === 0) opened = index
    if (bracket === '}' && --depth === 0) {
      const places = text.slice(start, opened).split(',').map((one) => one.trim())
      const isLight = places.some((one) => [':root', '[data-theme]', '[data-theme="light"]'].includes(one))
      const isDark = isLight || places.includes('[data-theme="dark"]')
      for (const [, name, value] of text.slice(opened, index).matchAll(/(--[\w-]+)\s*:\s*([^;}]+)/g)) {
        if (isLight) themes.light[name] = value.trim().replace(/\s+/g, ' ')
        if (isDark) themes.dark[name] = value.trim().replace(/\s+/g, ' ')
      }
    }
    if (depth === 0) start = index + 1
  }
  return themes
}

/** The DS in this folder: its version, its CSS, and its categorical hues in their order with the variables of each. */
export async function readWeb(folder) {
  const read = (path) => readFileSync(join(folder, path), 'utf8')
  // Node reads no TypeScript inside node_modules.
  const copy = mkdtempSync(join(tmpdir(), 'web-colors-'))
  cpSync(join(folder, 'src/tokens/categorical-color.ts'), join(copy, 'hues.ts'))
  const { CAT_SUBTLE_TOKENS: hues } = await import(pathToFileURL(join(copy, 'hues.ts'))).finally(() => rmSync(copy, { recursive: true }))
  const css = ['primitives.css', 'semantic.css'].map((file) => read(`src/tokens/color/${file}`)).join('\n')
  assert(hues && /--primary:/.test(css), 'The DS has its colours somewhere else now')
  return { version: JSON.parse(read('package.json')).version, hues, css }
}

/**
 * What web-colors.json has. `colors` are those of the library: the name in Swift, and the variables that it reads.
 * A hue has the same two as on the web, so there the DS decides which ones they are.
 */
export function recordOf({ version, hues, css }, colors) {
  const all = declarationsIn(css)
  const of = (theme) => {
    const needed = new Set(Object.values(colors).flat())
    for (const name of needed) {
      assert(all[theme][name], `${name} (${theme}) is not in the DS any more`)
      for (const one of names(all[theme][name])) needed.add(one)
    }
    return Object.fromEntries([...needed].toSorted().map((name) => [name, all[theme][name]]))
  }
  const [light, dark] = [of('light'), of('dark')]
  return { version, hues, colors, light, dark: Object.fromEntries(Object.entries(dark).filter(([name, value]) => value !== light[name])) }
}

const full = (all, text, above = []) => text.replace(/var\((--[\w-]+)\)/g, (whole, name) => (all[name] && !above.includes(name) ? full(all, all[name], [...above, name]) : whole))

/** What the web writes in another way than in `record`: one line for each cause, with the colours of iOS that it reaches. */
export function differences(record, web) {
  const now = declarationsIn(web.css)
  const lines = new Map()
  for (const [theme, title] of [['light', '淺色'], ['dark', '深色']]) {
    const [then, today] = [{ ...record.light, ...(theme === 'dark' && record.dark) }, now[theme]]
    const isSame = (name) => full(then, `var(${name})`) === full(today, `var(${name})`)
    const causes = (name) => (isSame(name) ? [] : then[name] === today[name] ? names(then[name]).flatMap(causes) : [name])
    for (const [color, variables] of Object.entries(record.colors)) {
      for (const name of new Set(variables.flatMap(causes))) {
        const line = `${name}（${title}）｜${full(then, then[name])} → ${today[name] ? full(today, today[name]) : '沒有了'}`
        lines.set(line, [...(lines.get(line) ?? []), color])
      }
    }
  }
  const [then, today] = [record.hues, web.hues]
  return [
    ...[...lines].map(([line, colors]) => `${line}。iOS 用它的：${colors.join('、')}`),
    ...Object.keys({ ...then, ...today }).filter((hue) => JSON.stringify(then[hue]) !== JSON.stringify(today[hue])).map((hue) => {
      const [before, after] = [then, today].map((all) => all[hue] && `${all[hue].bg}、${all[hue].text}`)
      return `分類色 ${hue}｜${!before ? '網頁多了，iOS 還沒有' : !after ? '網頁沒有了，iOS 還有' : `${before} → ${after}`}`
    }),
  ]
}
