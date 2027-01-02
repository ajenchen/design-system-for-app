// What VoiceOver reads of a row, a button or a switch that is one element: every text that stands in it once, and no text
// more often. SwiftUI joins what the parts say, also what a part says that nobody sees, such as the name of a switch
// without its label, and the name of a field in the name of its stepper. iOS reads its own rows once: `layout-rows-ios`.
// And what people write in has a name: with only 「36人」 nobody knows which number it is.
import assert from 'node:assert/strict'

const partsOf = (label) => label.split('、').map((part) => part.trim()).filter(Boolean)
const count = (parts, part) => parts.filter((one) => one === part).length

/** The texts and pictures with a name in a thing, without those that only repeat what lies in them. */
function drawn(node) {
  const inner = (node.children ?? []).flatMap((child) => [...drawn(child)])
  const isDrawn = ['Text', 'Image', 'Link', 'TextField', 'TextEditor'].includes(node.type) && node.label
  return isDrawn && !inner.some((one) => partsOf(node.label).includes(one.label)) ? [node] : inner
}

/**
 * Each thing that says something more often than it is written in it: `{ type, label, part, frame }`. The name of a stepper
 * lies beside it, so a thing without texts is compared with those beside it. The name of a field is not written there.
 */
export function saidTwice(node, beside = []) {
  const own = drawn({ ...node, type: undefined })
  const said = node.label ? partsOf(node.label) : []
  const written = (own.length > 0 ? own : beside).flatMap((one) => partsOf(one.label))
  const part = said.find((one) => written.includes(one) && count(said, one) > count(written, one))
  if (part) return [{ type: node.type, label: node.label, part, frame: node.frame }]
  const inside = own.filter(({ type }) => type !== 'TextField')
  return (node.children ?? []).flatMap((child) => saidTwice(child, inside.length > 0 ? inside : beside))
}

/** Each field of one line without a name; a text of several lines can also be one to read. Ours get theirs from `.accessibilityLabel`. */
export function nameless(node) {
  const isField = ['TextField', 'SecureTextField'].includes(node.type) && !node.label
  return isField ? [{ type: node.type, value: node.value ?? '', frame: node.frame }] : (node.children ?? []).flatMap(nameless)
}

export function selftest() {
  const field = (label) => ({ type: 'Cell', children: [{ type: 'Text', label: '押金' }, { type: 'TextField', label, value: '1,500元' }] })
  assert.deepEqual([field(), field('押金')].map((one) => nameless(one).map(({ value }) => value)), [['1,500元'], []])
  const text = (label) => ({ type: 'Text', label })
  const says = (type, label, ...children) => saidTwice({ type: 'Cell', children: [{ type, label, children }] }).map(({ part }) => part)
  const toggle = { type: 'Toggle', value: '1' }
  assert.deepEqual([says('Toggle', '提醒、提醒', text('提醒'), toggle), says('Toggle', '提醒', text('提醒'), toggle)], [['提醒'], []])
  const menu = { type: 'Button', label: '週六', children: [text('週六')] }
  assert.deepEqual([says('Button', '場次、週六、週六', text('場次'), menu), says('Button', '場次、週六', text('場次'), menu)], [['週六'], []])
  const named = (label) => ({ type: 'TextField', label, value: '120張' })
  // Also on a page that is no list, where the title says the same once more.
  const stepper = (label, ...beside) => saidTwice({ type: 'Application', children: [text('傳單'), { type: 'Other', children: [...beside, { type: 'Stepper', label, children: [
    { type: 'Button', label: `${label}, 減量` }, { type: 'Button', label: `${label}, 增量` },
  ] }] }] }).map(({ type, part }) => `${type} ${part}`)
  assert.deepEqual(stepper('傳單、傳單', text('傳單'), named('傳單')), ['Stepper 傳單'])
  assert.deepEqual([stepper('傳單', text('傳單'), named('傳單')), stepper('傳單、傳單', text('傳單'), text('傳單'))], [[], []])
  assert.deepEqual(stepper('海報', text('傳單'), named('傳單、傳單')), ['TextField 傳單'])
  // The name and the note are the same, or one text has the same word twice.
  assert.deepEqual(says('Button', '三腳架、三腳架', text('三腳架'), text('三腳架')), [])
  assert.deepEqual(says('Text', '捲尺、鉛筆、捲尺'), [])
  assert.deepEqual(says('Button', '帶捲尺、鉛筆、捲尺、週六', text('帶捲尺、鉛筆、捲尺'), text('週六')), [])
}
