// Where something is on a recorded screen, in points. A recording says it as `[x, y, width, height]`.

export const toRect = ([x, y, width, height]) => ({ x, y, width, height })
export const right = (rect) => rect.x + rect.width
export const bottom = (rect) => rect.y + rect.height
export const box = ([x, y, width, height]) => ({ x, y, width, height, right: x + width, bottom: y + height })
export const holds = (outer, inner, slack = 1.5) => inner.x >= outer.x - slack && inner.y >= outer.y - slack
  && right(inner) <= right(outer) + slack && bottom(inner) <= bottom(outer) + slack
/** An element of a screen, and everything in it. */
export const flat = (node) => [node, ...(node.children ?? []).flatMap(flat)]
export const round = (number) => Math.round(number * 10) / 10 || 0
/** Whether a page is read from right to left: a picture in that state, or a recording made for it. `icon-mirrored` only shows such symbols. */
export const isMirrored = (recording, state) => /^mirrored\b/.test(state) || /-rtl\b/.test(recording)
