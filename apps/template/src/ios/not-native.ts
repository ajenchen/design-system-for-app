// What in the library does not come from iOS, read from the section 「不是 iOS 給的」 of the specifications. The page
// (pages/not-native) and scripts/ios/not-native.mjs both use this file, so they cannot differ.
//
// Every row needs a basis (「依據」), and only four count. Which ones and why: docs/ios-component.md「依據怎麼寫」.
import { exampleName, faultSet, isProof, isRepair, type Component } from './graph.ts'

const heading = '不是 iOS 給的'
const columns = ['項目', '我們的', 'iOS', '為什麼', '依據']
const sentence = '全部是 iOS 給的。'
/** Which job somebody does there, and where iOS has the same one. scripts/ios/same-job.mjs reads it. */
export const jobHeading = '在 iOS 哪裡做同一件事'

/** What a component is made of, the most of our own first. */
export const levels = ['自製', '原生加固定組法', '原生']

/** What a difference can rest on. */
const bases = ['Apple 規範', '從 iOS 推導', '使用者', 'iOS 壞掉'] as const
type Basis = (typeof bases)[number]
/** The words of the user allow these, nothing near them. */
export const allowedByUser = ['分類色', '狀態色', '主色', '一列的排法', '標籤的樣子和位置', '固定的一排離卡片的距離']

/**
 * How a basis was checked in the simulator: measured, tried in a UI test, seen on a recorded screen that iOS draws alone, or
 * why none of that is possible. A specification says it at the end of the basis, with `；` between several. 「位置」 proves
 * nothing: it says where iOS has the same thing, and whether ours stands there as well.
 */
export type Proof = { kind: '實測' | '測試' | '畫面' | '模擬器量不到' | '位置'; what: string }

/** The basis without the proofs, and the proofs. The measures of one proof have `、` between them; a sentence behind them belongs to the basis. */
export function proofOf(text: string): { text: string; proofs: Proof[] } {
  const start = text.search(/(實測|測試|(?<!的)畫面|模擬器量不到|(?<=；)位置)：/)
  if (start < 0) return { text, proofs: [] }
  const parts = text.slice(start).replace(/。$/, '').split(/；(?=(?:實測|測試|畫面|模擬器量不到|位置)：)/).map((part) => {
    const [, kind, says] = /^(.+?)：(.*)$/s.exec(part.trim()) ?? []
    if (['模擬器量不到', '位置'].includes(kind)) return { kind, names: [says], more: [] }
    const [, names, more] = /^([^；。]*)[；。]?(.*)$/s.exec(says)!
    return { kind, names: names.split('、'), more: [more] }
  })
  return {
    text: [text.slice(0, start).replace(/[。；，、\s]+$/, ''), ...parts.flatMap(({ more }) => more)].filter(Boolean).join('；'),
    proofs: parts.flatMap(({ kind, names }) => names.map((one) => ({ kind: kind as Proof['kind'], what: one.trim().replace(/^`|`$/g, '') }))),
  }
}

type Decision = {
  item: string
  ours: string
  /** What iOS has. Without it, iOS has nothing. */
  native?: string
  /** What else there is to say when iOS has nothing. */
  ios: string
  why: string
  /** The kind of the basis. Without it, there is none that counts. */
  basis?: Basis
  /** The basis as the specification says it, without how it was checked. */
  source: string
  proofs: Proof[]
}
/** A row of 「從 iOS 拿的」: what it is, where iOS has it and how much it is. */
type Taken = { item: string; source: string; value: string; proofs: Proof[] }
export type NotNative = {
  name: string
  level: string
  decisions: Decision[]
  taken: Taken[]
  /** The text beside the table: what iOS gives, or why it is like that. */
  note: string
  /** What the specification has to say differently before everything of it can be shown. */
  problems: string[]
  /** The rows that do not say where iOS has the same thing. */
  placeless: string[]
  /** The rows that have no basis that counts, and what is wrong with it. */
  unfounded: string[]
}

/** 自製, 原生加固定組法 or 原生: the first paragraph of every specification says it. */
export const levelIn = (spec: string) => /層級：\*\*(.+?)\*\*/.exec(spec)?.[1]

