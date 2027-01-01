#!/usr/bin/env node
// Checks what the specifications say about iOS against the simulator: measures what `<Name>.measures.json` names on
// something that iOS draws and on ours, and prints both. How to write a measure and a basis: docs/ios-component.md「measures.json」.
//
//   node scripts/ios/measured.mjs [component …] [--recordings=folder] [--complete]     (default: build/recordings)
//   node scripts/ios/measured.mjs --release                                            what is only listed fails as well
//   node scripts/ios/measured.mjs --selftest                                           rows that are right, and broken ones
//
// It fails when ours differs, when a thing is not where the measure says, when what should be from iOS is ours, and when a
// specification says another number or a name that does not exist, or speaks of a device on which nothing was looked at.
// What nobody recorded yet fails only with --complete, before a release and on main, where the apps of Apple are only listed: those are
// recorded when somebody asks (`Record now: system-screens-calendar`), and never together with our own pages.
import assert from 'node:assert/strict'
import { existsSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, resolve } from 'node:path'
import { inOneLine, needsProof, numbersIn, readNotNative } from '../../apps/template/src/ios/not-native.ts'
import { components, needsAll, recordings } from './definitions.mjs'
import { measureAll, readMeasures } from './measures.mjs'
import { readJson, root, specifications } from './project.mjs'
import { devicesOfProof, hasScreen, hasTest, unseenDevices } from './proofs.mjs'

const options = process.argv.slice(2)
/** Before a release every row has been checked in the simulator, every row about Apple's words quotes them, and every field
 * has a name. Until then what is left of this is listed. */
const isRelease = options.includes('--release')
const wanted = options.filter((one) => !one.startsWith('--'))
const isWanted = (name) => wanted.length === 0 || wanted.includes(name)
const folder = options.find((one) => one.startsWith('--recordings='))?.slice('--recordings='.length)
const recorded = resolve(folder ?? join(root, 'build/recordings'))

/** What the tables of the specifications say, and how it was checked in the simulator. */
function check(all, measures) {
  const problems = []
  /** Rows that say something else than iOS does by itself, or a number of iOS, and nothing that shows it. */
  const unchecked = []
  /** Rows that speak of a device on which none of their proofs was taken. */
  const elsewhere = []
  /** Rows that rest on a page of Apple without the sentence that says it. */
  const unquoted = []
  for (const { name, decisions, taken } of all) {
    const rows = [
      // What the user decided is no claim about iOS, and a fault of iOS names the example that shows it.
      ...decisions.map((one) => ({ ...one, says: `${one.item} ${one.ours}`, needs: ['Apple 規範', '從 iOS 推導'].includes(one.basis) })),
      ...taken.map((one) => ({ ...one, says: one.value, needs: needsProof(one) })),
    ]
    for (const { item, says, needs, proofs, basis, source } of rows) {
      const about = `${name}｜${item}`
      const examples = basis === 'iOS 壞掉' ? [...source.matchAll(/iosfaults-[\w-]+/g)].map(([what]) => ({ kind: '畫面', what })) : []
      const shown = [...proofs, ...examples]
      const unseen = shown.length === 0 || proofs.some(({ kind }) => kind === '模擬器量不到') ? [] : unseenDevices(`${item} ${says}`, shown.flatMap(devicesOfProof))
      if (unseen.length > 0) elsewhere.push({ name, text: `${about}：說的是 ${unseen.join('、')}，${shown.map(({ what }) => what).join('、')} 不是在那裡拿的` })
      // A screen of Apple shows how something looks. How long it is has to be measured.
      const isOnlySeen = proofs.every(({ kind }) => kind === '畫面')
      if (needs && (proofs.length === 0 || (isOnlySeen && numbersIn(says).length > 0))) unchecked.push({ name, text: about })
      if (basis === 'Apple 規範' && !/「[^」]+」/.test(source)) unquoted.push({ name, text: about })
      for (const { kind, what } of proofs) {
        if (!what) problems.push({ name, text: `${about}：「${kind}：」後面沒有字` })
        else if (kind === '測試' && !hasTest(what)) problems.push({ name, text: `${about}：沒有 ${what} 這個 UI 測試` })
        else if (kind === '畫面' && !hasScreen(what)) problems.push({ name, text: `${about}：沒有 ${what} 這個 Apple 的畫面` })
        else if (kind === '實測') {
          const measure = measures.find(({ id }) => id === what)
          if (!measure) problems.push({ name, text: `${about}：沒有 ${what} 這個量法` })
          const lengths = measure?.results.flatMap(({ ours }) => (/^-?[\d.]+%?$/.test(ours) ? [Math.abs(parseFloat(ours))] : [])) ?? []
          const numbers = numbersIn(says)
          if (lengths.length > 0 && numbers.length > 0 && !numbers.some((number) => lengths.some((one) => Math.abs(one - number) <= 0.5))) {
            problems.push({ name, text: `${about}：規格寫 ${numbers.join('、')}，${what} 量到 ${[...new Set(lengths)].join('、')}` })
          }
        }
      }
    }
  }
  return { problems, unchecked, elsewhere, unquoted }
}

