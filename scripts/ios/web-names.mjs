// What a text says that takes its reason from the web: a component or a token of the web design system, or the web itself.
// The names are read from the installed package, so a new component is known at once.
import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { join } from 'node:path'
import { root } from './project.mjs'

const web = join(root, 'node_modules/@qijenchen/design-system/src')
const read = (folder) => (existsSync(join(web, folder)) ? readdirSync(join(web, folder), { recursive: true }) : [])

const components = [...new Set(read('components').map((path) => path.split('/')[0]).filter((name) => /^[A-Z]\w+$/.test(name)))]
/** iOS has these too, so the name alone says nothing. */
const alsoInIOS = new Set(['Alert', 'Badge', 'Button', 'Calendar', 'Carousel', 'Chart', 'ContextMenu', 'DatePicker', 'Menu', 'Popover', 'SegmentedControl', 'Sheet', 'Sidebar', 'Slider', 'Tabs'])
const tokens = new Set(read('tokens').filter((path) => path.endsWith('.css'))
  .flatMap((path) => [...readFileSync(join(web, 'tokens', path), 'utf8').matchAll(/^\s*--([a-z][\w-]*):/gm)].map(([, name]) => name.replace(/^color-/, ''))))

const words = [
  /@qijenchen\/design-system/, /設計系統/, /(?<!app[- ])\bdesign[- ]system\b/i, /網頁(?:版|上的|的(?:元件|樣子|設計|顏色|排法|版面))/, /[照跟像]著?網頁/,
  /\b(?:as|like|same as|match(?:es|ing)?|from) (?:in |on )?the web\b/i, /\bweb (?:app|version|component|design)\b/i, /\bfigma\b|設計檔/i,
]

const namesAColour = new RegExp([
  /\bnames? (?:of|for) (?:\w+ )?(?:colou?rs?|hues?)\b/, /\bnames? (?:that |which )?the design[- ]system (?:gives|has for) (?:\w+ )?(?:colou?rs?|hues?)\b/,
  /\b(?:colou?r|hue) names?\b/, /\b(?:colou?rs?|hues?) (?:\w+ )?(?:named|called)\b/, /色的?名[稱字]/, /設計系統的名[稱字]/,
].map(({ source }) => source).join('|'), 'i')
/** Something else comes along with the name. */
const andMore = /\band\b|、|名[稱字][和與及]|[和與及]顏?色的?名/i
/**
 * The same text, where the design system stands as spaces if all that comes from it is the name of a colour: a product has to write
 * those names (ios-app/SKILL.md, 4), and a name is no reason for how something looks.
 */
export const withoutNamesOfColours = (text) => text.split(/(?<=[。；！？，])|(?<=[.;!?,])(?=\s)/).map((part) => {
  const says = part.replace(/\s*\n[\s/]*/g, ' ')
  return namesAColour.test(says) && !andMore.test(says) ? part.replace(/設計系統|\bdesign[- ]system\b/gi, (found) => ' '.repeat(found.length)) : part
}).join('')

/** The first thing of the web that a text names, or nothing. `ours` are the names of the library for iOS. */
export function webReasonIn(whole, ours) {
  const text = withoutNamesOfColours(whole)
  const word = words.map((one) => one.exec(text.replaceAll('@qijenchen/app-design-system', ''))?.[0]).find(Boolean)
  if (word) return word
  const token = [...text.matchAll(/--([a-z][\w-]+)/g)].find(([, name]) => tokens.has(name.replace(/^color-/, '')))?.[0]
    ?? [...text.matchAll(/\b(?:bg|text|border|fill|stroke|ring)-([a-z][\w-]*)/g)].find(([, name]) => tokens.has(name))?.[0]
  if (token) return token
  return components.filter((name) => !alsoInIOS.has(name) && !ours.has(name))
    // A name of one word is also a word of English.
    .find((name) => new RegExp(/[a-z][A-Z]/.test(name) ? `\\b${name}\\b` : `\`${name}\``).test(text))
}
