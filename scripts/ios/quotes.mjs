// Compares every quotation of Apple in the specifications with the page that it names, word for word; only signs, spaces and
// capitals can differ. A link alone does not prove that Apple says it.
//
//   npm run ios:basis -- --quotes [component …]
//
// The pages are fetched once and kept in build/apple-pages. Delete that folder to read them again.
import { execFile } from 'node:child_process'
import { createHash } from 'node:crypto'
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { promisify } from 'node:util'
import { root } from './project.mjs'

const folder = join(root, 'build/apple-pages')
const run = promisify(execFile)

// The pages

/** The documentation is drawn by a script; what it draws is next to it as data. */
const sourceOf = (url) => {
  const [, path] = /^https:\/\/developer\.apple\.com\/((?:design|documentation|tutorials)\/.+?)\/?$/.exec(url) ?? []
  return path ? `https://developer.apple.com/tutorials/data/${path.toLowerCase()}.json` : url
}

async function download(url) {
  const file = join(folder, encodeURIComponent(url.replace('https://', '')).slice(0, 200))
  if (existsSync(file)) return readFileSync(file, 'utf8')
  // With curl, which follows the proxy of the machine.
  const { stdout } = await run('curl', [
    '--silent', '--show-error', '--location', '--compressed', '--globoff', '--max-time', '60', '--retry', '4', '--write-out', '\n%{http_code}', url,
  ], { maxBuffer: 1e8 })
  const end = stdout.lastIndexOf('\n')
  const status = Number(stdout.slice(end))
  if (status === 404 || status === 410) return
  if (status !== 200) return status
  mkdirSync(folder, { recursive: true })
  writeFileSync(file, stdout.slice(0, end))
  return stdout.slice(0, end)
}

/** What VoiceOver says of a picture. A quotation can have it or leave it out. */
const pictureOf = (alt) => alt ? ` \uE000${alt}\uE001 ` : ''
const withAndWithout = (text) => [text, text.replace(/\uE000[^\uE001]*\uE001/g, ' ')]

/** The text of a page of the documentation, one paragraph on each line. */
function textOfData({ metadata, abstract, primaryContentSections, sections, topicSections, seeAlsoSections, references = {} }) {
  const inline = (parts = []) => parts.map((part) => {
    if (part.type === 'reference') return part.overridingTitle ?? references[part.identifier]?.title ?? ''
    if (part.type === 'image') return pictureOf(references[part.identifier]?.alt)
    return part.text ?? part.code ?? inline(part.inlineContent)
  }).join('')
  const lines = [metadata?.title, inline(abstract)]
  const walk = (node) => {
    if (Array.isArray(node)) node.forEach(walk)
    else if (node?.inlineContent) lines.push(inline(node.inlineContent))
    else if (node?.type === 'heading') lines.push(node.text)
    else if (Array.isArray(node?.code)) lines.push(node.code.join('\n'))
    else if (Array.isArray(node?.tokens)) lines.push(node.tokens.map(({ text }) => text).join(''))
    else if (node && typeof node === 'object') Object.values(node).forEach(walk)
  }
  walk(primaryContentSections)
  walk(sections)
  // The list of what belongs to it shows the first sentence of each.
  for (const { title, identifiers = [] } of [...topicSections ?? [], ...seeAlsoSections ?? []]) {
    lines.push(title, ...identifiers.flatMap((one) => [references[one]?.title, inline(references[one]?.abstract)]))
  }
  return lines.filter(Boolean).join('\n')
}

