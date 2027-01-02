#!/usr/bin/env node
// Checks what the specifications say about iOS against the simulator: measures what `<Name>.measures.json` names on
// something that iOS draws and on ours, and prints both. How to write a measure and a basis: docs/ios-component.md「measures.json」.
//
//   node scripts/ios/measured.mjs [component …] [--recordings=folder] [--complete]     (default: build/recordings)
//   node scripts/ios/measured.mjs --release                                            what is only listed fails as well
//   node scripts/ios/measured.mjs --selftest                                           rows that are right, and broken ones
//
// It fails when ours differs, when a thing is not where the measure says, when what should be from iOS is ours, when iOS is
// no longer broken where we do it another way (`still` in IOSFaults.examples.json), and when a
// specification says another number, also outside its tables, or a name that does not exist, or speaks of a device on which
// nothing was looked at.
// What nobody recorded yet fails only with --complete, before a release and on main, when GitHub keeps it: `isKept`.
import assert from 'node:assert/strict'
import { existsSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, resolve } from 'node:path'
import { inOneLine, needsProof, numbersIn, readNotNative } from '../../apps/template/src/ios/not-native.ts'
import { devices, faultSet } from '../../apps/template/src/ios/graph.ts'
import { bottom, flat, toRect } from './boxes.mjs'
import { components, isKept, needsAll, recordings } from './definitions.mjs'
import { measureAll, measureFaults, readMeasures } from './measures.mjs'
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
        else if (kind === '測試' && !hasTest(what)) problems.push({ name, text: `${about}：沒有 ${what} 這個測試` })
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

/** What a recorded screen shows of distances: from a bar, a search field or a card to the next card, how high a bar is,
 * and on a page of ours the numbers that it writes because iOS answers them. Nothing when nobody recorded it. */
function distancesOn(name) {
  const files = Object.values(devices).flatMap(({ suffix }) => [`system-screens${suffix}/${name}`, `${name}${suffix}/standard`, `${name}${suffix}/largest`])
    .map((file) => join(recorded, `${file}.json`)).filter((file) => existsSync(file))
  return files.length === 0 ? undefined : files.flatMap((file) => {
    const all = flat(readJson(file).system)
    const places = (...types) => all.filter(({ type, frame }) => types.includes(type) && frame[3] > 0).map(({ frame }) => toRect(frame))
    const next = places('NavigationBar', 'SearchField', 'Cell').map((one) => Math.min(...places('Cell').map(({ y }) => y - bottom(one)).filter((gap) => gap > -0.5)))
    const written = file.includes('system-screens') ? [] : all.flatMap(({ label }) => (/^\d+$/.test(label ?? '') ? [Number(label)] : []))
    return [...next, ...places('NavigationBar').map(({ height }) => height), ...written]
  })
}

/** The distances and sizes that a specification writes outside its two tables: numbers without a unit, where a clause ends.
 * Each has to be measured by what is named with it, else beside it, else stand in the tables or measures of the same file. */