export const cellsOf = (line: string) =>
  line.replace(/^\||\|$/g, '').split(/(?<!\\)\|/).map((cell) => cell.trim().replaceAll('\\|', '|'))

type Known = {
  /** The examples that show where iOS is broken, by the names of their recordings. */
  faults: string[]
  /** The components that are not from iOS. */
  ours: string[]
}

export const isFromApple = (text: string) => /\]\(https:\/\/([a-z]+\.)?apple\.com\/[^)]+\)/.test(text)

/** What is wrong with the basis of a row, if anything. */
function doubt({ native, why, basis, source }: Decision, about: string, { faults, ours }: Known) {
  if (!source) return '沒寫依據'
  if (basis === '使用者') return allowedByUser.includes(about) ? '' : `使用者沒有決定過「${about}」，只有${allowedByUser.join('、')}`
  if (/\bDS\b|figma|material design|ant design|polaris|atlassian|carbon|shadcn|設計檔|網頁版/i.test(`${why}，${about}`)) {
    return 'DS、設計檔和別家的設計系統只能參考，不能當理由'
  }
  if (`${why}${about}`.includes('AI 推導')) return '「AI 推導」不是依據'
  switch (basis) {
    case 'Apple 規範':
      return isFromApple(about) ? '' : '要有 Apple 那一頁的連結'
    case '從 iOS 推導': {
      if (!about) return '沒寫從 iOS 的什麼推導'
      const names = [...about.matchAll(/`([^`]+)`/g)].map(([, name]) => name).filter((name) => !ours.includes(name))
      return native === undefined || names.length > 0 || isFromApple(about) ? '' : 'iOS 有的東西，要寫出是從 iOS 的哪個元件或數值來的'
    }
    case 'iOS 壞掉': {
      if (native === undefined) return 'iOS 沒有的東西不會壞掉'
      const examples = about.split('、').map((name) => name.replaceAll('`', '').trim())
      const unknown = examples.filter((name) => !faults.includes(name))
      return unknown.length > 0 ? `沒有這個範例：${unknown.join('、') || '（沒寫）'}` : ''
    }
    default:
      return `依據只有這四種：${bases.join('、')}`
  }
}

/** 「位置」: 「不放東西」, or 「跟「訊息」一樣，在字的兩邊（`conversation-photo`）」, or 「跟「訊息」不一樣，…」 and why. */
const isPlace = (what: string) =>
  what === '不放東西' || /^跟.+?不一樣，.+/.test(what) || (/^跟.+?一樣，.+/.test(what) && (isFromApple(what) || /`[\w-]+`/.test(what)))

/**
 * A test shows that something can be tapped, not that it stands where iOS has it: so × and ✓ of a comment were both behind
 * the words for a day, with every check green. A measure shows the place. Everything else has to say it.
 */
function placeUnsaid({ basis, proofs }: Decision, about: string) {
  const isOfUs = basis === '從 iOS 推導' || (basis === '使用者' && about === '一列的排法')
  if (!isOfUs || proofs.some(({ kind }) => kind === '實測')) return false
  return !proofs.some(({ kind, what }) => kind === '位置' && isPlace(what))
}