const entities = { amp: '&', lt: '<', gt: '>', quot: '"', apos: "'", nbsp: ' ' }
const textOfHTML = (html) => html
  .replace(/<(script|style|noscript)\b[\s\S]*?<\/\1>/gi, '')
  .replace(/<\/?(?:p|div|li|h\d|td|th|tr|br|section|ul|ol|figcaption)\b[^>]*>/gi, '\n')
  .replace(/<img\b[^>]*\balt="([^"]*)"[^>]*>/gi, (_, alt) => pictureOf(alt))
  .replace(/<[^>]+>/g, '')
  .replace(/&#(x?)([\da-f]+);/gi, (_, hex, code) => String.fromCodePoint(parseInt(code, hex ? 16 : 10)))
  .replace(/&(\w+);/g, (all, name) => entities[name] ?? all)

/** The text of each page, nothing for one that is no longer there, and a number for one that did not answer now. */
async function read(urls) {
  const pages = new Map()
  const fetchAll = async (waiting) => {
    for (let url = waiting.pop(); url; url = waiting.pop()) {
      const source = sourceOf(url)
      const content = await download(source)
      const isText = typeof content === 'string'
      pages.set(url, isText ? (source.endsWith('.json') ? textOfData(JSON.parse(content)) : textOfHTML(content)) : content)
    }
  }
  const [support, others] = [[], []]
  for (const url of urls) (url.startsWith('https://support.') ? support : others).push(url)
  // support.apple.com refuses several requests at once.
  await Promise.all([fetchAll(support), ...Array.from({ length: 6 }, () => fetchAll(others))])
  return pages
}

// The pages of which every paragraph is known

/** Apple adds to these without telling anybody. duo-rules.json has all paragraphs that somebody has read, and which of them a reader judges by. */
const known = JSON.parse(readFileSync(new URL('./duo-rules.json', import.meta.url), 'utf8'))
const mark = (words) => createHash('sha256').update(words.toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim()).digest('hex').slice(0, 10)

/** `text` has the page with this address. */
export function changedPages(text, rules = known) {
  return Object.entries(rules).flatMap(([address, rows]) => {
    // A line of a few words is a name or a cell of a table, and one that begins further in is code.
    const now = (text(address) ?? '').split('\n').filter((one) => /^\S/.test(one) && one.split(' ').length > 6)
    if (now.length < 10) return [`${address}｜讀不到內容，沒有比對`]
    const [there, read] = [new Set(now.map(mark)), new Set(rows.map(([hash]) => hash))]
    return [
      ...now.filter((one) => !read.has(mark(one))).map((one) => `${address}｜多了或改了：[${JSON.stringify(mark(one))}, ${JSON.stringify(one.slice(0, 90))}, "look"]\n      ${one}`),
      ...rows.filter(([hash]) => !there.has(hash)).map(([, says]) => `${address}｜不在了：${says}…`),
    ]
  })
}

// The quotations

const link = /\[(?:[^\]]|`[^`]*`)*\]\((https:\/\/(?:developer|support)\.apple\.com\/(?:[^()\s]|\((?:[^()\s]|\([^()\s]*\))*\))+)\)/g
const quotation = /「([^「」]*(?:「[^「」]*」[^「」]*)*)」|“([^”]*)”|"([^"]*)"/g
/** Words, and each Chinese character by itself, without signs. */
const wordsOf = (text) => text.normalize('NFKC').toLowerCase().replace(/['’`]/g, '').replace(/×/g, 'x').match(/\p{Script=Han}|[\p{L}\p{N}]+?(?=\p{Script=Han}|[^\p{L}\p{N}]|$)/gu) ?? []
const inOrder = (text) => ` ${wordsOf(text).join(' ')} `

