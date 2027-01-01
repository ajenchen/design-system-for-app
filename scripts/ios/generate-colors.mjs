// The colours of the iOS library that come from the web design system (DS).
// SSOT = the exact installed version of @qijenchen/design-system. Its colours are CSS formulas, so a browser engine
// resolves them (the same way the DS itself is painted); this file never re-implements a formula.
//
//   node scripts/ios/generate-colors.mjs           write ColorToken+Generated.swift, the AccentColor of the apps, and
//                                                  web-colors.json, by which a product hears of a change on the web
//   node scripts/ios/generate-colors.mjs --check   fail when a committed file has other colours than the installed DS. Another
//                                                  version with the same ones asks nobody to do anything
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'
import { launch } from './browser.mjs'
import { readWeb, recordOf } from './web-colors.mjs'

const root = resolve(dirname(fileURLToPath(import.meta.url)), '../..')
// Which variable each hue uses is also the DS's decision (step 1 with text of step 7).
const web = await readWeb(resolve(root, 'node_modules/@qijenchen/design-system'))
const { version } = web

const camel = (name) => name.replace(/-([a-z])/g, (_, c) => c.toUpperCase())
const cssVar = (value) => {
  const name = /^var\((--[\w-]+)\)$/.exec(value)?.[1]
  if (!name) throw Error('The DS no longer maps this colour to a single variable: ' + value)
  return name
}