function read(name: string, spec: string, known: Known): NotNative {
  const level = levelIn(spec) ?? ''
  const result: NotNative = { name, level, decisions: [], taken: [], note: '', problems: [], placeless: [], unfounded: [] }
  if (!levels.includes(level)) result.problems.push('沒寫層級')

  const sections = spec.split(/^## /m).map((section) => section.trim().split(/\s*\n\s*/))
  result.taken = sections.filter(([title]) => title === '從 iOS 拿的').flatMap((section) =>
    section.filter((line) => line.startsWith('|')).map(cellsOf).slice(2).map(([item, origin = '', value = '']) => {
      const { text: source, proofs } = proofOf(origin)
      return { item, source, value, proofs }
    }))
  // The page and the list for the user show the rows of the table only.
  result.problems.push(...sections.flatMap((section) => section.filter((line) => section[0] !== heading || !line.startsWith('|')))
    .filter((line) => line.includes('iOS 壞掉：')).map((line) => `「iOS 壞掉：」只寫在「${heading}」的表裡：${line.slice(0, 40)}`))
  const [lines, second] = sections.filter(([title]) => title === heading).map((section) => section.slice(1))
  if (!lines) return { ...result, problems: [...result.problems, `沒有「${heading}」這一段`] }
  if (second) return { ...result, problems: [...result.problems, `有兩段「${heading}」`] }
  if (lines.join('') === sentence) return result

  const [titles, , ...rows] = lines.filter((line) => line.startsWith('|')).map(cellsOf)
  if (![columns, columns.slice(0, -1)].some((known) => known.join() === titles?.join())) {
    return { ...result, problems: [...result.problems, `「${heading}」要有一張表，欄位是${columns.join('、')}，或只有一句「${sentence}」`] }
  }
  result.note = lines.filter((line) => !line.startsWith('|')).join('')
  for (const [item, ours, ios = '', why, basisCell = '', ...more] of rows) {
    const { text: source, proofs } = proofOf(basisCell)
    const [, answer, rest] = /^(有：|沒有)[，：。]?(.*)$/.exec(ios) ?? []
    if (!answer || !item || !ours || !why || more.length > 0) {
      result.problems.push(`看不懂這一列：${item}`)
      continue
    }
    const [, kind, about = ''] = /^(.+?)：(.*)$/.exec(source) ?? []
    const decision: Decision = { item, ours, why, source, proofs, ...(answer === '沒有' ? { ios: rest } : { ios: '', native: rest }) }
    if (bases.includes(kind as Basis)) decision.basis = kind as Basis
    const wrong = doubt(decision, about, known)
    if (wrong) {
      delete decision.basis
      result.unfounded.push(`${item}：${wrong}`)
    }
    if (placeUnsaid(decision, about)) result.placeless.push(item)
    result.decisions.push(decision)
  }
  return result
}

/** All components, those of our own first. */
export function readNotNative(specs: { name: string; text: string }[], components: Component[]) {
  const known = {
    faults: components.filter(({ component }) => component === faultSet)
      .flatMap((set) => set.examples.filter((one) => !isRepair(one) && !isProof(set, one)).map(({ id }) => exampleName(set.component, id))),
    ours: specs.filter(({ text }) => levelIn(text) !== '原生').map(({ name }) => name),
  }
  return specs.map(({ name, text }) => read(name, text, known)).sort((a, b) =>
    levels.indexOf(a.level) - levels.indexOf(b.level) || a.name.localeCompare(b.name))
}

/** The numbers in a text, without those in an address, a name or a version of iOS. */
export const numbersIn = (text: string) =>
  [...text.replace(/\]\([^)]*\)/g, ']').replace(/iOS [\d.]+(?: ?[到、] ?[\d.]+)*/g, '').matchAll(/(?<![\w.])\d+(?:\.\d+)?(?!\w)/g)].map(Number)