/** A paragraph, an item or a row, with the lines that it goes over. */
export function* blocksIn(lines) {
  let isCode = false
  let block
  for (const [index, line] of lines.entries()) {
    if (/^\s*```/.test(line)) isCode = !isCode
    const isNew = isCode || !line.trim() || /^(?:\s*```|#|\||\s*(?:[-*]|\d+\.) )/.test(line)
    if (isNew && block) {
      yield block
      block = undefined
    }
    if (isCode || !line.trim() || /^\s*```/.test(line)) continue
    if (block) block.text += `\n${line}`
    else block = { index, text: line }
  }
  if (block) yield block
}

/** The pages under 「參考」 by their names, as a row can use them: 「Alerts：「…」」. */
function namesIn(lines) {
  const start = lines.indexOf('## 參考')
  const names = start < 0 ? [] : [...lines.slice(start).join('\n').matchAll(link)].map(([whole, url]) => [plain(whole).replaceAll('`', ''), url])
  return names.filter(([name]) => name).sort((a, b) => b[0].length - a[0].length)
}
/** More than two English words, or eight Chinese characters; Chinese ones are often examples. */
function isSentence(words, isChinesePossible = false) {
  const all = wordsOf(words).filter((word) => /\p{L}/u.test(word))
  return /\p{Script=Han}/u.test(words) ? isChinesePossible && all.length > 7 : all.length > 2
}
const plain = (text) => text.replace(/\[((?:[^\]`]|`[^`]*`)*)\]\((?:[^()\s]|\((?:[^()\s]|\([^()\s]*\))*\))+\)/g, '$1')

/** The picture of an app in which the words stand, before them or after: 「（`gone-link`）：「…」「」」, 「「」…（`offline-news`）」. */
const inPicture = [/（`[a-z\d-]+`）[：:]?(?:「[^「」]*」)*$/, /^[^「」，。；|（]*（`[a-z\d-]+`）/]

/**
 * Every quotation of a page: words in its language beside its link or name, a whole sentence anywhere in the row, and a link
 * that is a sentence itself. Others are words of an app: 「照片」, 「更多」, of the user, or the name of a part of the page.
 */
export function* quotationsIn(lines) {
  const names = namesIn(lines)
  const headings = new Set(lines.filter((line) => /^#+ /.test(line)).map((line) => inOrder(plain(line))))
  let section = ''
  for (const { index, text } of blocksIn(lines)) {
    if (text.startsWith('## ')) section = text.slice(3).trim()
    const links = [...text.matchAll(link)].map((one) => ({ url: one[1], start: one.index, end: one.index + one[0].length }))
    for (const [name, url] of names) {
      for (let at = text.indexOf(name); at >= 0; at = text.indexOf(name, at + 1)) {
        const end = at + name.length
        if (links.every((one) => end <= one.start || at >= one.end) && /^`?」?(?:的說明)?(?:說)?[：:\s]*[「“"]/.test(text.slice(end))) links.push({ url, start: at, end })
      }
    }
    links.sort((a, b) => a.start - b.start)
    const code = [...text.matchAll(/`[^`\n]*`/g)].map((one) => [one.index, one.index + one[0].length])
    for (const { url, start } of links) {
      const [, words = ''] = /^\[([^\]]*)\]/.exec(text.slice(start)) ?? []
      if (isSentence(words) && !words.includes('`') && section !== '參考') yield { index: index + text.slice(0, start).split('\n').length - 1, words, url: url.replace(/#.*$/, '') }
    }
    let last
    let user
    for (const one of text.matchAll(quotation)) {
      const [start, end] = [one.index, one.index + one[0].length]
      if (/使用者(?:[^「」。；|\]]|「[^「」]*」)*[：:]\s*$/.test(text.slice(0, start)) || (user && /^[\s、，和]*$/.test(text.slice(user, start)))) {
        user = end
        continue
      }
      if ([...links.map((two) => [two.start, two.end]), ...code].some(([from, to]) => from < start && start < to)) continue
      const words = plain(one[1] ?? one[2] ?? one[3])
      if (wordsOf(words).length === 0 || headings.has(inOrder(words))) continue
      const before = links.findLast((two) => two.end <= start)
      const after = links.find((two) => two.start >= end)
      const isAfter = after && /^[\s（(，：]*(?:見|照)?\s*$/.test(text.slice(end, after.start)) && !/^[\s：:]*(?:說)?[：:\s]*「/.test(text.slice(after.end))
      const isBeside = isAfter || (before && /^`?」?[\s：:，]*(?:裡|也|就)?(?:的說明)?(?:說|寫|寫著|寫的是|的)?[\s：:]*$/.test(text.slice(before.end, start)))
        || (last && /^[、，和；。\s]*$/.test(text.slice(last, start)))
      const page = links.find((two) => start <= two.start && two.end <= end) ?? (isAfter ? after : before ?? after)
      const isItsLanguage = /\p{Script=Han}/u.test(words) === Boolean(page?.url.includes('/zh-tw/'))
      if (!(isBeside && isItsLanguage) && !isSentence(words, isBeside || page?.url.includes('/zh-tw/'))) continue
      if (!isBeside && (inPicture[0].test(text.slice(0, start)) || inPicture[1].test(text.slice(end)))) continue
      last = end
      yield { index: index + text.slice(0, start).split('\n').length - 1, words, url: page && page.url.replace(/#.*$/, '') }
    }
  }
}

/** The parts between 「⋯」 stand in the page in this order. */
export const stands = (words, page) => withAndWithout(page).some((text) => standsIn(words, inOrder(text)))
function standsIn(words, text) {
  let from = 0
  return words.split(/⋯+|…+|\.{3,}/).map(inOrder).filter((part) => part.trim()).every((part) => {
    const at = text.indexOf(part, from)
    from = at + part.length - 1
    return at >= 0
  })
}

/** The sentence of the page with most of the same words. */
function nearest(words, text) {
  const pairs = (list) => list.map((word, index) => `${word} ${list[index + 1] ?? ''}`)
  const wanted = wordsOf(words)
  const both = new Set([...wanted, ...pairs(wanted)])
  let best = { share: 0, sentence: '' }
  for (const sentence of text.split(/\n+|(?<=[.?!])\s+|(?<=[。？！])/)) {
    const its = wordsOf(sentence)
    const found = new Set([...its, ...pairs(its)])
    const share = [...both].filter((one) => found.has(one)).length / (both.size + its.length / 20)
    if (share > best.share) best = { share, sentence: sentence.trim() }
  }
  return best
}

/** `files`: the specifications with their `path`, `lines` and `component`. */
export async function checkQuotes(files) {
  const quotes = files.flatMap((file) => [...quotationsIn(file.lines)].map((one) => ({ ...one, path: file.path, component: file.component })))
  const links = files.flatMap(({ path, lines }) => lines.flatMap((line, index) =>
    [...line.matchAll(link)].map(([, url]) => ({ url: url.replace(/#.*$/, ''), path, index }))))
  const pages = await read(new Set([...links.map(({ url }) => url), ...Object.keys(known)]))
  const texts = new Map([...pages].filter(([, text]) => typeof text === 'string'))

  const closed = links.filter(({ url }) => pages.get(url) === undefined)
  const silent = links.filter(({ url }) => typeof pages.get(url) === 'number')
  const [elsewhere, unnamed, missing] = [[], [], []]
  for (const quote of quotes) {
    if (quote.url && !texts.has(quote.url)) continue
    if (quote.url && stands(quote.words, texts.get(quote.url))) continue
    const its = links.filter(({ path }) => path === quote.path).map(({ url }) => url)
    const other = [...its, ...wordsOf(quote.words).length > 4 ? texts.keys() : []]
      .find((url) => texts.has(url) && stands(quote.words, texts.get(url)))
    if (quote.url && other) elsewhere.push({ ...quote, other })
    else if (!other) (quote.url ? missing : unnamed).push(quote)
  }
  const place = ({ path, index }) => `  ${path}:${index + 1}`
  const print = (title, list, say) => {
    if (list.length > 0) console.log(`\n${title}：${list.length} 處\n${list.map((one) => `${place(one)}｜${say(one)}`).join('\n')}`)
  }
  print('那一頁沒有這一句', missing, ({ words, url }) => {
    const { share, sentence } = nearest(words, pages.get(url))
    return `「${words}」\n    ${url}\n    最接近的（${Math.round(share * 100)}%）：${withAndWithout(sentence)[1].slice(0, 400) || '沒有'}`
  })
  print('連結放錯頁，這一句在另一頁', elsewhere, ({ words, url, other }) => `「${words}」\n    寫的是 ${url}\n    在 ${other}`)
  print('沒寫是哪一頁，這份規格的連結裡也沒有', unnamed, ({ words }) => `「${words}」`)
  print('打不開的連結', closed, ({ url }) => url)
  print('這次讀不到，等一下再跑', silent, ({ url }) => `${url} 回答 ${pages.get(url)}`)
  const changed = changedPages((url) => texts.get(url))
  if (changed.length > 0) console.log(`\nApple 改了這幾頁。讀過再寫進 duo-rules.json：${changed.length} 段\n  ${changed.join('\n  ')}`)
  if (changed.length + missing.length > 0) process.exitCode = 1
  const unread = quotes.filter(({ url }) => url && !texts.has(url)).length
  const wrong = missing.length + unnamed.length
  console.log(`\n引用 ${quotes.length} 句：找到 ${quotes.length - wrong - elsewhere.length - unread}，在另一頁 ${elsewhere.length}，` +
    `找不到 ${wrong}，那一頁讀不到 ${unread}。連結 ${links.length} 個（${pages.size} 頁），打不開 ${closed.length}，這次讀不到 ${silent.length}。`)
}
