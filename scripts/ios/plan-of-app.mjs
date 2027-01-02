// The plan of an iOS app, plan.md in its folder: which functions it has, where iOS does the same as each of its screens,
// and what it shares with the web. ios-app/plan-format.md says how to write it.
import { existsSync, globSync, readFileSync } from 'node:fs'
import { basename, join } from 'node:path'
import { poses } from './definitions.mjs'
import { app, root } from './project.mjs'
import { webReasonIn } from './web-names.mjs'

const functions = { title: '功能', columns: ['功能', '給誰、為了什麼', '多常用', '資料、權限、用字', '網頁在哪裡', '別家怎麼走', '在 iOS'] }
const lacking = { title: 'iOS 沒有的', columns: ['功能', '少了什麼', '照誰做', '自己做的話', '不自己做的話', '決定', '量過的'] }
const screens = { title: '畫面', columns: ['畫面', '功能', 'iOS 裡做同一件事的地方', '從那裡拿的'] }
const shared = { title: '跟網頁共用', columns: ['什麼', '正本在哪裡'] }
const wanted = ['主色', '分類和狀態的顏色', '用字', '資料和權限', '驗證規則']

const decisions = { 保留: /^保留$/, 合併: /^合併到「(.+)」$/, 以後做: /^以後做：.+/, 留在網頁: /^留在網頁：.+/ }
/** What becomes of a function iOS has no part for. The last two are also what the table of functions says of it. */
const answers = { 自己做: /^自己做：.+/, '用 iOS 有的': /^用 iOS 有的：.+/, 以後做: decisions.以後做, 留在網頁: decisions.留在網頁 }
/** The files of the app that draw what iOS has no part for, as the plan names them. */
const filesIn = (row) => [...row.自己做的話.matchAll(/`([^`]+\.swift)`/g)].map(([, file]) => join(app, file))
const answerOf = (text) => Object.keys(answers).find((name) => answers[name].test(text))
/** A reason that is for the user to weigh: iOS gives apps nothing for it. */
const lacks = /iOS[^，。；]*(?:沒有|不能|做不到|不給|沒給)/
const decisionOf = (text) => Object.keys(decisions).find((name) => decisions[name].test(text))
const pagesOfApple = /\]\(https:\/\/(?:[a-z]+\.)?apple\.com\/[^)]+\)/

const cellsOf = (line) => line.trim().replace(/^\||\|$/g, '').split(/(?<!\\)\|/).map((cell) => cell.trim())

/** The rows of a table below its heading, by the names of the columns. */
function tableOf(text, { title, columns }) {
  const section = text.split(/^## /m).slice(1).find((one) => one.split('\n')[0].trim() === title)
  if (!section) return { faults: [`沒有「## ${title}」這一段`] }
  const [titles, , ...rows] = section.split('\n').filter((line) => line.startsWith('|')).map(cellsOf)
  if (!titles && /^沒有：.+/m.test(section)) return { section, faults: [], rows: [] }
  if (titles?.join() !== columns.join()) return { faults: [`「${title}」的欄位是：${columns.join('｜')}`] }
  return { section, faults: [], rows: rows.map((cells) => Object.fromEntries(columns.map((column, index) => [column, cells[index] ?? '']))) }
}

const counted = (names, rows, nameOf) => names.map((name) => [name, rows.filter((row) => nameOf(row) === name).length]).filter(([, count]) => count > 0)

