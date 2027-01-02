// What iOS or a component of the library decides, and nobody chooses in Swift without a reason above the line: for the library
// (basis.mjs) and for a product (`app-design-system check`). What everybody sees on a picture has no rule here: that is what the
// reader is for (reading.mjs).
import { bare, closing } from './library-calls.mjs'

const lineAt = (text, at) => text.slice(0, at).split('\n').length - 1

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

/**
 * Number keys have no key that closes them: `{ file, index }` of such keys on a page that does not close them when somebody
 * scrolls. A view without a page of its own brings its keys to the page that uses it, as `NumberFieldRow` does. A specification teaches
 * both the keys and what closes them, so this reads the code as it was before `withoutTaught`.
 */
function keysThatStay(sources) {
  const views = sources.flatMap(({ file, text, whole = text }) => {
    const code = bare(whole)
    return blocksOf(code).flatMap(({ opener, at, inner }) => {
      const name = /\bstruct (\w+)/.exec(opener)?.[1]
      const closes = /\.scrollDismissesKeyboard\(\.(?:immediately|interactively)\)/.test(inner)
      return name && !closes ? [{ name, inner, file, isPage: /\b(?:Form|List|ScrollView)\b *[({]/.test(inner), lineOf: (index) => lineAt(code, at + index) }] : []
    })
  })
  const names = new Set(['NumberFieldRow'])
  const keysIn = ({ inner }) => [...inner.matchAll(new RegExp(`\\b(?:${[...names].join('|')})\\(|\\.keyboardType\\(\\.(?:numberPad|decimalPad|phonePad|asciiCapableNumberPad)\\)`, 'g'))]
  for (let before; before !== names.size;) {
    before = names.size
    for (const view of views) if (!view.isPage && keysIn(view).length > 0) names.add(view.name)
  }
  return views.filter(({ isPage }) => isPage).flatMap((view) => [...new Set(keysIn(view).map(({ index }) => view.lineOf(index)))].map((index) => ({ file: view.file, index })))
}

/** The texts of the code stay, its comments are gone. */
const said = (text) => text.replace(/(^|\s)\/\/.*/g, (found) => ' '.repeat(found.length))
const decides = (what) => `${what}由 iOS 決定，要寫依據`
/** What a part that the app draws itself has to decide: the user agreed to it as a whole. Everything else holds there too. */
const ownDrawing = { isDrawing: true }
/** Each is a pattern and what is wrong. A line has one fault of each. */
const chosen = [
  // One edge of a bar in a chart is no row: that is how the parts of a bar stand apart.
  [/\b(?:HStack|HStackLayout|GridRow)\(\s*alignment:|\.alignmentGuide\((?!\s*\.listRowSeparator)|\.baselineOffset\(|\.offset\((?![^()\n]*\b[xy](?:Start|End):)/g, '自己對齊：由 iOS 或 `ItemRow` 排', ownDrawing],
  [/\.listStyle\(/g, '清單的樣子由 iOS 決定，不寫 listStyle'],
  [/\.(?:listRow(?:Background|Insets|Separator\(\.hidden)|listSectionSpacing\((?!\.photos\))|scrollContentBackground|toolbarBackground\w*|presentation(?:Background|CornerRadius)|defaultMinListRowHeight)\b/g, decides('底色、邊距和距離')],
  [/\.(?:controlSize|buttonBorderShape(?=\((?!\.circle))|tint|tabViewStyle|navigationSplitView(?:Style|ColumnWidth))\b(?=\()|\.buttonStyle\((?!\.(?:glass|border)\w*\))/g, decides('控制項的樣子'), ownDrawing],
  [/^\s*\.background\((?!.*, in: )(?:Color|\.)[^\n]*\)$/gm, decides('底色'), ownDrawing],
  [/\.frame\((?:min|ideal|max)?[hH]eight: (?!\.?[a-z])/g, decides('高度'), ownDrawing],
  // Apple's own apps follow the size of the words, light and dark, and the width of every window.
  [/(?<!" "\)\.font\()\.system\(size: [\d.]+\b|(?<!\bvalue\w*\)?)\.lineLimit\(1\)(?!\s*\.(?:minimumScaleFactor|accessibilityShowsLargeContentViewer))|\bGridItem\(\.fixed\b|\bisAccessibilitySize\b.*\[GridItem\(\)\]|\.frame\(width: \d{3}/g, '大小寫死了：人把字調大、手機轉向或打開時不會跟著變'],
  // The lines of a field are counted again when their limit changes, and only the library knows when: `staysInSight`.
  [/\.lineLimit\([^()]*\)(?=(?:\s*\.\w+(?:\((?:[^()]|\([^()]*\))*\))?)*\s*\.staysInSight\()|\.staysInSight\(\)(?=(?:\s*\.\w+(?:\((?:[^()]|\([^()]*\))*\))?)*\s*\.lineLimit\()/g, '行數寫死了：欄位變寬以後不會重算。`.staysInSight()` 自己數'],
  [/(?<!\? |: |\w)(?:\b(?:UI)?Color)?\.black\b(?!\.opacity)|\.(?:background|fill|tint|listRowBackground)\((?:Color)?\.white\)/g, '顏色寫死了：深色時看不見。用 iOS 的系統色'],
  [/"(?:chevron|arrow)(?:\.compact)?\.(?:left|right)"/g, '從右到左的語言不會翻過來：用 backward、forward'],
  [/\buserInterfaceIdiom\b|\bUIScreen\.main\b|\bUIDevice\.current\.orientation\b|\b[iI]nterfaceOrientation\b|\bonHingeChange\b/g, '照裝置、方向或摺的角度決定。照這一塊有多寬：horizontalSizeClass、ViewThatFits'],
]

/**
 * `{ file, index, fault }` for each, the first line is 0. `hasReason(lines, index)` looks at the comment above a line: it may stand above the
 * modifier, above the view that it changes, or above the member with both. A drawing has its own sizes. `isShown(block)` leaves out
 * what an example has around it and nobody sees as its code.
 */
export function faultsInSwift(sources, hasReason) {
  const stay = keysThatStay(sources)
  return sources.flatMap(({ file, text, isShown = () => true }) => {
    const lines = text.split('\n')
    const code = said(text)
    const drawings = blocksOf(bare(text)).filter(({ around, inner }) => around.length === 0 && drawing.test(inner) && !words.test(inner))
    const above = (index) => lines.slice(0, index).findLastIndex((line) => !/^\s*(?:\.|\/\/|$)/.test(line))
    const member = (index) => lines.slice(0, index).findLastIndex((line) => /^\s*(?:@\w+ )*(?:private |public |static )*(?:var|func|let) .*\{\s*$/.test(line))
    const isReasoned = (index) => [index, above(index), member(index)].some((at) => at >= 0 && hasReason(lines, at)) || drawings.some(({ from, to }) => from <= index && index <= to)
    const found = chosen.flatMap(([rule, fault, more]) => [...new Set([...code.matchAll(rule)].map(({ index, 0: found }) => lineAt(text, index + found.search(/\S/))))].map((index) => ({ file, index, fault, ...more })))
    const stays = stay.filter((one) => one.file === file).map((one) => ({ ...one, fault: '數字鍵盤沒有收起來的鍵：`Form` 加 `.scrollDismissesKeyboard(.immediately)`' }))
    return [...found, ...stays]
      .filter(({ index }) => !isReasoned(index) && isShown(lines.slice(index, index + 2).join('\n')))
  })
}

// ── What a product takes from iOS or from the library ─────────────────────────────────────────────────────────────────

/** A distance that somebody chose, instead of one that iOS or the library keeps. */
export const distance = /spacing: -?[\d.]*[1-9]|\.padding\([^()]*(?<!\w)[1-9]/

const notForProducts = [
  [distance, '距離由 iOS 或元件留，不寫數字', ownDrawing],
  [/\b(?:Color|UIColor)\((?:red|hue|white|displayP3Red|\.sRGB\w*|\.displayP3|hex|")|#colorLiteral/, '顏色用 `ColorToken`、`Hue` 或 iOS 的系統色'],
  [/\bsystem(?:Font\(ofSize)?(?:\(size)?:|\bcustom\("|\bUIFont\(/, '字用 iOS 的文字樣式，不寫大小和字型', ownDrawing],
  [/\.shadow\(|\.cornerRadius\(|\.clipShape\(|\.glassEffect\(|\.background\(.*, in: /, '卡片、圓角、陰影和玻璃由 iOS 或元件決定', ownDrawing],
  [/\bstruct \w+[^{]*:[^{]*\b\w+Style\b|\.appearance\(\)/, '控制項的樣子由 iOS 決定，不自己做一種'],
  [/\bNavigationSplitViewVisibility\.automatic\b|\bcolumnVisibility: \.constant\(\.automatic\)/, '`.automatic` 少排一欄，打開的 iPhone Duo 看不到清單：寫 `.doubleColumn`'],
  [/\bicon: \{\s*Avatar\([^{}]*size: \.bar/, '標題列上人的照片直接放 `Avatar(…, size: .bar)`：包進 `Label`，iOS 只拿走裡面的圖，變成方的'],
  [/\b(?:WKWebView|WebView)\(/, '網頁包成 app，App Review 4.2 不收'],
]
export const linesNotForProducts = (sources) => sources.flatMap(({ file, text }) => {
  const code = bare(text).split('\n')
  return text.split('\n').flatMap((line, index) => notForProducts
    // What stands in a string only counts where the rule asks for it.
    .filter(([rule]) => rule.test(code[index]) || (/"/.test(rule.source) && !/^\s*\/\//.test(line) && rule.test(line)))
    .map(([, fault, more]) => ({ file, index, fault, ...more })))
})

const saysNot = /不(?:寫|用|要|准|加)[^。；|\n]*/g
/** The code of a specification, but for a sentence or a line that says not to. */
const codeIn = (text) => [
  ...[...text.matchAll(/^```swift\n([\s\S]*?)^```/gm)].map(([, code]) => code.split('\n').filter((line) => line.search(saysNot) < 0).join('\n').replace(/\/\/.*/g, '')),
  // `Layout.spec.md` is a file and teaches no `Layout`.
  ...[...text.replace(saysNot, '').matchAll(/`([^`\n]+)`/g)].map(([, code]) => code).filter((code) => !/\.(?:md|json|swift|txt|ts)$/.test(code)),
]
/** What a specification tells people to write: every name in its code. */
export const taughtBy = (specifications) => new Set(specifications.flatMap(codeIn).flatMap((code) => [...code.matchAll(/\b[A-Za-z]\w+/g)].map(([name]) => name)))

/** What a modifier changes: the first name of everything that stands before it. */
function ownerOf(code, at) {
  for (let from = at; ;) {
    const before = code.slice(0, from).trimEnd()
    from = before.length
    if (/[)\]}]$/.test(before)) {
      let depth = 0
      do depth += { ')': 1, ']': 1, '}': 1, '(': -1, '[': -1, '{': -1 }[code[--from]] ?? 0
      while (depth > 0 && from > 0)
    } else {
      const word = /\.?\w+$|\w+:$/.exec(before)?.[0]
      if (!word) return
      if (/^\w+$/.test(word)) return word
      from -= word.length
    }
  }
}

/** Every call, and every condition with the first call behind it. Of `a && b` only `b`: what comes before belongs to the app. */
function callsIn(text) {
  const code = bare(text)
  const oneLine = (part) => part.replace(/(^|\s)\/\/.*/g, '').replace(/\s+/g, ' ').trim()
  const last = (part) => part.replace(/^[^,]*&&\s*/, '')
  const calls = [...code.matchAll(/\.?\b[A-Za-z]\w*\(/g)].flatMap(({ index: at, 0: name }) => {
    const end = closing(code, at + name.length - 1)
    return end < 0 ? [] : [{ at, end: end + 1, says: oneLine(`${name}${last(text.slice(at + name.length, end))})`) }]
  })
  const conditions = [...code.matchAll(/\bif ([^{\n]+)\{\s*(?=\w+\()/g)].flatMap(({ index: at, 0: found, 1: condition }) => {
    const first = calls.find((call) => call.at === at + found.length)
    return first ? [{ at, end: at + 3 + condition.length, says: oneLine(`if ${last(condition.replace(/^.*,/, ''))} ${first.says}`) }] : []
  })
  return [...calls, ...conditions].map((call) => ({ ...call, get owner() { return ownerOf(code, call.at) } }))
}

/** The parts of a specification for those who change the component: what it does inside, and why. Who makes a product does not need them. */
export const reasons = ['從 iOS 拿的', '不是 iOS 給的', '參考']
const inside = new RegExp(`^## (?:${reasons.join('|')})$[^]*?(?=^## |(?![^]))`, 'gm')
/** The code that a specification gives to those who use the component. */
export const codeForProducts = (specification) => codeIn(specification.replace(inside, ''))

/**
 * The same sources without the calls that a specification writes the same way: it has the reason, so no product has to give one.
 * `onlyThere`: the call has to change the same thing as in the specification. A half round button of Apple makes no label half round.
 */
export function withoutTaught(sources, specifications, { onlyThere = false } = {}) {
  const nameOf = (call) => (onlyThere && call.says.startsWith('.') ? `${call.owner}${call.says}` : call.says)
  const taught = new Set(specifications.flatMap(codeForProducts).flatMap(callsIn).filter((call) => !onlyThere || !call.says.startsWith('.') || call.owner).map(nameOf))
  return sources.map((source) => ({
    ...source,
    whole: source.text,
    text: callsIn(source.text).filter((call) => taught.has(nameOf(call)))
      .reduce((text, { at, end }) => text.slice(0, at) + text.slice(at, end).replace(/[^\n]/g, ' ') + text.slice(end), source.text),
  }))
}

/**
 * Whatever of iOS changes how something looks, and stands in no specification. The rules above know what somebody did wrong
 * once; this one finds what nobody has done yet. `look` are the names, `taught` those in the specifications.
 */
export const lookNotTaught = (sources, { look, taught, hasReason }) => {
  const own = new Set(sources.flatMap(({ text }) => [...bare(text).matchAll(/\b(?:struct|class|enum|func|typealias|(?:let|var)(?= gradient\b)) (\w+)/g)].map(([, name]) => name)))
  const asks = new Set(look.filter((name) => !taught.has(name) && !own.has(name)))
  return sources.flatMap(({ file, text }) => {
    const lines = text.split('\n')
    const code = bare(text)
    const used = [...code.matchAll(/\.(gradient\b|[a-z]\w*(?=\s*[({]))|(?<![\w.])([A-Z]\w*)\s*(?=[({<])|:[^{\n]*\b([A-Z]\w*)\b(?=[^{\n]*\{)/g)]
      .map((found) => ({ name: found[1] ?? found[2] ?? found[3], isModifier: Boolean(found[1]), index: lineAt(code, found.index) }))
    // All that a type is, such as `struct Flow: Layout, Sendable {`.
    const is = [...code.matchAll(/\b(?:struct|class|enum|actor|extension)\s+\w[^:{]*:([^{]*)\{/g)].flatMap(({ index, 0: found, 1: list }) => [...list.matchAll(/\b[A-Z]\w*/g)]
      .map((one) => ({ name: one[0], isModifier: false, index: lineAt(code, index + found.length - 1 - list.length + one.index) })))
    return [...new Map([...used, ...is].map((one) => [`${one.index} ${one.name}`, one])).values()]
      .filter(({ name, index }) => asks.has(name) && !hasReason(lines, index))
      .map(({ name, isModifier, index }) => ({ file, index, fault: `\`${isModifier ? '.' : ''}${name}\` 會改外觀，沒有一份規格教過`, ...ownDrawing }))
  })
}

/** A view with the name of one of the library, or one that ends so and does not use it. */
export const madeAgain = (sources, libraryViews) => sources.flatMap(({ file, text }) => blocksOf(bare(text)).flatMap(({ opener, from, inner }) => {
  const name = /\bstruct (\w+)[^{]*:[^{]*\bView\b/.exec(opener)?.[1]
  const same = name && [...libraryViews].filter((view) => name.endsWith(view)).toSorted((a, b) => b.length - a.length)[0]
  return same && (name === same || !new RegExp(`\\b${same}\\b`).test(inner)) ? [{ file, index: from, fault: `元件庫有 \`${same}\`，不自己做一個` }] : []
}))