/** How far a button is from the right and the bottom of the screen, where XCUITest gives the app on its side. */
function toTheEdgesOfAnOpenDuo() {
  const source = mkdtempSync(join(tmpdir(), 'measured-'))
  try {
    mkdirSync(join(source, 'system-screens-duo'))
    const button = { type: 'Button', label: '傳送', frame: [795, 603, 50, 44] }
    const page = { screen: [0, 0, 951, 669], system: { type: 'Application', frame: [0, 0, 669, 951], children: [button] } }
    writeFileSync(join(source, 'system-screens-duo/open.json'), JSON.stringify(page))
    const end = { example: 'system-screens', screen: 'open', from: 'Application', to: 'Button(傳送)' }
    return measureAll(['inset-right', 'inset-bottom'].map((what) => ({ what, ios: end, ours: end })), source)
      .map(({ results }) => results[0]?.ours)
  } finally {
    rmSync(source, { recursive: true })
  }
}

function selftest() {
  const { id } = readMeasures()[0]
  const link = '[Lists](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)「one sentence」'
  const row = (ours, basis) => {
    const text = `層級：**自製**\n\n## 不是 iOS 給的\n\n| 項目 | 我們的 | iOS | 為什麼 | 依據 |\n|---|---|---|---|---|\n| 名稱 | ${ours} | 沒有 | 清楚 | ${basis} |`
    const found = check(readNotNative([{ name: 'Example', text }], components), [{ id, results: [{ ours: '16' }] }])
    return Object.entries(found).filter(([, list]) => list.length > 0).map(([kind]) => kind).join()
  }
  const cases = [
    ['', '離邊 16', `Apple 規範：${link}；實測：${id}`],
    ['', 'iPad 上照放', `Apple 規範：${link}；畫面：\`system-screens-calendar\``],
    ['', 'iOS 26.0 到 27.0 放在下面', `Apple 規範：${link}；實測：${id}`],
    ['', 'iPhone Duo 上一樣', `Apple 規範：${link}；測試：testNameStandsOnce`],
    ['', '藍色', '使用者：主色'],
    ['unchecked', '放在下面', `Apple 規範：${link}`],
    ['unchecked', '放在下面', `從 iOS 推導：${link}`],
    ['unchecked', '離邊 16', `Apple 規範：${link}；畫面：\`system-screens-calendar\``],
    ['elsewhere', 'iPad 上照放', `Apple 規範：${link}；畫面：\`system-screens-history\``],
    ['elsewhere', 'iPhone Duo 上一樣', `Apple 規範：${link}；測試：testWrittenNameStandsOnce`],
    ['problems', '離邊 24', `Apple 規範：${link}；實測：${id}`],
    ['problems', '放在下面', `Apple 規範：${link}；畫面：\`calendar-nothing\``],
  ]
  for (const [expected, ours, basis] of cases) assert.equal(row(ours, basis), expected, `${ours}｜${basis}`)
  assert.deepEqual(toTheEdgesOfAnOpenDuo(), [106, 22], '打開的 iPhone Duo，到螢幕右邊和下面的距離')
  console.log(`自我檢查：${cases.filter(([expected]) => !expected).length} 種對的沒事，沒有驗證、在別的裝置上驗證和不對的都找到`)
}