function unfounded(written, all, measures, distances) {
  const lengths = ({ results }) => results.flatMap(({ ios, ours }) => [ios, ours].map((one) => Math.abs(parseFloat(one))))
  const measured = new Map(measures.map((one) => [one.id, one.results.length > 0 ? lengths(one) : undefined]))
  const pages = new Set(recordings.map(({ page }) => page))
  const inFile = (name) => [
    ...all.filter((one) => one.name === name).flatMap(({ decisions, taken }) => numbersIn(JSON.stringify([decisions, taken]))),
    ...measures.filter(({ component }) => component === name).flatMap(({ id }) => measured.get(id) ?? [undefined]),
  ]
  const namedIn = (text) => [
    ...[...text.matchAll(/[a-z][a-z0-9]*(?:-[a-z0-9]+)+/g)].flatMap(([one]) => (measured.has(one) ? measured.get(one) : pages.has(one) || hasScreen(one) ? distances(one) : []) ?? [undefined]),
    ...written.filter(({ name }) => text.includes(`${name} 規格`) || text.includes(`見 ${name}`)).flatMap(({ name }) => inFile(name)),
  ]
  return written.flatMap(({ name, text }) => {
    let [section, above, isCode] = ['', '', false]
    return text.split('\n').flatMap((line, index) => {
      if (line.startsWith('```')) isCode = !isCode
      if (line.startsWith('## ')) section = line.slice(3)
      if (!line.startsWith('|') && line) above = line
      if (isCode || ['不是 iOS 給的', '從 iOS 拿的'].includes(section) || line.includes('模擬器量不到')) return []
      const plain = line.replace(/\]\([^)]*\)/g, ']').replace(/「[^」]*」|iOS [\d.]+(?: ?[到、] ?[\d.]+)*/g, '').replace(/`[^`]*[^`a-z0-9-][^`]*`/g, '')
      return [...plain.matchAll(/(?<![\w.,/:-]|第 ?)(\d+(?:\.\d+)?)(?= ?(?:[，、；：。（）|×]|$|到\d))(?: ?（([^）]*)）)?/g)].flatMap(([, number, own = '']) => {
        const known = [namedIn(own), namedIn(above === line ? line : `${above} ${line}`), inFile(name)].find((one) => one.length > 0) ?? []
        // What is not recorded yet says nothing.
        return known.some((one) => one === undefined || Math.abs(one - number) <= 0.5) ? [] : [{ name, text: `${name}.spec.md:${index + 1}：${number} 沒有出處，${line.slice(0, 40)}…` }]
      })
    })
  })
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

/** How many faults and missing screens it finds where a button of iOS is lost: `iOS` and `ours` are what the two pages show. */
function ofFaults(iOS, ours, still = { what: 'count', under: 1, from: 'Button(刪除)' }) {
  const source = mkdtempSync(join(tmpdir(), 'measured-'))
  try {
    for (const [name, children] of Object.entries({ 'iosfaults-lost': iOS, 'iosfaults-lost-ours': ours }).filter(([, children]) => children)) {
      mkdirSync(join(source, name))
      const page = { screen: [0, 0, 402, 874], system: { type: 'Application', frame: [0, 0, 402, 874], children } }
      writeFileSync(join(source, name, 'standard.json'), JSON.stringify(page))
    }
    const [{ faults, missing }] = measureFaults({ examples: [{ id: 'lost', still }, { id: 'lost-ours' }] }, source)
    return [faults.length, missing.length]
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
  const [button, edge] = [[{ type: 'Button', label: '刪除', frame: [300, 100, 60, 44] }], { what: 'inset-right', over: 50, from: 'Application', to: 'Button(刪除)' }]
  for (const [what, found, ...given] of [
    ['iOS 還是壞的', [0, 0], [], button], ['iOS 修好了', [1, 0], button, button], ['我們的也壞了', [1, 0], [], []], ['沒有錄', [0, 1], undefined, button],
    ['超過才算壞', [1, 0], button, button, edge], ['找不到要量的', [1, 0], [], button, edge], ['不錄這一頁的裝置', [1, 0], [], button, { ...edge, on: ['duo'] }],
  ]) assert.deepEqual(ofFaults(...given), found, what)
  const wrongOutside = (line, results = [{ ios: '35', ours: '35' }]) =>
    unfounded([{ name: 'Example', text: `## 怎麼排\n\n${line}` }], [], [{ id, component: 'Example', results }], () => [18]).length
  for (const [line, number] of [[`卡片離上一張卡片 35，最大字級也是（實測：${id}）`, 35], [`離多遠（實測：${id}）：\n\n| 小標題 | 35；捲動時不變 |`, 35], ['「關於本機」18（`settings-about`）', 18]]) {
    assert.equal(wrongOutside(line), 0, line)
    assert.equal(wrongOutside(line.replace(number, number + 7)), 1, `${line}，寫成 ${number + 7}`)
  }
  assert.equal(wrongOutside('第5張圖，40個，iOS 26.0 到 27.0，4.5:1，`spacing: 8`'), 0, '不是距離的數字')
  assert.equal(wrongOutside('卡片離上一張卡片 42', []), 0, '還沒有錄影，不知道對不對')
  console.log(`自我檢查：${cases.filter(([expected]) => !expected).length} 種對的沒事，沒有驗證、在別的裝置上驗證和不對的都找到；iOS 修好了會說`)
}

if (process.argv.includes('--selftest')) {
  selftest()
  process.exit()
}

const measures = measureAll(readMeasures(), recorded)
const written = specifications()
const all = readNotNative(written, components)
const { problems, unchecked, elsewhere, unquoted } = check(all, measures)
problems.push(...unfounded(written, all, measures, distancesOn))

console.log(inOneLine(all.filter(({ name }) => isWanted(name)), Object.fromEntries(measures.map((one) => [one.id, one]))))
const print = (title, lines) => lines.length > 0 && console.log([`\n${title}：${lines.length} 項`, ...lines.map((line) => `  ${line}`)].join('\n'))
const mine = measures.filter(({ component }) => isWanted(component))
print('量過的', mine.map(({ component, id, pair, results }) =>
  [`${component}｜${id}｜${pair}`, ...results.map(({ place, ios, ours, isSame }) => `${place} iOS ${ios}、我們 ${ours}${isSame ? '' : '  ✗'}`)].join('｜')))
const broken = components.filter(({ component }) => component === faultSet).flatMap((set) => measureFaults(set, recorded)).filter(({ usedBy }) => usedBy.some(isWanted))
print('iOS 還是壞的', broken.map(({ id, what, values }) => [id, what, ...values].join('｜')))
const missing = [...new Set([...mine, ...broken].flatMap((one) => one.missing))]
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
const outsideAlerts = (node) => node.type === 'Alert' ? [] : [node, ...(node.children ?? []).flatMap(outsideAlerts)]
const isNamedOnce = (label) => label && new Set(label.split('、')).size === label.split('、').length
const nameless = [...new Set(recordings.filter(({ component }) => isWanted(component)).flatMap(({ name, graph }) =>
  Object.keys(graph.nodes).map((id) => join(recorded, name, `${id}.json`)).filter((file) => existsSync(file))
    .map((file) => readJson(file)).filter(({ own }) => own.length > 0)
    .flatMap(({ system }) => outsideAlerts(system))
    .filter(({ type, label, value }) => ['TextField', 'SecureField'].includes(type) && value && !isNamedOnce(label))
    .map(({ value }) => `${name}｜${value.replaceAll('\n', ' ').slice(0, 20)}`)))]
print('填了字卻沒有名稱、或名稱讀兩次的欄位', nameless)
const wrong = [
  ...mine.flatMap(({ component, id, faults }) => faults.map((fault) => `${component}｜${id}：${fault}`)),
  ...broken.flatMap(({ id, faults }) => faults.map((fault) => `${id}：${fault}`)),
  ...[...problems, ...elsewhere].filter(({ name }) => isWanted(name)).map(({ text }) => text),
]
print('不對的', wrong)
if (wrong.length > 0 || ((needsAll || isRelease) && missing.some(isKept)) || (isRelease && unused.length + open.length + withoutSentence.length + nameless.length > 0)) process.exitCode = 1