/** Whether the user was told of everything iOS has no part for, with what each way would take. */
function faultsOfLacking({ section, rows }, functionRows) {
  if (rows.length === 0) return /^沒有：.+/m.test(section) ? [] : ['「iOS 沒有的」是空的。每個功能都有現成的元件，就寫「沒有：每個功能都有現成的元件」']
  const known = new Map(functionRows.map((row) => [row.功能, decisionOf(row['在 iOS'])]))
  return rows.flatMap((row) => {
    const say = (fault) => `iOS 沒有的「${row.功能}」｜${fault}`
    const answer = answerOf(row.決定)
    // Only a page of Apple is measured, and only for what the app draws itself.
    const isMeasured = answer === '自己做' && pagesOfApple.test(row.照誰做)
    const empty = lacking.columns.filter((column) => !row[column] || (row[column] === '—' && (column !== '量過的' || isMeasured)))
    const products = /^Apple 也沒有：(.+)/.exec(row.照誰做)?.[1].split('、').filter((one) => one.trim().length > 1) ?? []
    return [
      empty.length > 0 && say(`沒寫：${empty.join('、')}${empty.includes('量過的') ? '。照 Apple 畫的，寫拍了什麼、在哪裡量的；還沒有圖，寫「還沒量：為什麼」' : ''}`),
      !known.has(row.功能) && say('不在「功能」那張表裡'),
      !pagesOfApple.test(row.照誰做) && products.length < 3 && say('照誰做，要有 Apple 那一頁的連結；Apple 也沒有，寫「Apple 也沒有：」和三個以上做得最好的產品'),
      !/`[^`]+(?<!\.swift)`/.test(row.自己做的話) && say('自己做的話，要寫用哪些 iOS 或元件庫的元件排'),
      ...filesIn(row).filter((file) => !existsSync(join(root, file))).map((file) => say(`沒有這個檔案：${file}`)),
      !answer && say('決定是：自己做、用 iOS 有的、以後做、留在網頁，後面寫「：為什麼」'),
      answer in decisions && known.has(row.功能) && known.get(row.功能) !== answer && say(`這裡是「${answer}」，「功能」那張表是「${known.get(row.功能)}」`),
      answer && !(answer in decisions) && /^(?:以後做|留在網頁)$/.test(known.get(row.功能)) && say(`這裡要做，「功能」那張表是「${known.get(row.功能)}」`),
    ].filter(Boolean)
  })
}

function faultsOfFunctions({ section, rows }, lackingRows) {
  const faults = []
  const names = new Set(rows.map((row) => row.功能))
  for (const row of rows) {
    const empty = functions.columns.filter((column) => !row[column])
    if (empty.length > 0) faults.push(`功能「${row.功能}」｜沒寫：${empty.join('、')}。沒有就寫 —`)
    const into = decisions.合併.exec(row['在 iOS'])?.[1]
    if (!decisionOf(row['在 iOS'])) faults.push(`功能「${row.功能}」｜在 iOS 是：保留、合併到「…」、以後做：為什麼、留在網頁：為什麼`)
    if (lacks.test(row['在 iOS']) && !lackingRows.some((one) => one.功能 === row.功能)) faults.push(`功能「${row.功能}」｜因為 iOS 沒有才不做，要寫進「iOS 沒有的」，讓使用者選要不要自己做`)
    if (into && !names.has(into)) faults.push(`功能「${row.功能}」｜要合併到「${into}」，表裡沒有這一個`)
  }
  const counts = [
    ...counted(Object.keys(decisions), rows, (row) => decisionOf(row['在 iOS'])),
    ...counted(['自己做', '用 iOS 有的'], lackingRows, (row) => answerOf(row.決定)),
  ]
  const says = counts.map((one) => one.join(' ')).join('、')
  const confirmed = /^確認：(\d{4}-\d{2}-\d{2})「(.+)」（(.+)）\s*$/m.exec(section)
  if (!confirmed) faults.push(`「功能」還沒有人確認。使用者看過「功能」和「iOS 沒有的」兩張表、說可以以後，寫：確認：日期「使用者的原話」（${says}）`)
  else if (confirmed[3] !== says) faults.push(`「功能」確認的是 ${confirmed[3]}，現在是 ${says}。改過的要使用者再看一次`)
  return faults
}

function faultsOfScreens({ rows }, functionRows, products, libraryViews) {
  const known = new Map(functionRows.map((row) => [row.功能, decisionOf(row['在 iOS'])]))
  // A page that is held another way is still the same page.
  const recorded = products.flatMap(({ name, flow }) => Object.keys(flow.nodes).filter((node) => !(node in poses)).map((node) => `${name}/${node}`))
  const faults = recorded.filter((screen) => !rows.some((row) => row.畫面.replaceAll('`', '') === screen)).map((screen) => `畫面 ${screen}｜不在「畫面」這張表裡`)
  for (const row of rows) {
    const say = (fault) => faults.push(`畫面 ${row.畫面}｜${fault}`)
    const place = row['iOS 裡做同一件事的地方']
    const taken = row['從那裡拿的']
    if (!recorded.includes(row.畫面.replaceAll('`', ''))) say('沒有流程走到它（*.flow.json 的 nodes）')
    if (known.get(row.功能) !== '保留') say(`功能「${row.功能}」${known.has(row.功能) ? '沒有要在 iOS 做' : '不在「功能」那張表裡'}`)
    if (!pagesOfApple.test(place) && !/^沒有找到：.+/.test(place)) say('iOS 裡做同一件事的地方，要有 Apple 那一頁的連結；真的沒有，寫「沒有找到：找過哪裡」')
    if (taken.split('；').some((part) => !/`[^`]+`/.test(part))) say('從那裡拿的，每一樣都要寫出用哪個元件：iOS 的、元件庫的，或 `custom.json` 的哪一項，中間用「；」隔開')
    const web = webReasonIn(`${place} ${taken}`, libraryViews)
    if (web) say(`網頁不是 iOS app 長這樣的理由：${web}`)
  }
  for (const [name, decision] of known) if (decision === '保留' && !rows.some((row) => row.功能 === name)) faults.push(`功能「${name}」｜說要保留，沒有一個畫面做它`)
  return faults
}

let besides
/** Whether any code beside the app names this file. Xcode takes only what is in the folder of the app, so the web has to come to it. */
function isReadOutside(name) {
  besides ??= globSync('**/*.{ts,tsx,js,jsx,mjs,cjs}', { cwd: root, exclude: (path) => /(?:^|\/)(?:node_modules|build|dist|storybook-static|\..*)$/.test(path) || path === app })
    .map((file) => readFileSync(join(root, file), 'utf8'))
  return besides.some((text) => text.includes(name))
}

function faultsOfShared({ rows }) {
  const missing = wanted.filter((name) => !rows.some((row) => row.什麼 === name)).map((name) => `跟網頁共用｜沒寫「${name}」`)
  return [...missing, ...rows.flatMap((row) => {
    const paths = [...row.正本在哪裡.matchAll(/`([^`]+)`/g)].map(([, path]) => path)
    if (paths.length === 0) return /^沒有：.+/.test(row.正本在哪裡) ? [] : [`跟網頁共用「${row.什麼}」｜寫正本是哪個檔案，或「沒有：為什麼」`]
    return paths.flatMap((path) => (!existsSync(join(root, path)) ? [`跟網頁共用「${row.什麼}」｜沒有這個檔案：${path}`]
      : path.startsWith(`${app}/`) && !isReadOutside(basename(path)) ? [`跟網頁共用「${row.什麼}」｜網頁沒有讀 ${path}，所以有兩份：讓網頁 import 它，或寫「沒有：為什麼」`] : []))
  })]
}

/** What plan.md takes for each screen, such as `workshop-registration/list`, or nothing while there is no plan. */
export function takenByScreens(file) {
  if (!existsSync(join(root, file))) return {}
  const { rows = [] } = tableOf(readFileSync(join(root, file), 'utf8'), screens)
  return Object.fromEntries(rows.map((row) => [row.畫面.replaceAll('`', ''), row['從那裡拿的']]))
}

/** What the user agreed that the app draws itself, by file. Its sizes, distances and look are its own. */
export function drawnByApp(file) {
  if (!existsSync(join(root, file))) return new Set()
  const { rows = [] } = tableOf(readFileSync(join(root, file), 'utf8'), lacking)
  return new Set(rows.filter((row) => answerOf(row.決定) === '自己做').flatMap(filesIn))
}

/** The app as it came from the package, before anybody made it into a product. */
const isSample = (products) => products.length === 1 && products[0].name === 'workshop-registration' && products[0].flow.title === '報名工作坊'

export function faultsOfPlan({ file, products, libraryViews, workflow }) {
  if (!existsSync(join(root, file))) {
    return isSample(products) ? { faults: [], isSample: true, says: '還是套件裡的範例' } : { faults: [`沒有 ${file}。先寫它，再做畫面：${workflow}`], says: '沒有計畫' }
  }
  const text = readFileSync(join(root, file), 'utf8')
  const [ofFunctions, ofLacking, ofScreens, ofShared] = [functions, lacking, screens, shared].map((table) => tableOf(text, table))
  const faults = [ofFunctions, ofLacking, ofScreens, ofShared].flatMap((table) => table.faults)
  if (ofFunctions.rows) faults.push(...faultsOfFunctions(ofFunctions, ofLacking.rows ?? []))
  if (ofFunctions.rows && ofLacking.rows) faults.push(...faultsOfLacking(ofLacking, ofFunctions.rows))
  if (ofFunctions.rows && ofScreens.rows) faults.push(...faultsOfScreens(ofScreens, ofFunctions.rows, products, libraryViews))
  if (ofShared.rows) faults.push(...faultsOfShared(ofShared))
  return { faults, says: `${ofFunctions.rows?.length ?? 0} 個功能、${ofScreens.rows?.length ?? 0} 個畫面` }
}