/** Whether Apple's own page says it. */
const isWritten = ({ source }: Taken) => /\]\(https:\/\/developer\.apple\.com/.test(source)
/** What the system decides at run time has no number in the specification, so there is nothing to prove. */
export const needsProof = (one: Taken) => numbersIn(one.value).length > 0 && !isWritten(one)

/** What scripts/ios/measures.mjs found, by the name of the measure. Without a recording there is nothing for it. */
type States = Record<string, { state: 'same' | 'different' | 'waiting' }>
const answers = {
  apple: 'Apple 寫明', measured: '模擬器量過', tried: '模擬器試過或看過', 'not-seen': '模擬器量不到',
  different: '跟 iOS 不一樣', waiting: '等錄影', open: '還沒驗證', user: '使用者決定', faults: 'iOS 壞掉等使用者決定',
}
type Answer = keyof typeof answers

/** How far a value got: the least that was reached counts. */
function proved(all: Proof[], states: States): Answer {
  const proofs = all.filter(({ kind }) => kind !== '位置')
  if (proofs.length === 0) return 'open'
  if (proofs.some(({ kind }) => kind === '模擬器量不到')) return 'not-seen'
  const measured = proofs.filter(({ kind }) => kind === '實測').map(({ what }) => states[what]?.state ?? 'waiting')
  if (measured.includes('different')) return 'different'
  if (measured.includes('waiting')) return 'waiting'
  return measured.length > 0 ? 'measured' : 'tried'
}
function answerOf({ basis, proofs }: Decision, states: States): Answer | undefined {
  if (!basis) return undefined
  const found = proved(proofs, states)
  if (basis === 'Apple 規範') return ['open', 'waiting', 'different'].includes(found) ? found : 'apple'
  return ({ '從 iOS 推導': found, 使用者: 'user', 'iOS 壞掉': 'faults' } as const)[basis]
}

/** The decisions by what they rest on, in the order in which a basis is looked for (docs/ios-component.md「依據怎麼寫」). */
const kinds: { id: string; title: string; meaning: string; answers: (Answer | undefined)[] }[] = [
  {
    id: 'apple', title: 'Apple 寫明的', answers: ['apple'],
    meaning: 'Apple 的文件對同一件事有明確的規定，直接照做，也在模擬器裡看過。',
  },
  {
    id: 'proved', title: '從 iOS 推導，模擬器驗證過的', answers: ['measured', 'tried'],
    meaning: 'Apple 沒有寫明，照 iOS 的元件和規則推出來，再跟 iOS 自己畫的放在模擬器裡比。每一項都有兩邊的數字、哪一個測試，或是 iOS 自己的哪個畫面。',
  },
  {
    id: 'not-seen', title: '從 iOS 推導，模擬器量不到的', answers: ['not-seen'],
    meaning: '模擬器裡沒有那個 app 或那個硬體，所以沒有驗證過。每一項都寫著為什麼。',
  },
  {
    id: 'open', title: '還沒在模擬器裡驗證的', answers: ['open', 'waiting', 'different'],
    meaning: '還沒跟模擬器裡的 iOS 比過，或是比出來不一樣、還沒改好。',
  },
  {
    id: 'user', title: '使用者決定的', answers: ['user'],
    meaning: '只有分類色、狀態色、主色、一列的排法、標籤的樣子和位置，還有固定的一排離卡片的距離。',
  },
  {
    id: 'faults', title: 'iOS 壞掉，等使用者決定的', answers: ['faults'],
    meaning: 'iOS 有，但是看不清楚、按不到或會閃退。每一項都用只有 iOS 程式的範例證明，等使用者決定要不要這樣改。',
  },
  { id: 'unfounded', title: '沒有依據的', answers: [undefined], meaning: '這些不能留在元件庫裡。' },
]
export type Group = (typeof kinds)[number] & { count: number; components: NotNative[] }

/** Every group with the components that have something in it. */
export const groupsOf = (all: NotNative[], states: States): Group[] =>
  kinds.map((kind) => {
    const components = all.map((one) => ({ ...one, decisions: one.decisions.filter((decision) => kind.answers.includes(answerOf(decision, states))) }))
      .filter(({ decisions }) => decisions.length > 0)
    return { ...kind, components, count: components.reduce((sum, { decisions }) => sum + decisions.length, 0) }
  })

/** Everything that has a basis or a number, in one line: what it rests on and how much of it was checked. */
export function inOneLine(all: NotNative[], states: States) {
  const found = all.flatMap(({ decisions, taken }) => [
    ...decisions.map((one) => answerOf(one, states)),
    ...taken.filter(({ value, proofs }) => proofs.length > 0 || numbersIn(value).length > 0)
      .map((one) => (one.proofs.length === 0 && isWritten(one) ? 'apple' : proved(one.proofs, states))),
  ]).filter((one) => one !== undefined)
  const counts = (Object.keys(answers) as Answer[]).map((kind) => ({ kind, count: found.filter((one) => one === kind).length }))
  return `共 ${found.length} 項：${counts.filter(({ count }) => count > 0).map(({ kind, count }) => `${answers[kind]} ${count}`).join('、')}`
}

/** Nothing in it was decided by us. */
export const isAllNative = ({ decisions, problems }: NotNative) => decisions.length + problems.length === 0
