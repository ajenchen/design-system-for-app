// How far the cards of a page are from each other and from what stands above the first one. The rules are the table
// 「卡片上面留多少」 in Layout.spec.md.
import assert from 'node:assert/strict'

/** Every place between two groups has two halves. A title or a note takes the place of its half. */
const half = 17.5
const whole = half * 2
/** iOS draws a low sheet a little smaller than it says. */
const slack = 1.6

/** Pages that do the same job as one screen of an Apple app, which has another distance. */
const copies = [
  // https://apps.apple.com/tw/app/id899247664: the row that adds a photo, and the photos below it.
  { gap: 15, name: 'TestFlight 的「Send Feedback」', isPage: (ours) => ours.some(({ type }) => type === 'AttachmentGrid') },
]

/** The sheet of Apple itself. */
const sheetOfApple = 'sharelink-sheet'

const sum = (cells) => cells.reduce((all, { height }) => all + height, 0)
const round = (number) => Math.round(number * 10) / 10

/**
 * @param cards Rows on one ground, each with its `rows`.
 * @param tops For each list that nobody has scrolled its first row, the lower edge of the bar, and the lowest control
 *   that is fixed between them.
 */
export function wrongGaps({ example, ours, cells, cards, tops }) {
  if (example === sheetOfApple) return []
  const copy = copies.find(({ isPage }) => isPage(ours))
  const found = []
  const isCard = (cell) => cards.some(({ rows }) => rows.includes(cell))
  const say = (a, b, by, wanted) => {
    if (Math.abs(by - wanted) > slack) found.push({ a, b, by, wanted: round(wanted) })
  }
  cards.forEach((card, index) => {
    const above = cards.slice(0, index).findLast((other) => other.list === card.list && Math.abs(other.x - card.x) < 1.5)
    if (!above) return
    const between = cells.filter((cell) => cell.list === card.list && cell.y > above.bottom - 1 && cell.bottom < card.y + 1)
    // Nor is a row that somebody swipes to the side a distance.
    if (between.length > 2 || between.some(({ x }) => Math.abs(x - card.x) > 1.5)) return
    const by = card.y - above.bottom
    if (copy && Math.abs(by - sum(between) - copy.gap) <= slack) return
    // What is between two cards can also be a row without a ground, or a card that a keyboard covers. Each of them
    // brings one half or two.
    const halves = Math.round((by - sum(between)) / half)
    const isRight = between.length > 0 && halves > 2 - between.length && halves <= 4
    say(above, card, by, sum(between) + half * (isRight ? halves : 2 - between.length))
  })
  for (const { first, edge, control } of tops) {
    // The first column has the look of a sidebar, where only the chosen row has a ground.
    const rows = cells.filter(({ list }) => list === first.list)
    if (rows.filter(isCard).length < rows.length / 2) continue
    const by = first.y - (control ?? edge).bottom
    // The title of a group touches its card. Above it iOS keeps nothing, so it begins at the edge of the bar.
    // The head of an item is the title of a group without rows, so the next card is as far away as from another card.
    const isHead = ours.some(({ type, y, bottom }) => type === 'ItemHeader' && y > first.y - 1 && bottom < first.bottom + 1)
    const isTitle = !isCard(first) && (isHead || rows.some((cell) => isCard(cell) && Math.abs(cell.y - first.bottom) < 1))
    // With nothing of ours above it, iOS keeps 35 below a small title of the page and nothing below a large one.
    if (!control) say(edge, first, by, isTitle || by <= slack ? 0 : whole)
    else say(control, first, by, !isTitle ? whole : by < slack ? 0 : 10)
  }
  return found
}

export function selftest() {
  const list = {}
  const at = (y, height) => ({ list, x: 16, y, height, bottom: y + height })
  const card = (y, height = 52.3) => ({ ...at(y, height), rows: [] })
  const page = (cards, others = [], tops = [], ours = []) => {
    for (const one of cards) one.rows.push(one)
    return wrongGaps({ example: 'page', ours, cells: [...cards, ...others], cards, tops }).map(({ by, wanted }) => `${round(by)} ${wanted}`)
  }
  const top = (first, control) => page([first.rows ? first : card(first.bottom)], first.rows ? [] : [first], [{ first, edge: { bottom: 160 }, control }])
  const bare = at(195, 90)
  const control = { bottom: 150 }
  // As in ioslayout-groups-inline.
  assert.deepEqual(page([card(151), card(238.3)]), [])
  assert.deepEqual(page([card(238.3), card(348.7)], [at(308.3, 40.3)]), [])
  assert.deepEqual(page([card(348.7), card(448)], [at(401, 29.7)]), [])
  assert.deepEqual(page([card(448), card(570.3)], [at(500.3, 29.7), at(530, 40.3)]), [])
  assert.deepEqual([top(card(195)), top(card(160)), top(at(160, 40.3))], [[], [], []])
  assert.deepEqual([top(card(185), control), top(at(160, 40.3), control)], [[], []])
  assert.deepEqual(page([card(151), card(218.3)], [], [], [{ type: 'AttachmentGrid' }]), [])
  // A row of controls that keeps its own 10 on top of the 35 of the list, or alone.
  assert.deepEqual([top(card(195), control), top(card(160), control)], [['45 35'], ['10 35']])
  assert.deepEqual([top(card(178)), top(at(178, 40.3))], [['18 35'], ['18 0']])
  // The same 35 above the title of a group.
  assert.deepEqual([top(at(195, 40.3)), top(at(185, 40.3), control)], [['35 0'], ['35 10']])
  // The head of an item, as in team-work-fields.
  const head = at(157, 102.7)
  const isHead = [{ type: 'ItemHeader', y: 167.2, bottom: 259.5 }]
  assert.deepEqual(page([card(294.7)], [head], [{ first: head, edge: { bottom: 157 }, control: { bottom: 147 } }], isHead), [])
  assert.deepEqual(page([card(294.7)], [head], [{ first: head, edge: { bottom: 157 }, control: { bottom: 112 } }], isHead), ['45 10'])
  // A row without a ground, as a photo, is no title.
  assert.deepEqual(page([card(320)], [bare], [{ first: bare, edge: { bottom: 160 } }]), [])
  assert.deepEqual(page([card(151), card(219.3)]), ['16 35'])
  assert.deepEqual(page([card(238.3), card(340.7)], [at(300.4, 40.3)]), ['50.1 57.8'])
}
