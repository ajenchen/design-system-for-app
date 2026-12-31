// How far the cards of a page stand from the sides of their list. iOS puts them too near as soon as the list has a bar
// (iosfaults-list-beside-sidebar). The rules are the table 「左右邊距」 in Layout.spec.md.
import assert from 'node:assert/strict'

/** iOS draws a low sheet a little smaller than it says. */
const slack = 1.6
/** An iPhone, a sheet, the first column of an iPad; a page of an iPad or an open iPhone Duo. */
const margins = [16, 20]
/** The camera of a turned iPhone 18 Pro takes as much room on both sides. */
const phone = { width: 874, height: 402, room: 62 }
/** The column of the system on an iPhone Duo. Beside it iOS adds no margin. */
const column = 84
/** What iOS keeps free on both sides of the fold where a page lies on one half. */
const fold = 40

const round = (number) => Math.round(number * 10) / 10
/** Where that column stands: beside the camera. Somebody can turn the iPhone Duo, and open and upright it has none. */
function sideOfColumn({ width, height }) {
  if (height > width && width > 600) return
  return width > height && height < 500 ? 'x' : 'right'
}
const isNear = (a, b) => Math.abs(a - b) <= slack

/** What iOS keeps free on one side of a list that begins or ends at `edge`. */
function wantedAt(edge, side, { example, screen }) {
  const isAtScreen = Math.abs(edge - screen[side]) < 1
  if (screen.width === phone.width && screen.height === phone.height && isAtScreen) return [phone.room + margins[0]]
  if (!/-duo(?:-folded|-half)?$/.test(example)) return margins
  if (Math.abs(edge - screen.width / 2) < 2) return [...margins, fold]
  // A sheet leaves a part of that column free itself.
  if (side === sideOfColumn(screen) && Math.abs(edge - screen[side]) < 16) return [column - Math.abs(edge - screen[side])]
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
    return [['左', left, wantedAt(begins, 'x', { example, screen })], ['右', right, wantedAt(list.right, 'right', { example, screen })]]
      .filter(([, by, wanted]) => !wanted.some((one) => isNear(by, one)))
      .map(([side, by, wanted]) => ({ card, list, side, by: round(by), wanted: wanted.map(round).join('或') }))
  })
}

export function selftest() {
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
  // The iPhone Duo folded, folded and turned, open and turned: team-work-fold.
  assert.deepEqual([alone(box(0, 0, 466, 678), 20, 382), alone(box(0, 0, 678, 466), 84, 658), alone(box(0, 0, 669, 951), 20, 649)], [[], [], []])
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