// Tailwind reads @theme at build time; to a browser it is an unknown rule and its variables would be missing.
const css = web.css.replace(/@theme[^{]*\{/g, ':root{')

// Only what the library uses. Backgrounds, text and separators are Apple's system colours and are not listed here.
// `on` says what the colour is seen on (`increased` below).
const status = [
  ['info', 'Information'],
  ['success', 'Success'],
  ['warning', 'Needs attention'],
  ['error', 'Failure'],
]
const tokens = [
  ...status.flatMap(([name, use]) => [
    { swift: name, css: `--${name}`, use: `${use}: a symbol or a progress bar on a system background.`,
      on: ['system'] },
    { swift: name + 'Text', css: `--${name}-text`, use: `${use}: text.`, on: ['system'] },
  ]),
  ...Object.entries(web.hues).flatMap(([hue, { bg, text }]) => [
    { swift: camel(hue) + 'SubtleBackground', css: cssVar(bg) },
    { swift: camel(hue) + 'SubtleForeground', css: cssVar(text), on: [cssVar(bg)] },
  ]),
]

/** `--error` and `--color-deep-orange-6` are the same step of the same ramp: `--color-deep-orange-`, 6. */
function ramp(name) {
  const step = /^(--color-[a-z-]+-)(\d+)$/.exec(name)
  if (step) return [step[1], Number(step[2])]
  const next = new RegExp(`^\\s*${name}:\\s*var\\((--[\\w-]+)\\);`, 'm').exec(css)?.[1]
  if (!next) throw Error(`${name} is no longer a step of a ramp in the DS`)
  return ramp(next)
}
const lastStep = 10
const steps = (name) => {
  const [hue, first] = ramp(name)
  return Array.from({ length: lastStep - first + 1 }, (_, index) => hue + (first + index))
}

const browser = await launch()
const resolved = await (async () => {
  try {
    const page = await browser.newPage()
    await page.setContent(
      '<!doctype html><style></style><div data-theme="light"><i></i></div><div data-theme="dark"><i></i></div>',
    )
    return await page.evaluate(
      ({ css, names }) => {
        document.querySelector('style').textContent = css
        const read = (theme, name) => {
          const el = document.querySelector('[data-theme=' + theme + '] i')
          if (!getComputedStyle(el).getPropertyValue(name).trim()) return null
          el.style.color = 'color(from var(' + name + ') display-p3 r g b / alpha)'
          return getComputedStyle(el).color
        }
        return Object.fromEntries(names.map((name) => [name, { light: read('light', name), dark: read('dark', name) }]))
      },
      { css, names: [...new Set(['--primary', ...tokens.flatMap((t) => [t.css, ...(t.on ? steps(t.css) : [])])])] },
    )
  } finally {
    await browser.close()
  }
})()

function components(css, theme) {
  const value = resolved[css][theme]
  const match = /^color\(display-p3 (\S+) (\S+) (\S+)(?: \/ (\S+))?\)$/.exec(value ?? '')
  if (!match) throw Error(`${css} (${theme}) did not resolve to a colour: ${value}`)
  const [r, g, b] = match.slice(1, 4).map((n) => Math.min(1, Math.max(0, Number(n))))
  const a = Number(match[4] ?? 1)
  if (![r, g, b, a].every(Number.isFinite)) throw Error(`${css} (${theme}) is not numeric: ${value}`)
  return [r, g, b, a]
}

// Increase Contrast. Apple asks for a stronger variant of every custom colour (HIG, Color). It is the first step of the
// same ramp, from the usual one on, that reaches 4.5:1 against what the colour is seen on (HIG, Accessibility).
const enough = 4.5
// The system backgrounds that are hardest to read on while the setting is on: behind a grouped list in light mode, a row
// in a sheet in dark mode. Apple's values, HIG, Color, "iOS, iPadOS system gray colors": Gray (6) light, Gray (5) dark.
const hardest = { light: [235, 235, 240], dark: [54, 54, 56] }
const backdrop = (theme) => [...hardest[theme].map((n) => n / 255), 1]
const over = (top, under) => [0, 1, 2].map((i) => top[i] * top[3] + under[i] * (1 - top[3])).concat(1)
const luminance = (color) => {
  const [r, g, b] = color.slice(0, 3).map((n) => (n <= 0.04045 ? n / 12.92 : ((n + 0.055) / 1.055) ** 2.4))
  return 0.22897 * r + 0.69174 * g + 0.07929 * b // Display P3 to CIE Y
}
const contrast = (a, b) => {
  const [low, high] = [luminance(a), luminance(b)].sort((x, y) => x - y)
  return (high + 0.05) / (low + 0.05)
}

/** The step to use while Increase Contrast is on, or nothing when the usual one is strong enough. */
function increased({ css, on }, theme) {
  if (!on) return undefined
  const reaches = (step) => on.every((name) => {
    const behind = name === 'system' ? backdrop(theme) : over(components(name, theme), backdrop(theme))
    return contrast(components(step, theme), behind) >= enough
  })
  const found = [css, ...steps(css)].find(reaches)
  if (!found) throw Error(`No step of ${css} (${theme}) reaches ${enough}:1`)
  return found === css ? undefined : found
}

const p3 = (css, theme) => `P3(${components(css, theme).map((n) => String(Number(n.toFixed(4)))).join(', ')})`
const line = (token) => {
  const { swift, css, use } = token
  const values = ['light', 'dark'].map((theme) => [theme, css, theme])
  for (const theme of ['light', 'dark']) {
    const step = increased(token, theme)
    if (step) values.push([theme + 'Increased', step, theme])
  }
  const last = values.length - 1
  return (use ? `    /// ${use}\n` : '') +
    `    static let ${swift} = ColorToken(\n        name: "${swift}", source: "${css}",\n` +
    values.map(([label, from, theme], index) => {
      const note = index > 1 ? ` // ${from}` : ''
      return `        ${label}: ${p3(from, theme)}${index < last ? ',' : ''}${note}\n`
    }).join('') + '    )'
}

const hues = Object.keys(web.hues).map((hue) => camel(hue))
const pick = (part) => hues.map((hue) => `        case .${hue}: .${hue}${part}`).join('\n')
const body = `// Generated by scripts/ios/generate-colors.mjs from @qijenchen/design-system ${version}. Do not edit.
// To change a colour, upgrade the DS version and run \`npm run ios:colors\`.

public extension ColorToken {
${tokens.map(line).join('\n\n')}
}

/// The 12 categorical hues of the DS, in its own assignment order. A hue sorts things; it does not mean success or
/// failure. Its raw value is the DS's own name, so that a file which the web page and the app share fits both.
public enum Hue: String, CaseIterable, Sendable {
    case ${Object.keys(web.hues).map((hue) => (camel(hue) === hue ? hue : `${camel(hue)} = "${hue}"`)).join(', ')}

    public var subtleBackground: ColorToken {
        switch self {
${pick('SubtleBackground')}
        }
    }

    public var subtleForeground: ColorToken {
        switch self {
${pick('SubtleForeground')}
        }
    }
}
`

// The accent of an app has to come from its asset catalog. With `.tint` on the first screen, iOS would also colour the
// symbols of every toolbar and the text of every glass button, which it keeps black or white. It is not a ColorToken: a
// product may choose its own accent, and then everything has to follow that one. With Increase Contrast it gets darker in
// light mode and lighter in dark mode, as the blue of iOS does, by the same rule as every other colour here.
const info = { author: 'xcode', version: 1 }
const json = (value) => JSON.stringify(value, null, 2) + '\n'
const accent = json({
  colors: ['light', 'dark', 'light high', 'dark high'].flatMap((look) => {
    const [theme, isHigh] = look.split(' ')
    const step = isHigh ? increased({ css: '--primary', on: ['system'] }, theme) : '--primary'
    if (!step) return []
    const [red, green, blue, alpha] = components(step, theme).map((n) => n.toFixed(4))
    const appearances = [
      ...(theme === 'dark' ? [{ appearance: 'luminosity', value: 'dark' }] : []),
      ...(isHigh ? [{ appearance: 'contrast', value: 'high' }] : []),
    ]
    return {
      ...(appearances.length > 0 && { appearances }),
      color: { 'color-space': 'display-p3', components: { red, green, blue, alpha } },
      idiom: 'universal',
    }
  }),
  info,
})
const themes = ['light', 'dark']
const colors = Object.fromEntries([{ swift: 'AccentColor', css: '--primary', on: ['system'] }, ...tokens]
  .map((token) => [token.swift, [...new Set([token.css, ...themes.flatMap((theme) => increased(token, theme) ?? [])])]]))
const files = {
  'scripts/ios/web-colors.json': JSON.stringify(recordOf(web, colors), null, 1) + '\n',
  'Sources/AppDesignSystem/Colors/ColorToken+Generated.swift': body,
  ...Object.fromEntries(['Catalog/Catalog', 'packaging/template/apps/starter/Starter'].flatMap((app) => [
    [`${app}/Assets.xcassets/Contents.json`, json({ info })],
    [`${app}/Assets.xcassets/AccentColor.colorset/Contents.json`, accent],
  ])),
}
const isCheck = process.argv.includes('--check')
const compared = (text) => (isCheck ? text.replace(/(?<=@qijenchen\/design-system |"version": ")\d[\w.-]*\w/, '') : text)
const stale = Object.keys(files).filter((file) => {
  try {
    return compared(readFileSync(resolve(root, file), 'utf8')) !== compared(files[file])
  } catch {
    return true
  }
})
if (isCheck) {
  if (stale.length) {
    console.error(`The colours of @qijenchen/design-system ${version} are others than in ${stale.join(', ')}. Run: npm run ios:colors`)
    process.exit(1)
  }
  console.log(`iOS colours match @qijenchen/design-system ${version} (${tokens.length} colours)`)
} else {
  for (const file of stale) {
    mkdirSync(dirname(resolve(root, file)), { recursive: true })
    writeFileSync(resolve(root, file), files[file])
  }
  console.log(`${tokens.length} colours from @qijenchen/design-system ${version}, changed: ${stale.join(', ') || 'nothing'}`)
}