if (process.argv.includes('--selftest')) {
  selftest()
  process.exit()
}

const measures = measureAll(readMeasures(), recorded)
const written = specifications()
const all = readNotNative(written, components)
const { problems, unchecked, elsewhere, unquoted } = check(all, measures)

console.log(inOneLine(all.filter(({ name }) => isWanted(name)), Object.fromEntries(measures.map((one) => [one.id, one]))))
const print = (title, lines) => lines.length > 0 && console.log([`\n${title}：${lines.length} 項`, ...lines.map((line) => `  ${line}`)].join('\n'))
const mine = measures.filter(({ component }) => isWanted(component))
print('量過的', mine.map(({ component, id, pair, results }) =>
  [`${component}｜${id}｜${pair}`, ...results.map(({ place, ios, ours, isSame }) => `${place} iOS ${ios}、我們 ${ours}${isSame ? '' : '  ✗'}`)].join('｜')))
const missing = [...new Set(mine.flatMap((one) => one.missing))]
print('還沒有錄影', missing)
const named = new Set(written.flatMap(({ text }) => text.match(/[a-z][a-z0-9-]+/g)))
const unused = mine.filter(({ id }) => !named.has(id)).map(({ component, id }) => `${component}｜${id}`)
print('規格沒有提到的量法', unused)
const open = unchecked.filter(({ name }) => isWanted(name)).map(({ text }) => text)
print('還沒有在模擬器驗證的', open)
const withoutSentence = unquoted.filter(({ name }) => isWanted(name)).map(({ text }) => text)
print('沒有引用 Apple 那一句的', withoutSentence)
// VoiceOver reads only what was typed when a field has no name, and reads twice a name that is given twice. A page
// without anything of ours shows what iOS does, and iOS takes no name for a field in an alert.
const flat = (node) => node.type === 'Alert' ? [] : [node, ...(node.children ?? []).flatMap(flat)]
const isNamedOnce = (label) => label && new Set(label.split('、')).size === label.split('、').length
const nameless = [...new Set(recordings.filter(({ component }) => isWanted(component)).flatMap(({ name, graph }) =>
  Object.keys(graph.nodes).map((id) => join(recorded, name, `${id}.json`)).filter((file) => existsSync(file))
    .map((file) => readJson(file)).filter(({ own }) => own.length > 0)
    .flatMap(({ system }) => flat(system))
    .filter(({ type, label, value }) => ['TextField', 'SecureField'].includes(type) && value && !isNamedOnce(label))
    .map(({ value }) => `${name}｜${value.replaceAll('\n', ' ').slice(0, 20)}`)))]
print('填了字卻沒有名稱、或名稱讀兩次的欄位', nameless)
const isOfOurApp = (name) => !name.startsWith('system-screens')
const wrong = [
  ...mine.flatMap(({ component, id, faults }) => faults.map((fault) => `${component}｜${id}：${fault}`)),
  ...[...problems, ...elsewhere].filter(({ name }) => isWanted(name)).map(({ text }) => text),
]
print('不對的', wrong)
if (wrong.length > 0 || ((needsAll || isRelease) && missing.some(isOfOurApp)) || (isRelease && unused.length + open.length + withoutSentence.length + nameless.length > 0)) process.exitCode = 1
