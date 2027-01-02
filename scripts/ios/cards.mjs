// How far the cards of a page are from each other, from what stands above the first one, and from the sides of their list.
// The rules are the tables 「卡片上面留多少」 and 「左右邊距」 in Layout.spec.md.
import assert from 'node:assert/strict'
import { round } from './boxes.mjs'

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
    // The photos keep that distance on both sides.
    if (copy && [1, 2].some((sides) => Math.abs(by - sum(between) - sides * copy.gap) <= slack)) return
    // What is between two cards can also be a row without a ground, or a card that a keyboard covers. Each of them
    // brings one half or two.
    const halves = Math.round((by - sum(between)) / half)
    const isRight = between.length > 0 && halves > 2 - between.length && halves <= 4
    say(above, card, by, sum(between) + half * (isRight ? halves : 2 - between.length))
  })
  for (const { first, edge, control } of tops) {
    const rows = cells.filter(({ list }) => list === first.list)
    // The first column has the look of a sidebar, where only the chosen row has a ground, also when it is the only row.
    const others = rows.filter(({ isSelected }) => !isSelected)
    if (others.filter(isCard).length < Math.max(1, others.length / 2)) continue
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

function provesGaps() {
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
  assert.deepEqual(page([card(156.3), card(596)], [at(223.7, 317), at(555.7, 40.3)], [], [{ type: 'AttachmentGrid' }]), [])
  // A row of controls that keeps its own 10 on top of the 35 of the list, or alone.
  assert.deepEqual([top(card(195), control), top(card(160), control)], [['45 35'], ['10 35']])
  assert.deepEqual([top(card(178)), top(at(178, 40.3))], [['18 35'], ['18 0']])
  // The chosen row of a sidebar, the only one found, as in search-scopes-beside-duo.
  assert.deepEqual(top({ ...card(160), isSelected: true }, control), [])
  // The same 35 above the title of a group.
  assert.deepEqual([top(at(195, 40.3)), top(at(185, 40.3), control)], [['35 0'], ['35 10']])
  // The head of a page whose name people write, as in itemheader-write.
  const head = at(157, 102.7)
  const isHead = [{ type: 'ItemHeader', y: 167.2, bottom: 259.5 }]
  assert.deepEqual(page([card(294.7)], [head], [{ first: head, edge: { bottom: 157 }, control: { bottom: 147 } }], isHead), [])
  assert.deepEqual(page([card(294.7)], [head], [{ first: head, edge: { bottom: 157 }, control: { bottom: 112 } }], isHead), ['45 10'])
  // A row without a ground, as a photo, is no title.
  assert.deepEqual(page([card(320)], [bare], [{ first: bare, edge: { bottom: 160 } }]), [])
  assert.deepEqual(page([card(151), card(219.3)]), ['16 35'])
  assert.deepEqual(page([card(238.3), card(340.7)], [at(300.4, 40.3)]), ['50.1 57.8'])
}

// ── The sides ─────────────────────────────────────────────────────────────────────────────────────────────────────────
// iOS puts the cards too near to them as soon as the list has a bar (iosfaults-list-beside-sidebar).

/** An iPhone, a sheet, the first column of an iPad; a page of an iPad or an open iPhone Duo. */
const margins = [16, 20]
/** The camera of a turned iPhone 18 Pro takes as much room on both sides. */
const phone = { width: 874, height: 402, room: 62 }
/** The column of the system on an iPhone Duo. Beside it iOS adds no margin. */
const column = 84
/** What iOS keeps free on both sides of the fold where a page lies on one half. */
const fold = 40

/** Where that column can stand: beside the camera. Folded, people turn the iPhone Duo to either side, and open and upright it has none. */
function sidesOfColumn({ width, height }) {
  if (height > width && width > 600) return [undefined]
  return width > height && height < 500 ? ['x', 'right'] : ['right']
}
const isNear = (a, b) => Math.abs(a - b) <= slack

/** What iOS keeps free on one side of a list that begins or ends at `edge`. */
function wantedAt(edge, side, { example, screen, atColumn }) {
  const isAtScreen = Math.abs(edge - screen[side]) < 1
  if (screen.width === phone.width && screen.height === phone.height && isAtScreen) return [phone.room + margins[0]]
  if (!/-duo(?:-folded|-half)?$/.test(example)) return margins
  if (Math.abs(edge - screen.width / 2) < 2) return [...margins, fold]
  // A sheet leaves a part of that column free itself.
  if (side === atColumn && Math.abs(edge - screen[side]) < 16) return [column - Math.abs(edge - screen[side])]
  return margins
}

/**
 * @param lists Every list of the page, also those without cards: a sidebar covers the list beside it.
 * @param cards Rows on one ground, each with its `list`.
 */
export function wrongSides({ example, screen, lists, cards }) {
  if (screen.width > screen.height && screen.height === phone.height && screen.width !== phone.width) return []
  return lists.flatMap((list) => {
    // Not the cells of a row of pictures.
    const own = cards.filter((card) => card.list === list && card.width > list.width * 0.4)
    if (own.length === 0) return []
    const begins = Math.max(list.x, ...lists.filter((one) => one !== list && one.x < list.x + 1 && one.right <= own[0].x + 1).map(({ right }) => right))
    const places = own.map((card) => ({ card, left: card.x - begins, right: list.right - card.right }))
    // Somebody swipes one row to the side. The others stand where they stood.
    const same = (one) => places.filter((other) => isNear(one.left, other.left) && isNear(one.right, other.right)).length
    const { card, left, right } = places.toSorted((a, b) => same(b) - same(a))[0]
    // The only row there is.
    if (Math.min(left, right) < -slack) return []
    const wrongWith = (atColumn) => [['左', left, wantedAt(begins, 'x', { example, screen, atColumn })], ['右', right, wantedAt(list.right, 'right', { example, screen, atColumn })]]
      .filter(([, by, wanted]) => !wanted.some((one) => isNear(by, one)))
    return sidesOfColumn(screen).map(wrongWith).reduce((best, one) => (one.length < best.length ? one : best))
      .map(([side, by, wanted]) => ({ card, list, side, by: round(by), wanted: wanted.map(round).join('或') }))
  })
}

function provesSides() {
  const box = (x, y, width, height) => ({ x, y, width, height, right: x + width, bottom: y + height })
  const page = (example, screen, ...cards) => {
    const list = box(0, 0, screen.width, screen.height)
    const sidebar = box(0, 0, 320, screen.height)
    const lists = screen.width > 500 && screen !== turned ? [sidebar, list] : [list]
    const rows = cards.map(([x, right]) => ({ ...box(x, 200, right - x, 52), list }))
    return wrongSides({ example, screen, lists, cards: rows.map((row) => ({ ...row, rows: [row] })) }).map(({ side, by }) => `${side} ${by}`)
  }
  const [upright, turned, pad, duo] = [box(0, 0, 402, 874), box(0, 0, 874, 402), box(0, 0, 820, 1180), box(0, 0, 951, 669)]
  const alone = (screen, ...sides) => {
    const [list, row] = [box(0, 0, screen.width, screen.height), box(sides[0], 200, sides[1] - sides[0], 52)]
    return wrongSides({ example: 'x-duo', screen, lists: [list], cards: [{ ...row, list, rows: [row] }] }).map(({ side, by }) => `${side} ${by}`)
  }
  // The iPhone Duo folded, folded and turned, open and turned: equipment-loan-fold.
  assert.deepEqual([alone(box(0, 0, 466, 678), 20, 382), alone(box(0, 0, 678, 466), 84, 658), alone(box(0, 0, 669, 951), 20, 649)], [[], [], []])
  assert.deepEqual([alone(box(0, 0, 678, 466), 20, 594), alone(box(0, 0, 678, 466), 84, 594)], [[], ['右 84']])
  assert.deepEqual([alone(box(0, 0, 678, 466), 20, 658), alone(box(0, 0, 669, 951), 20, 585)], [['左 20'], ['右 84']])
  assert.deepEqual(page('x', upright, [16, 386]), [])
  assert.deepEqual(page('x', turned, [78, 796]), [])
  assert.deepEqual(page('x-ipad', pad, [340, 800]), [])
  assert.deepEqual(page('x-duo', duo, [340, 867]), [])
  // One row that somebody swipes.
  assert.deepEqual(page('x', upright, [-114, 256], [16, 386], [16, 386]), [])
  assert.deepEqual(page('x', upright, [185, 587]), [])
  // As iOS leaves them beside a bar: segmentedcontrol-views/landscape, with half a repair, iosfaults-list-beside-sidebar.
  assert.deepEqual(page('x', turned, [70, 804]), ['左 70', '右 70'])
  assert.deepEqual(page('x', turned, [78, 804]), ['右 70'])
  assert.deepEqual(page('x-ipad', pad, [328, 800]), ['左 8'])
  assert.deepEqual(page('x-duo', duo, [320, 867]), ['左 0'])
}

export function selftest() {
  provesGaps()
  provesSides()
}
