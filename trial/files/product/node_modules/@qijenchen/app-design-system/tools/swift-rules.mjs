// What nobody may do in Swift, because iOS or a component of the library does it: for the library itself (ios:not-native)
// and for a product (app-design-system check). Each finds lines: `{ file, index, fault }`, the first line is 0.
//
// `isProven(lines, index)` and `hasReason(lines, index)` say whether something allows this line.

import { bare } from './library-calls.mjs'

export const lineAt = (text, at) => text.slice(0, at).split('\n').length - 1

/** The code between the brace that ends at `start` and the one that closes it. */
export function blockAt(text, start) {
  let depth = 1
  let end = start
  while (depth > 0 && end < text.length) depth += { '{': 1, '}': -1 }[text[end++]] ?? 0
  return text.slice(start, end - 1)
}

// ── Rows ───────────────────────────────────────────────────────────────────────────────────────────────────────────────

const lines = [
  /\b(?:HStack|HStackLayout|GridRow)\(\s*alignment:/,
  /\balignmentGuide\((?!\s*\.listRowSeparator)/,
  /\bbaselineOffset\(/,
  /\.offset\(/,
]
const list = /(?:^|[^\w.])(?:List|Form|Section)\s*(?:\(|$)/
const words = /\b(?:\w*Text|Label|LabeledContent|TextField|\w*Row|\w*Name)\(/

/** Shapes that lie over each other, without a word among them, have nothing to line up. */
const drawing = /\b(?:Circle|Ellipse|Rectangle|Capsule|Path|Canvas)\b/

/** Everything between braces: what stands before them, the lines they begin and end in, and those around it. */
function blocksOf(code) {
  const blocks = []
  const open = []
  let start = 0
  let index = 0
  for (let at = 0; at < code.length; at += 1) {
    if (code[at] === '{') open.push({ opener: code.slice(start, at).trim(), at, from: index, around: [...open] })
    else if (code[at] === '}' && open.length > 0) {
      const block = open.pop()
      blocks.push({ ...block, to: index, inner: code.slice(block.at, at) })
    }
    if ('{};'.includes(code[at]) || (code[at] === '\n' && !/[(,]\s*$/.test(code.slice(start, at)))) start = at + 1
    if (code[at] === '\n') index += 1
  }
  return blocks
}

/** Rows that somebody lines up by hand: the line and what is wrong with it. */
function byHand(text, isProven) {
  const all = text.split('\n')
  const code = bare(text)
  const blocks = blocksOf(code)
  const layouts = [...code.matchAll(/\b(?:let|var)\s+(\w+)[^\n{=]*[={][^;]{0,160}?\bHStackLayout\b/g)].map(([, name]) => name)
  const besideEachOther = new RegExp(`(?:^|[^\\w.])(?:${['HStack(?:Layout)?', ...layouts].join('|')})\\b`)
  const rows = blocks.filter(({ opener }) => besideEachOther.test(opener))
  const found = new Map()
  const add = (index, fault, row) => {
    if (!found.has(index) && !isProven(all, index) && !(row && isProven(all, row.from))) found.set(index, fault)
  }
  code.split('\n').forEach((line, index) => {
    const type = blocks.find(({ around, from, to }) => around.length === 0 && from <= index && index <= to)
    const isDrawing = /\.offset\(/.test(line) && drawing.test(type?.inner) && !words.test(type?.inner)
    if (lines.some((one) => one.test(line)) && !isDrawing) add(index, '自己對齊')
    const row = rows.find(({ from, to }) => from <= index && index <= to)
    if (row && /\.padding\(\.(?:top|bottom)\b/.test(line)) add(index, '自己推開', row)
  })
  for (const row of rows) {
    if (row.around.some(({ opener }) => list.test(opener)) && words.test(row.inner)) add(row.from, '清單裡自己排的一列')
  }
  return [...found].map(([index, fault]) => ({ index, fault })).toSorted((a, b) => a.index - b.index)
}

/** What a row says to its list. */
const toTheList = /\.listRow[A-Z]\w*(?=\()/g

/** Where a call ends that begins here: after its arguments and all blocks behind them. */
export function endOfCall(code, start) {
  let end = start
  for (let next; (next = /^(?:[^\S\n]*\(|\s*(?:\w+:\s*)?\{)/.exec(code.slice(end)));) {
    let depth = 1
    for (end += next[0].length; depth > 0 && end < code.length; end += 1) {
      if ('({['.includes(code[end])) depth += 1
      else if (')}]'.includes(code[end])) depth -= 1
    }
  }
  return end
}

/** The views that are a row and tell the list something: their name, and the functions of their own. */
const rowsThatTell = (files) => files.flatMap(({ text }) => blocksOf(bare(text)).flatMap(({ opener, around, inner }) => {
  const name = around.length === 0 && /\bstruct (\w+)[^{]*:[^{]*\bView\b/.exec(opener)?.[1]
  const isRow = name && inner.search(toTheList) >= 0 && !/(?:^|[^\w.])(?:List|Form)\s*[({]/.test(inner)
  return isRow ? [{ name, own: [...text.matchAll(/\bfunc (\w+)/g)].map(([, one]) => one) }] : []
}))

/** What follows something said to the list, or a row that says it: the line and what stands there. */
function notLast(text, rows, isProven) {
  const code = bare(text)
  const lines = text.split('\n')
  const calls = [
    ...[...code.matchAll(toTheList)].map((call) => ({ call, own: [] })),
    ...rows.flatMap(({ name, own }) => [...code.matchAll(new RegExp(`(?<![\\w.])${name}(?=\\s*[({])`, 'g'))].map((call) => ({ call, own }))),
  ]
  return calls.flatMap(({ call, own }) => {
    const end = endOfCall(code, call.index + call[0].length)
    const next = /^\s*\.(\w+)/.exec(code.slice(end))
    if (!next || next[1].startsWith('listRow') || own.includes(next[1])) return []
    const index = code.slice(0, end + next[0].length).split('\n').length - 1
    return isProven(lines, index) ? [] : [{ index, fault: `.${next[1]} 接在 ${call[0].replace('.', '')} 後面，清單就看不到它` }]
  })
}

// ── What stands beside 還原 ────────────────────────────────────────────────────────────────────────────────────────────

const itemOfBar = /\bToolbarItem(?:Group)?\b(?!\s*\(\s*(?:id:[^,()]*,\s*)?placement:\s*\.(?!automatic\b))/g

/** What builds a part of a bar elsewhere: `var bar: some ToolbarContent { … }`, `struct End: ToolbarContent { … }`. */
const partsOfBars = (files) => files.flatMap(({ file, text }) => blocksOf(bare(text)).flatMap(({ opener, at, inner }) => {
  const name = /\b(?:(?:var|func)\s+(\w+)\b[^{]*\bsome ToolbarContent|struct\s+(\w+)\b[^{]*:[^{]*\bToolbarContent)\b[^{]*$/.exec(opener)?.slice(1).find(Boolean)
  return name ? [{ file, text, name, at, inner }] : []
}))

/** The code with everything between its braces left out, as long as before. */
function outside(code) {
  let depth = 0
  return code.replace(/[^\n]/g, (one) => {
    if (one === '}') depth -= 1
    const isOutside = depth === 0
    if (one === '{') depth += 1
    return isOutside ? one : ' '
  })
}

/** Items beside the button that have no place, and a `.toolbar` of the same page: where they are and what is wrong. */
function besideUndo({ file, text }, parts, isProven) {
  const code = bare(text)
  const found = new Map()
  const add = (one, at, fault) => {
    const lines = one.text.slice(0, at).split('\n')
    if (!isProven(one.text.split('\n'), lines.length - 1)) found.set(`${one.file}:${lines.length}`, { file: one.file, index: lines.length - 1, fault })
  }
  const look = (one, seen) => {
    for (const { index } of one.inner.matchAll(itemOfBar)) add(one, one.at + index, '在「還原」旁邊，沒有寫 `placement: .topBarTrailing`，iOS 會把它排到前面')
    for (const [name] of one.inner.matchAll(/(?<![\w.])[A-Za-z]\w*\b/g)) {
      const part = parts.find((other) => other.name === name && (other.file === one.file || /^[A-Z]/.test(name)) && !seen.includes(other))
      if (part) look(part, [...seen, part])
    }
  }
  for (const { index: at, 0: name } of code.matchAll(/\.undoButton(?=\s*\()/g)) {
    look({ file, text, at, inner: code.slice(at, endOfCall(code, at + name.length)) }, [])
    const page = blocksOf(code).filter((one) => one.at < at && at < one.at + one.inner.length).toSorted((a, b) => b.at - a.at)[0]
    for (const { index } of page ? outside(page.inner.slice(1)).matchAll(/\.toolbar\s*(?:\{|\((?:id|content):)/g) : []) {
      add({ file, text }, page.at + 1 + index, '`.toolbar` 在 `.undoButton` 旁邊，iOS 會把「還原」排到最後面；寫進它的括號裡')
    }
  }
  return [...found.values()]
}

function itemsBesideUndo(files, isProven) {
  const parts = partsOfBars(files)
  return files.flatMap((file) => besideUndo(file, parts, isProven))
}

// ── What opens above a page ────────────────────────────────────────────────────────────────────────────────────────────

const opens = new Set([
  'sheet', 'fullScreenCover', 'popover', 'inspector', 'alert', 'confirmationDialog', 'confirmsDeletion', 'photosPicker', 'fileImporter',
  'fileExporter', 'quickLookPreview',
])
/** A section gives what follows it to each of its rows. Each of them opens the same sheet, and it is gone again at once. */
const openedByRows = (sources) => sources.flatMap(({ file, text }) => {
  const code = bare(text)
  return [...code.matchAll(/(?<![\w.])(?:Section|ForEach)(?=\s*[({])/g)].flatMap(({ index, 0: name }) => {
    const found = []
    let end = endOfCall(code, index + name.length)
    for (let next; (next = /^\s*\.(\w+)/.exec(code.slice(end)));) {
      end += next[0].length
      if (opens.has(next[1])) found.push({ file, index: lineAt(text, end), fault: `.${next[1]} 接在 ${name} 後面，每一列都會打開它，又馬上關掉；接在 List 後面` })
      end = endOfCall(code, end)
    }
    return found
  })
})

// ── What nobody sees ───────────────────────────────────────────────────────────────────────────────────────────────────

// A style of a control and a layout. A colour is a `ShapeStyle` and takes no room.
const style = /\bstruct (\w+)[^{]*:[^{]*\b(?:(?!Shape)\w+Style|Layout)\b/
const representable = /\bstruct (\w+)[^{]*:[^{]*\bUIView(?:Controller)?Representable\b/
/** Takes room, or gives it away, without being seen. */
const room = /\.(?:hidden\(\)|fixedSize\(|scaleEffect\()|\bmin(?:Width|Height): \.touchTarget\b/g
/** Alike wherever they stand, so each of them is compared once. */
const alike = /\.(contentShape|allowsHitTesting|onGeometryChange)\b/g
const names = (code) => new Set(code.match(/\b[a-zA-Z_]\w*/g))

/** What a page names, and what stands in that, but not inside of a component. */
function reachedFrom(named, blocks) {
  const inside = new Map()
  for (const { opener, around, inner } of blocks) {
    const type = /\b(?:struct|class|enum) (\w+)/.exec(opener)?.[1]
    const member = /\bextension\b/.test(around.at(-1)?.opener ?? '') && /\b(?:func|var) (\w+)/.exec(opener)?.[1]
    if (member || (type && !/\bpublic struct[^{]*:[^{]*\bView\b/.test(opener))) {
      inside.set(type ?? member, [...(inside.get(type ?? member) ?? []), ...names(inner)])
    }
  }
  const reached = new Set(named)
  for (const name of reached) for (const one of inside.get(name) ?? []) reached.add(one)
  return reached
}

/**
 * What lies around, behind or over a part of iOS, and is not compared with the same part alone. A copy that nobody saw
 * and that only kept the room of a button was 1.4 higher than the button.
 */
export function unseenAlone(library, recorder, page) {
  const all = library.map(({ file, text }) => ({ file, text, code: bare(text), blocks: blocksOf(bare(text)) }))
  const named = names(bare(page))
  const reached = reachedFrom(named, all.flatMap(({ blocks }) => blocks))
  const faults = all.flatMap(({ file, text, code, blocks }) => {
    const missing = (at, name, what, known = reached) => (known.has(name) ? [] : [{ file, index: lineAt(text, at), fault: `${what}，沒有跟少了它的同一樣東西比` }])
    const holder = (at) => {
      const around = blocks.filter((block) => block.at < at && at < block.at + block.inner.length).toSorted((a, b) => a.at - b.at)
      const [outer, member] = around
      return /\bextension\b/.test(outer?.opener) && /\bfunc (\w+)/.exec(member?.opener)?.[1] || /\b(?:struct|class|enum|extension) (\w+)/.exec(outer?.opener)?.[1]
    }
    return [
      ...blocks.flatMap(({ opener, at, inner }) => {
        const name = style.exec(opener)?.[1] ?? representable.exec(opener)?.[1]
        // What says how large it is takes its place itself, and a page of its own lies over nothing.
        const isSeen = representable.test(opener) && (/\bfunc sizeThatFits\(/.test(inner) || new RegExp(`\\.fullScreenCover\\([^{]*\\{\\s*${name}\\b`).test(code))
        return name && !isSeen ? missing(at, name, `\`${name}\` 看不見`) : []
      }),
      ...[...code.matchAll(room)].flatMap(({ index, 0: what }) => missing(index, holder(index), `\`${holder(index)}\` 裡的 \`${what.replace(/\($/, '()')}\``)),
      ...[...code.matchAll(alike)].flatMap(({ index, 1: what }) => missing(index, what, `\`.${what}\``, named)),
    ]
  })
  return faults.concat(recorder.flatMap(({ file, text }) => [...bare(text).matchAll(/\bfunc (spec\w*)\(/g)]
    .filter(([, name]) => !reached.has(name)).map(({ index, 1: name }) => ({ file, index: lineAt(text, index), fault: `\`.${name}\` 看不見，沒有跟少了它的同一樣東西比` }))))
}

// ── What a product takes from iOS or from the library ─────────────────────────────────────────────────────────────────

/** A distance that somebody chose, instead of one that iOS or the library keeps. */
export const distance = /spacing: -?[\d.]*[1-9]|\.padding\([^()]*(?<!\w)[1-9]/

/** A day and a time with a character between them that somebody wrote. English has a comma or a word there. */
export const dayAndTimeJoined = /(?:\bdayText|\.formatted)\([^\n]*(?:" *\+|\) *\\\()[^\n]*\.formatted\(date: \.omitted, time:/

const notForProducts = [
  [distance, '距離由 iOS 或元件留，不寫數字'],
  [/\b(?:Color|UIColor)\((?:red|hue|white|displayP3Red|\.sRGB\w*|\.displayP3|hex|")|#colorLiteral/, '顏色用 `ColorToken`、`Hue` 或 iOS 的系統色'],
  [/\bsystem(?:Font\(ofSize)?(?:\(size)?:|\bcustom\("|\bUIFont\(/, '字用 iOS 的文字樣式，不寫大小和字型'],
  [/\.shadow\(|\.cornerRadius\(|\.clipShape\(|\.glassEffect\(|\.background\(.*, in: /, '卡片、圓角、陰影和玻璃由 iOS 或元件決定'],
  [/\bstruct \w+[^{]*:[^{]*\b\w+Style\b|\.appearance\(\)/, '控制項的樣子由 iOS 決定，不自己做一種'],
  [/\bNavigationSplitViewVisibility\.automatic\b|\bcolumnVisibility: \.constant\(\.automatic\)/, '`.automatic` 少排一欄，打開的 iPhone Duo 看不到清單：寫 `.doubleColumn`'],
  [/\bicon: \{\s*Avatar\([^{}]*size: \.bar/, '標題列上人的照片直接放 `Avatar(…, size: .bar)`：包進 `Label`，iOS 只拿走裡面的圖，變成方的'],
  [/\b(?:WKWebView|WebView)\(/, '網頁包成 app，App Review 4.2 不收'],
  [dayAndTimeJoined, '日子和時間由 iOS 接在一起：用 `dayText(withTime: true)`'],
]
export const linesNotForProducts = (sources) => sources.flatMap(({ file, text }) => {
  const code = bare(text).split('\n')
  return text.split('\n').flatMap((line, index) => notForProducts
    // What stands in a string only counts where the rule asks for it.
    .filter(([rule]) => rule.test(code[index]) || (/"/.test(rule.source) && !/^\s*\/\//.test(line) && rule.test(line)))
    .map(([, fault]) => ({ file, index, fault })))
})

/** After a picture the keyboard is gone, and typing without it ends the walk on the Mac. */
export const typedByHand = (tests) => tests.flatMap(({ file, text }) => [...bare(text).matchAll(/\.typeText\(/g)]
  .map(({ index }) => ({ file, index: lineAt(text, index), fault: '拍過一張，鍵盤就不在了：打字用 `write("…")`，它會等輸入框準備好' })))

const saysNot = /不(?:寫|用|要|准|加)[^。；|\n]*/g
/** What a specification tells people to write: every name in its code, but for a sentence or a line that says not to. */
export const taughtBy = (specifications) => new Set(specifications.flatMap((text) => {
  const examples = [...text.matchAll(/^```swift\n([\s\S]*?)^```/gm)].map(([, code]) => code.split('\n').filter((line) => line.search(saysNot) < 0).join('\n').replace(/\/\/.*/g, ''))
  const said = [...text.replace(saysNot, '').matchAll(/`([^`\n]+)`/g)].map(([, code]) => code)
  return [...examples, ...said].flatMap((code) => [...code.matchAll(/\b[A-Za-z]\w+/g)].map(([name]) => name))
}))

/**
 * Whatever of iOS changes how something looks, and stands in no specification. The rules above know what somebody did wrong
 * once; this one finds what nobody has done yet. `look` are the names, `taught` those in the specifications.
 */
export const lookNotTaught = (sources, { look, taught, hasReason }) => {
  const own = new Set(sources.flatMap(({ text }) => [...bare(text).matchAll(/\b(?:struct|class|enum|func|typealias) (\w+)/g)].map(([, name]) => name)))
  const asks = new Set(look.filter((name) => !taught.has(name) && !own.has(name)))
  return sources.flatMap(({ file, text }) => {
    const lines = text.split('\n')
    const code = bare(text)
    return [...code.matchAll(/\.([a-z]\w*)\s*(?=[({])|(?<![\w.])([A-Z]\w*)\s*(?=[({<])|:[^{\n]*\b([A-Z]\w*)\b(?=[^{\n]*\{)/g)]
      .map((found) => ({ name: found[1] ?? found[2] ?? found[3], isModifier: Boolean(found[1]), index: lineAt(code, found.index) }))
      .filter(({ name, index }) => asks.has(name) && !hasReason(lines, index))
      .map(({ name, isModifier, index }) => ({ file, index, fault: `\`${isModifier ? '.' : ''}${name}\` 會改外觀，沒有一份規格教過：用元件，或在上一行寫 Apple 哪一頁這樣做` }))
  })
}

/** A view with the name of one of the library, or one that ends so and does not use it. */
export const madeAgain = (sources, libraryViews) => sources.flatMap(({ file, text }) => blocksOf(bare(text)).flatMap(({ opener, from, inner }) => {
  const name = /\bstruct (\w+)[^{]*:[^{]*\bView\b/.exec(opener)?.[1]
  const same = name && [...libraryViews].filter((view) => name.endsWith(view)).toSorted((a, b) => b.length - a.length)[0]
  return same && (name === same || !new RegExp(`\\b${same}\\b`).test(inner)) ? [{ file, index: from, fault: `元件庫有 \`${same}\`，不自己做一個` }] : []
}))

// ── What is wrong in every app, whatever it is about ──────────────────────────────────────────────────────────────────

/** The texts of the code stay, its comments are gone. */
const said = (text) => text.replace(/(^|\s)\/\/.*/g, (found) => ' '.repeat(found.length))
const filledIn = /\b(?:TextField\w*|TextEditor|SecureField|NumberField|Toggle|Picker|DatePicker|Stepper|Slider)\(/
const pressed = /\b(?:Button|Menu|Toggle|Picker|Link|TextField|\w*(?:Button|Composer|Bar))\b|\b(?:button|action)\b/

/** Each rests on one sentence of iOS and names no page: what stands in the code, and what iOS wants. */
const everywhere = [
  // Apple's own apps follow the size of the words, light and dark, and the width of every window.
  [/(?<!" "\)\.font\()\.system\(size: [\d.]+\b|(?<!\bvalue\w*\)?)\.lineLimit\(1\)(?!\s*\.(?:minimumScaleFactor|accessibilityShowsLargeContentViewer))|\bGridItem\(\.fixed\b|\.frame\(width: \d{3}/g, '大小寫死了：人把字調大、手機轉向或打開時不會跟著變'],
  [/(?<!\? |: |\w)(?:\b(?:UI)?Color)?\.black\b(?!\.opacity)|\.(?:background|fill|tint|listRowBackground)\((?:Color)?\.white\)/g, '顏色寫死了：深色時看不見。用 iOS 的系統色'],
  // What iOS does anyway needs no line, so whatever decided it is gone.
  [/\.(?:contentState\(\.ready|keyboardType\(\.default|opacity\(1(?:\.0)?|disabled\(false|hidden\(false|lineLimit\(nil|padding\([^()]*(?<![\w.])0(?:\.0)?)\)/g, '寫了跟沒寫一樣：決定它的條件不見了'],
  [/\.id\([^()\n]*\b(?:UUID\(|Date\(|random\()/g, '每畫一次就是新的一個：捲到哪裡、打到一半的字都會不見'],
  [/\b(?:minimum|leading|decrement)\w*: \{[^{}]*?"[^"]*\b(?:max|plus|forward)\b|\b(?:maximum|trailing|increment)\w*: \{[^{}]*?"[^"]*\b(?:min|minus|backward)\b/g, '符號和它的位置說相反的話'],
  [/\bTab\((?:"(?:新增|加入|建立|掃描|拍|登出|傳送)[^"]*"|[^()\n]*systemImage: "(?:plus|trash|checkmark|xmark|pencil|arrow\.|square\.and)[\w.]*")/g, '分頁是去哪裡，不是做什麼：動作放工具列'],
  [/\bButton\("(?:允許|不允許|確定|是|否|OK|Yes|No|點[^"]*|按[^"]*)"/g, '按鈕寫會發生什麼的動詞。「允許」只有 iOS 自己問的時候能寫'],
  [/(?<!bad: )"(?:[^"，。\n]{2,}(?:失敗|錯誤|無效|有誤)[。！]?|(?:哎呀|抱歉|請稍候|請輸入|是否|錯誤：|失敗：)[^"\n]*|載入中[^"\n]*|[^"\n]*(?:[（(#][A-Z]{1,3}-?\d{2,}[）)]|[一-龥] ?[（(]\d{3}[）)]|錯誤代?碼)[^"\n]*)"/g, '說發生什麼事和怎麼辦：Writing.spec.md「每個地方怎麼寫」'],
  // What somebody wrote or did is never gone without a word.
  [/\bcatch\b[^{}\n]*\{\s*\}|\btry\? (?:await )?(?:\w+\.)*(?:save|send|upload|submit|post|delete|update)\w*\(|\b(?:if|case|catch)\b[^{}\n]*\b(?:is(?:Lost|Offline)|\w*[fF]ailed|error|offline)\b[^{}\n]*[{:][^{}\n]*(?:\{[^{}\n]*){0,2}(?:\.remove\w*\b|\w+ = "")/g, '沒做成的不見了，也沒有人說：留在原位，寫為什麼和怎麼再試一次'],
  [/\bcase \.offline\b[^\n:]*:\s*(?:return )?\.(?:failed|empty)\(|\bcase \.failed\b[^\n:]*:\s*(?:return )?\.offline\b/g, '離線和伺服器沒有回應是兩件事：各說各的'],
  [/"[^"\n]*(?:出錯|失敗|無法|尚未)[^"\n]*"[^\n"]*\.success\b|"[^"\n]*(?:做完|完成|成功|已儲存|已傳送)[^"\n]*"[^\n"]*(?<!\w)\.error\b|\bcase \.failed\b[^\n]*: \.success\b/g, '字和震動、顏色說相反的話'],
  [/\bUndo\w*\("(?:還原|取消)|\bsetActionName\("(?:還原|取消)/g, '只寫做了什麼：「還原」由 iOS 加在前面'],
  [/\bLink\("[^"\n]*(?:刪除|註銷)[^"\n]*帳號/g, '帳號在 app 裡就刪得掉，不叫人寫信或開網頁：App Review 5.1.1(v)'],
  [/(?<=\bBarMark\([\s\S]{0,1500})\.chartYScale\(domain: -?0*[1-9]/g, '長條從 0 開始，不然比例是錯的'],
  [/"(?:chevron|arrow)(?:\.compact)?\.(?:left|right)"/g, '從右到左的語言不會翻過來：用 backward、forward'],
]

/** Each pair goes from little to much, so > or < in a condition says which of the two belongs to it. */
const opposites = [['冷', '暖'], ['暗', '亮'], ['小', '大'], ['低', '高'], ['少', '多'], ['短', '長'], ['早', '晚'], ['慢', '快'], ['近', '遠'], ['輕', '重'], ['弱', '強']]
/** What the name of a field says it holds, and what iOS has to know to offer it above the keyboard. */
const contents = [[/驗證碼/, 'oneTimeCode'], [/電子郵件|信箱/, 'emailAddress', 'username'], [/電話|手機/, 'telephoneNumber'], [/密碼/, 'password', 'newPassword'], [/網址|連結/, 'URL'], [/^姓名/, 'name']]
const takesAway = /刪|移除|移出|清除|清空|清掉|拿掉|取消|捨棄|放棄|不儲存|登出|離開|退出|結束|封鎖|拒絕|停用|關閉|重設|解除|斷開|檢舉|停止|更改/

/** The words of Icon.spec.md, and the symbol that stands for each. */
export const symbolsOf = (text) => new Map([...text.matchAll(/\| ([^|`\n]+) \| `([\w.]+)` (?=\|)/g)].flatMap(([, meaning, symbol]) => meaning.split('、').map((one) => [one.trim(), symbol])))

/** What the words say and what stands beside them, in one call. */
function saysOtherwise(text, symbols) {
  const [code, spoken] = [bare(text), said(text)]
  const found = []
  const each = (rule, wrong, fault) => {
    for (const match of spoken.matchAll(rule)) {
      const start = match.index + /^\w*/.exec(match[0])[0].length
      const problem = wrong(match, spoken.slice(match.index, endOfCall(code, start)), () => spoken.slice(match.index, endOfChain(code, start)))
      if (problem) found.push([match.index, fault(problem)])
    }
  }
  // A verb keeps its symbol, whatever it is done to.
  each(/\b(Label|Button|Toggle|Menu)\("([^"\n]+)", systemImage: "([\w.]+)"(?!, role: \.confirm)/g, ([, kind, words, symbol]) => {
    const meaning = symbols.has(words) ? words : kind === 'Button' && [...symbols.keys()].filter((one) => one.length > 1 && words.startsWith(one)).toSorted((a, b) => b.length - a.length)[0]
    return meaning && !symbol.startsWith(symbols.get(meaning)) && ![...symbols].some(([one, other]) => words.includes(one) && symbol === other) && meaning
  }, (meaning) => `「${meaning}」的符號是 ${symbols.get(meaning)}：Icon.spec.md`)
  each(/(?<![\w.])(TextField|SecureField)\("([^"\n]+)"/g, ([, kind, words], call, chain) => {
    const [, ...wanted] = contents.find(([name]) => name.test(words)) ?? []
    // What a `SecureField` holds iOS knows, if nobody says otherwise.
    const given = /\.textContentType\(\.(\w+)/.exec(chain())?.[1] ?? (kind === 'SecureField' && wanted[0])
    return wanted.length > 0 && !wanted.includes(given) && wanted[0]
  }, (wanted) => `iOS 不知道這一欄填什麼，就不會幫忙填：.textContentType(.${wanted})`)
  each(/([<>])=? [\w.]+ \? "([^"\n]*)"/g, ([, sign, words]) => opposites.some((pair) => words.includes(pair[sign === '>' ? 0 : 1]) && !words.includes(pair[sign === '>' ? 1 : 0])), () => '字和條件相反')
  each(/\bButton\("([^"\n]*)"(?=[^\n{]*role: \.destructive)/g, ([, words]) => !takesAway.test(words), () => '紅色只給會拿掉東西的按鈕')
  each(/\bProgressView\([^()\n]*value: ([\d.]+)(?:, total: ([\d.]+))?\)/g, ([head, value, total], call) => {
    const words = call.slice(head.length)
    const [part, all] = [...words.matchAll(/"([^"\n]*)"/g)].map(([, one]) => (one.match(/\d+(?:\.\d+)?/g) ?? []).map(Number)).find(({ length }) => length === 2)?.sort((a, b) => a - b) ?? []
    return [total && part / all, /"[^"\n]*?(\d+)%/.exec(words)?.[1] / 100].some((one) => Math.abs(one - value / (total ?? 1)) > 0.01)
  }, () => '字和條說的不一樣多')
  // What is far away is typed. How many taps are too many is ours: from one end of a month to the other.
  each(/(?<![\w.])Stepper\([^\n]*\bin: (\d+)\.\.\.(\d+)(?:, step: (\d+))?/g, ([, from, to, step = 1], call) => (to - from) / step > 31 && !/Field\w*\(/.test(call),
    () => '要按好幾十下：步伐大一點，或旁邊放可以打字的欄位')
  each(/@State (?:private )?var (\w+)(?:: \w+)? = (\w+)\.(\w+)/g, ([, name, type, first]) => {
    const all = new RegExp(`\\benum ${type}\\b[^{]*\\{\\s*case (\\w+)`).exec(code)?.[1]
    return all && all !== first && new RegExp(`\\.searchScopes\\(\\$${name}\\b`).test(code)
  }, () => '先找全部，再讓人縮小範圍')
  return found
}

/** What only the whole of a view shows: what is filled in is asked for, an end is after its beginning, and a colour is not alone. */
function inOneView(text) {
  const [code, spoken] = [bare(text), said(text)]
  const blocks = blocksOf(code)
  const named = (part, name) => new RegExp(`\\b${name}\\b`).test(part)
  return blocks.filter(({ opener, around }) => around.length === 0 && /\b(?:struct|extension) \w+/.test(opener)).flatMap(({ at, inner }) => {
    const words = spoken.slice(at, at + inner.length)
    const found = []
    const add = (index, fault) => found.push([at + index, fault])
    for (const { index, 0: { length } } of inner.matchAll(/\.sheetCancelButton(?=\([^)]*hasChanges: )/g)) {
      const asked = inner.slice(index, endOfCall(inner, index + length))
      const known = asked + blocks.filter(({ opener }) => named(asked, /\bvar (\w+)/.exec(opener)?.[1])).map((one) => one.inner)
      const filled = new Set([...inner.matchAll(/(?<![\w.])(?:[A-Z]\w*(?:Field|Editor|Picker|PickerRow|Rating)|Toggle|Stepper|Slider|Rating)\([^\n]*?\$(\w+)/g)].map(([, name]) => name))
      const forgotten = [...filled].filter((name) => new RegExp(`@State (?:private )?var ${name}\\b`).test(inner) && !named(known, name))
      if (forgotten.length > 0) add(index, `改了 ${forgotten.join('、')} 按取消就不見：也寫進 hasChanges`)
    }
    const dates = [...words.matchAll(/(?<![\w.])\w*DatePicker(?:Row)?\("([^"\n]*)", selection: \$[\w.]+([^\n]*)/g)]
    const end = dates.find(({ 1: name, 2: rest }, index) => /^(?:結束|到)/.test(name) && /^(?:開始|從)/.test(dates[index - 1]?.[1]) && !/\bin: /.test(rest))
    if (end) add(end.index, '可以選到開始以前：in: 開始的日子...')
    for (const name of new Set(words.match(/\bis(?:Overdue|Late|Expired|Full|Failed|Invalid|Missing|Urgent|Low)\b/g))) {
      const also = [name, ...[...words.matchAll(new RegExp(`\\blet (\\w+) = [^"\\n]*\\b${name}\\b[^"\\n]*$`, 'gm'))].map(([, one]) => one)]
      const uses = words.split('\n').filter((line) => also.some((one) => named(line, one)) && !/^\s*(?:let|var) \w+(?:: Bool)?(?: =[^"]*| \{)?$/.test(line))
      const isPainted = uses.some((line) => /\.(?:red|orange|yellow|green)\b|\bColorToken\.(?:error|warning|success)/.test(line))
      if (isPainted && !uses.some((line) => /"|\b(?:Image|Label|Tag|Symbol)\(/.test(line))) add(words.search(new RegExp(`\\b${name}\\b`)), '只有顏色不一樣：也寫出來，或加一個符號')
    }
    return found
  })
}

/** What stands at the top of a block of a menu, one after the other: the whole of each. */
function itemsOf(inner) {
  const items = []
  for (let at = 0, next; (next = /(?<![\w.])(?:[A-Za-z]\w*)(?=\s*[({])/.exec(inner.slice(at)));) {
    const start = at + next.index
    at = Math.max(endOfCall(inner, start + next[0].length), start + next[0].length)
    items.push({ start, name: next[0], text: inner.slice(start, at) })
  }
  return items
}

/** What a rule needs the whole block for: a menu, a sheet, a question. */
function inBlocks(text) {
  const code = bare(text)
  const blocks = blocksOf(code)
  const holders = (at) => blocks.filter((one) => one.at < at && at < one.at + one.inner.length)
  const memberOf = (opener) => /\b(?:var|func) (\w+)/.exec(opener)?.[1]
  const destroys = new Set(blocks.filter(({ opener, inner }) => memberOf(opener) && /^\{\s*Button\([^\n]*role: \.destructive/.test(inner)).map(({ opener }) => memberOf(opener)))
  const isDestructive = ({ name, text: item }) => destroys.has(name) || /role: \.destructive/.test(item) || [...destroys].some((one) => new RegExp(`\\b${one}\\b`).test(item))
  const questions = [...code.matchAll(/\.(?:alert|confirmationDialog|confirmsDeletion)(?=\s*\()/g)].map(({ index, 0: { length } }) => [index, endOfCall(code, index + length)])
  /** With what it names of the same file. */
  const withMembers = (part) => [part, ...blocks.filter(({ opener }) => /\b(?:var|func) \w+.*\bsome View$/.test(opener) && new RegExp(`\\b${memberOf(opener)}\\b`).test(part)).map(({ inner }) => inner)].join('\n')
  const holds = (part) => pressed.test(withMembers(part))
  const sizes = ['isAccessibilitySize', ...[...text.matchAll(/@Environment\(\\\.(?:dynamicTypeSize\.isAccessibilitySize|\w+SizeClass)\)\s+(?:private )?var (\w+)/g)].map(([, name]) => name)].join('|')
  const bySize = blocks.flatMap((one) => {
    const [, not, name, is] = new RegExp(`\\bif\\b[^\\n]*?(!?)(?:\\w+\\.)*\\b(${sizes})\\b( == \\.\\w+)?`).exec(one.opener) ?? []
    return name && holds(one.inner) ? [{ ...one, name, side: `${not}${is}` }] : []
  })
  const found = []
  const add = (at, fault) => found.push([at, fault])

  for (const one of bySize) {
    const hasOther = /^\s*else\b/.test(code.slice(one.at + one.inner.length + 1)) || bySize.some(({ name, side }) => name === one.name && side !== one.side)
    if (!hasOther) add(one.at, '只有一種字級或寬度有這顆：另一種時也要按得到')
  }
  for (const { opener, at, inner } of blocks) {
    const kind = /\b(Menu|contextMenu|swipeActions)\b[^{}]*$/.exec(opener)?.[1]
    const items = kind ? itemsOf(inner.slice(1)).filter(({ name }) => !['if', 'else', 'switch', 'let'].includes(name)) : []
    const wrong = items.find((item, index) => isDestructive(item) && items.slice(...(kind === 'swipeActions' ? [0, index] : [index + 1])).some((other) => !isDestructive(other)))
    if (wrong) add(at + 1 + wrong.start, kind === 'swipeActions' ? '會刪掉東西的，滑動時放最外面：寫在第一個' : '會刪掉東西的，在選單放最後面')
    if (/(?<![\w.])Picker\b/.test(opener) && [...inner.matchAll(/\.tag\(/g)].length === 2 && /\.tag\(true\)/.test(inner) && /\.tag\(false\)/.test(inner)
      && !/^\s*\.pickerStyle\(\.inline\)/.test(code.slice(at + inner.length + 1))) add(at, '開或關用 Toggle，不用兩個選項的 Picker')
  }
  for (const { index, 0: { length } } of said(text).matchAll(/\bButton\("刪除[^\n]*role: \.destructive[^\n]*?\) \{/g)) {
    const action = blockAt(code, index + length)
    const members = holders(index).map(({ opener }) => memberOf(opener)).filter(Boolean)
    const isAsked = questions.some(([start, end]) => (start < index && index < end) || members.some((one) => new RegExp(`\\b${one}\\b`).test(code.slice(start, end))))
    if (!isAsked && !/^\s*(?:\w+ = [^\n]*)?$/.test(action)) add(index, '按一下就刪掉：先問，或能還原')
  }
  for (const { index } of code.matchAll(/\.sheetCancelButton\(\)/g)) {
    const type = holders(index).toSorted((a, b) => a.at - b.at)[0]
    if (filledIn.test(type?.inner)) add(index, '填到一半按取消就全部不見：寫 hasChanges')
  }
  for (const { index, 0: name } of code.matchAll(/(?<![\w.])TextField(?=\([^\n]*\b(?:value|format): )/g)) {
    if (!/\.keyboardType\(/.test(code.slice(index, endOfCall(code, index + name.length) + 200).split(/\n\s*\n|\n\s*\}/)[0])) add(index, '填數字的欄位要數字鍵盤')
  }
  for (const { index, 0: name } of code.matchAll(/(?<![\w.])(?:List|Form|ScrollView)(?=\s*[({])/g)) {
    let end = endOfCall(code, index + name.length)
    for (let next; (next = /^\s*\.(\w+)/.exec(code.slice(end)));) {
      const start = end + next[0].length
      end = endOfCall(code, start)
      if (next[1] === 'overlay' && /^\(alignment: \.(?:top|bottom)/.test(code.slice(start)) && holds(code.slice(start, end))) add(start, '會蓋住清單最後一列：用 .safeAreaBar')
    }
  }
  // What one sees has to be heard.
  for (const { opener, at, inner } of blocks.filter(({ opener, around }) => around.length === 0 && /\bstruct \w+[^{]*:[^{]*\bView\b/.test(opener))) {
    if (/\blet is(?:Chosen|Selected|Checked): Bool\b/.test(inner) && !/\.isSelected\b|\baccessibilityValue\(|(?<![\w.])Toggle\(/.test(inner)) add(at, '看得到有沒有選，旁白聽不到：加 .accessibilityAddTraits(.isSelected)')
    for (const { index, 0: { length } } of inner.matchAll(/(?<![\w.])Button(?:\(action: [^()\n]*\)|\([^()\n]*role: [^()\n]*\)|) \{/g)) {
      const first = blockAt(inner, index + length)
      const after = inner.slice(index + length + first.length + 1)
      const label = /^\s*label: \{/.exec(after)
      const shown = label ? blockAt(after, label[0].length) : /\(action:/.test(inner.slice(index, index + length)) ? first : 'Text'
      const chain = code.slice(at + index, endOfChain(code, at + index + 'Button'.length))
      if (/\b(?:Image|\w*Mark|\w*Icon)\(/.test(shown) && !/(?<!\.)\b(?:Text|Label|\w*[rR]ow|[A-Z]\w*Name|title|label|content)\b/.test(shown) ) {
        if (!/\.accessibilityLabel\(/.test(chain)) add(at + index, '只有圖的按鈕，旁白說不出它是什麼：加 .accessibilityLabel')
        if (!/\w*[tT]ouchTarget\b|\.contentShape\(|\.buttonStyle\(\.(?:border|glass)/.test(withMembers(chain))) add(at + index, '只有圖的按鈕比手指小：加 .touchTarget()')
      }
    }
  }
  return found
}

/** Where a call ends with everything that is said about it. */
function endOfChain(code, start) {
  let end = endOfCall(code, start)
  for (let next; (next = /^\s*\.\w+/.exec(code.slice(end)));) end = endOfCall(code, end + next[0].length)
  return end
}

/** A comment that says why stands above the line, above the view that it changes, or above the member with both. A drawing has its own sizes. */
const wrongAnywhere = (sources, hasReason, symbols) => sources.flatMap(({ file, text }) => {
  const lines = text.split('\n')
  const code = said(text)
  const drawings = blocksOf(bare(text)).filter(({ around, inner }) => around.length === 0 && drawing.test(inner) && !words.test(inner))
  const above = (index) => lines.slice(0, index).findLastIndex((line) => !/^\s*(?:\.|\/\/|$)/.test(line))
  const member = (index) => lines.slice(0, index).findLastIndex((line) => /^\s*(?:@\w+ )*(?:private |public |static )*(?:var|func|let) .*\{\s*$/.test(line))
  const isReasoned = (index) => [index, above(index), member(index)].some((at) => at >= 0 && hasReason(lines, at)) || drawings.some(({ from, to }) => from <= index && index <= to)
  return [...everywhere.flatMap(([rule, fault]) => [...code.matchAll(rule)].map(({ index }) => [index, fault])), ...inBlocks(text), ...saysOtherwise(text, symbols), ...inOneView(text)]
    .map(([at, fault]) => ({ file, index: lineAt(text, at), fault })).filter(({ index }) => !isReasoned(index))
})

// ── What iOS decides ──────────────────────────────────────────────────────────────────────────────────────────────────

/** Values of a field with a symbol, a picture, a tag, or a colour or size of their own. A control is not a value. */
function valuesWithMoreThanWords(sources) {
  const faults = []
  for (const { file, text } of sources) {
    const report = (at, fault) => faults.push({ file, index: lineAt(text, at), fault })
    for (const match of text.matchAll(/\bLabeledContent(?:\([^\n]*?\))? \{/g)) {
      const value = blockAt(text, match.index + match[0].length)
      if (/\b(?:Button|TextField|SecureField|Picker)\b/.test(value)) continue
      if (/\b(?:Image|Label|Avatar|Tag|Rating|Photo|Symbol)\(|\.tag\b/.test(value)) {
        report(match.index, '值只寫字，不放圖示、頭像和標籤')
      } else if (/\.foregroundStyle\((?!\.(?:tint|secondary)\))|\.font\(/.test(value)) {
        report(match.index, '值的顏色和大小由 iOS 決定')
      }
    }
    // In a menu iOS lists the choices themselves, so no row shows the value.
    const menus = [...text.matchAll(/(?:\b(?:Menu|ToolbarTitleMenu)|\.contextMenu)(?:\([^\n]*?\))? \{/g)].map(({ index, 0: { length } }) =>
      [index + length, index + length + blockAt(text, index + length).length])
    for (const match of text.matchAll(/\bPicker(?:\([^\n]*?\))? \{/g)) {
      if (menus.some(([start, end]) => match.index >= start && match.index < end)) continue
      const choices = blockAt(text, match.index + match[0].length)
      const after = text.slice(match.index + match[0].length + choices.length).split('\n').slice(0, 8).join('\n')
      if (/\bLabel\(/.test(choices) && !/currentValueLabel:|\.pickerStyle\(/.test(after)) {
        report(match.index, '選單的選項有圖示時，用 currentValueLabel: 讓列上只寫字')
      }
    }
  }
  return faults
}

/** iOS keeps nothing free below a row of our own above a list: only our two bars keep the distance themselves. */
const barsWithoutDistance = (sources) => sources.flatMap(({ file, text }) =>
  [...text.matchAll(/\.safeArea(?:Bar|Inset)\(edge: \.top\b/g)]
    .map((match) => ({ file, index: lineAt(text, match.index), fault: '離第一張卡片不是35，捲動時會貼住清單：用 .segmentedBar 或 .filterBar，或放進清單當一列' })))

/** iOS puts the cards of a list with a bar too near to its sides. Our two bars and `columnMargins()` repair that. */
const barsWithoutMargins = (sources) => sources.flatMap(({ file, text }) => {
  const code = bare(text)
  return [...code.matchAll(/(?<![\w.])(?:List|Form)(?=\s*[({])/g)].flatMap(({ index, 0: name }) => {
    let end = endOfCall(code, index + name.length)
    for (let next; (next = /^\s*\.(\w+)/.exec(code.slice(end)));) {
      end += next[0].length
      if (next[1] === 'columnMargins') return []
      // At the top there may be none: `barsWithoutDistance`.
      if (next[1] === 'safeAreaBar' && !/^\s*\(\s*edge: \.top\b/.test(code.slice(end))) {
        const instead = name === 'List' ? '在 `List` 後面先接 .columnMargins()' : '`Form` 補不回來，改用 `List` 接 .columnMargins()'
        return [{ file, index: lineAt(text, end), fault: `卡片會太靠邊：${instead}` }]
      }
      end = endOfCall(code, end)
    }
    return []
  })
})

/** iOS puts what stands alone at the bottom in the middle. In its own apps a button there stands at the end: reminders-empty. */
const buttonsInTheMiddle = (sources) => sources.flatMap(({ file, text }) => {
  const code = bare(text)
  return [...code.matchAll(/\.toolbar(?:\([^()]*\))? \{|\bsome ToolbarContent \{/g)].flatMap((match) => {
    const start = match.index + match[0].length, block = blockAt(code, start)
    if (/\b(?:ToolbarSpacer\(\.flexible|DefaultToolbarItem\(|ToolbarItemGroup\()[^()]*\.bottomBar/.test(block)) return []
    // Words belong into the middle: `ToolbarItemPlacement.status`.
    const item = [...block.matchAll(/\bToolbarItem\([^()]*\.bottomBar[^()]*\) \{/g)].find((one) => !/^\s*Text\b/.test(blockAt(block, one.index + one[0].length)))
    return item ? [{ file, index: lineAt(code, start + item.index), fault: '底部單獨一顆會站在正中間：前面加 ToolbarSpacer(.flexible, placement: .bottomBar)，才會在最後面' }] : []
  })
})

/** Beside a button at the bottom iOS puts the search above the list, where nobody sees it when the app opens: search-beside-ios. */
const searchesGone = (sources) => sources.flatMap(({ file, text }) => {
  const code = bare(text)
  // Everything up to a line with nothing but its end is one type.
  return [...code.matchAll(/[^]+?(?:^\}$|$(?![^]))/gm)].flatMap(({ 0: block, index: start }) => {
    const item = /\bToolbarItem(?:Group)?\([^()]*\.bottomBar/.exec(block)
    if (!item || !block.includes('.searchable(') || /\bDefaultToolbarItem\(kind: \.search\b/.test(block)) return []
    return [{ file, index: lineAt(code, start + item.index), fault: '底部有按鈕時，iPhone 的搜尋會跑到清單上面，打開時看不到：前面加 DefaultToolbarItem(kind: .search, placement: .bottomBar)，iPad 不加' }]
  })
})

/** What stands in a bar, without the conditions and the stacks around it. A name is looked up in the same file. */
function firstIn(block, text) {
  const inner = block.replace(/^\s*\/\/.*$/gm, '').trim()
  const around = /^(?:if|Group|[VHZ]Stack)\b[^{]*\{/.exec(inner)
  if (around) return firstIn(blockAt(inner, around[0].length), text)
  const name = /^\w+/.exec(inner)?.[0]
  const own = name && new RegExp(`\\bvar ${name}: some View \\{`).exec(text)
  return own ? firstIn(blockAt(text, own.index + own[0].length), text) : name
}

/** Whoever puts a control of iOS into a bar by hand has to think of its distance again each time. */
function controlsInBars(sources, libraryViews) {
  return sources.flatMap(({ file, text, isShown = () => true }) =>
    [...text.matchAll(/\.safeArea(?:Bar|Inset)\([^\n]*?\) \{/g)].flatMap((match) => {
      const block = blockAt(text, match.index + match[0].length)
      if (!isShown(block) || libraryViews.has(firstIn(block, text))) return []
      return [{ file, index: lineAt(text, match.index), fault: `上下緣只放元件庫的東西，例如 CommentComposer，上面用 .segmentedBar、.filterBar，不直接放 ${firstIn(block, text) ?? 'iOS 的'}` }]
    }))
}

/** What iOS chooses by where something stands, and the modifier that chooses instead. `listStyles` looks at the styles of lists. */
const choices = {
  listRowBackground: '列的底', listRowInsets: '列的邊距', 'listRowSeparator\\(\\.hidden': '列之間的線', 'listSectionSpacing\\((?!\\.photos\\))': '組之間的距離',
  scrollContentBackground: '清單的底', 'toolbarBackground\\w*': '工具列的底', presentationBackground: '面板的底', presentationCornerRadius: '面板的圓角',
  controlSize: '控制項的大小', buttonStyle: '按鈕的樣子', buttonBorderShape: '按鈕的形狀', tint: '主色', defaultMinListRowHeight: '列的高度',
  navigationSplitViewStyle: '欄的排法', navigationSplitViewColumnWidth: '欄的寬度', tabViewStyle: '分頁的樣子',
  toolbarTitleDisplayMode: '標題的大小', navigationBarTitleDisplayMode: '標題的大小',
}

/** The first line of the statement that a modifier belongs to. */
function receiverOf(lines, index) {
  const indent = (line) => /^\s*/.exec(line)[0].length
  const own = indent(lines[index])
  for (let at = index - 1; at >= 0; at -= 1) {
    const line = lines[at]
    if (!line.trim() || indent(line) > own || /^\s*(?:\.|\/\/|[)\]])/.test(line)) continue
    // The end of a block: its beginning has the same indent.
    if (/^\s*\}/.test(line) && indent(line) === own && !/\}\s*(?:else|\w+:)/.test(line)) {
      at -= 1
      while (at > 0 && (indent(lines[at]) > own || !lines[at].trim())) at -= 1
      return lines[at]
    }
    return line
  }
  return ''
}

/** A height with a name, such as `.chartToRead`, has its reason once, above the line that gives it its number. */
function hasNamedReason(code, sources, hasReason) {
  const name = /[hH]eight(?::|.*=) (?:CGFloat)?\.?([a-z]\w*)/.exec(code)?.[1]
  return Boolean(name) && sources.some(({ text }) => {
    const lines = text.split('\n')
    const index = lines.findIndex((line) => new RegExp(`\\b(?:let|var) ${name}\\b.*= `).test(line))
    return index >= 0 && lines[index] !== code && (hasReason(lines, index) || hasNamedReason(lines[index], sources, hasReason))
  })
}

/**
 * 「標題」 in NavigationBar.spec.md names where iOS has a small title: a page further in, the page of one thing, a sheet.
 * What is left is the first page of a tab, where iOS has a large one.
 */
function isFirstPage(lines, index) {
  const start = lines.slice(0, index).findLastIndex((line) => /^\S.*\{$/.test(line))
  const end = lines.findIndex((line, at) => at > index && line.startsWith('}'))
  const page = lines.slice(start, end).join('\n')
  const name = /\bstruct (\w+)/.exec(lines[start] ?? '')?.[1]
  const isOpened = lines.some((line, at) => /\.(?:sheet|navigationDestination)\(/.test(line) && new RegExp(`\\b${name}\\(`).test(lines.slice(at, at + 6).join('\n')))
  if (isOpened) return false
  return page.includes('NavigationStack') && !/\bItemHeader\(|\.sheet\(|navigationDestination\(|cancellationAction|[sS]heetCancelButton|role: \.(?:close|cancel)\b/.test(page)
}

/** The modifiers that choose something which iOS would choose by itself. `stylesOfButton` are those that a specification has a rule for. */
function choicesOfOurs(sources, { hasReason, stylesOfButton }) {
  return sources.flatMap(({ file, text, isShown = () => true }) => {
    const lines = text.split('\n')
    return lines.flatMap((line, index) => {
      const code = line.replace(/\s\/\/ .*$/, '')
      if (/^\s*\/\//.test(line)) return []
      const found = Object.entries(choices).filter(([name]) => new RegExp(`\\.${name}\\b(?![).])`).test(code)).map(([, what]) => what)
        .filter((what) => what !== '按鈕的樣子' || !stylesOfButton.has(/\.buttonStyle\(\.(\w+)/.exec(code)?.[1]))
        .filter((what) => what !== '標題的大小' || isFirstPage(lines, index) || /\(\.large\)/.test(code))
        .filter((what) => !['按鈕的形狀', '控制項的大小'].includes(what) || !/\.iconOnly/.test(lines.slice(Math.max(0, index - 4), index + 5).join()))
      if (/^\s*\.background\((?!.*, in: )(?:Color|\.)[^\n]*\)$/.test(code)) found.push('底色')
      if (/\.frame\((?:min|ideal|max)?[hH]eight:/.test(code) && !hasNamedReason(code, sources, hasReason)) found.push('高度')
      if (/^\s*\.font\(/.test(code) && /^\s*(?:return )?(?:Button|Toggle|Menu|Picker)\b/.test(receiverOf(lines, index))) found.push('按鈕的字級')
      return found.length > 0 && !hasReason(lines, index) && isShown(lines.slice(index, index + 2).join('\n')) ? [{ file, index, fault: `${found.join('、')}由 iOS 決定，要寫依據：${line.trim()}` }] : []
    })
  })
}

/** iOS chooses how a list looks by where it stands: a card on an iPhone, none in the first column of an iPad. */
const listStyles = (sources, isProven) => sources.flatMap(({ file, text }) => {
  const lines = text.split('\n')
  return lines.flatMap((line, index) => (/^[^/]*\.listStyle\(/.test(line) && !isProven(lines, index)
    ? [{ file, index, fault: '清單的樣子由 iOS 決定，不寫 listStyle' }] : []))
})

/** The parts of the library that line up a row, or keep the distance of a bar, for all the others. */
const [linesUpRows, makesBars] = [/\/Row(?:Stack|Layout)\.swift$/, /\/(?:BarAboveList|WelcomePage)\.swift$/]

/**
 * Everything of the rules above that is wrong in the Swift of the library or of a product.
 *
 * `hasProof(lines, index)` says whether iOS itself puts something there, `hasReason(lines, index)` whether anybody has decided so that may.
 * `isShown(block)` leaves out what an example has around it and nobody sees as its code.
 */
export function faultsInSwift(sources, { libraryViews, stylesOfButton, symbols, hasProof, hasReason }) {
  const rows = rowsThatTell(sources)
  const others = sources.filter(({ file }) => !makesBars.test(file))
  const ofLines = sources.flatMap(({ file, text }) => [...(linesUpRows.test(file) ? [] : byHand(text, hasProof)), ...notLast(text, rows, hasProof)].map((one) => ({ file, ...one })))
  return [
    ...ofLines, ...itemsBesideUndo(sources, hasProof), ...openedByRows(sources), ...wrongAnywhere(sources, hasReason, symbols), ...valuesWithMoreThanWords(sources), ...barsWithoutDistance(others),
    ...barsWithoutMargins(sources), ...buttonsInTheMiddle(sources), ...searchesGone(sources), ...controlsInBars(others, libraryViews), ...choicesOfOurs(sources, { hasReason, stylesOfButton }), ...listStyles(sources, hasProof),
  ]
}
