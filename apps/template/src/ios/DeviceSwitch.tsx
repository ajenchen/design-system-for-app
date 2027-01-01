import { Fragment, useLayoutEffect, useRef, type ReactNode } from 'react'
import { SegmentedControl, SegmentedControlItem } from '@qijenchen/design-system'
import { UPDATE_STORY_ARGS } from 'storybook/internal/core-events'
import { addons } from 'storybook/preview-api'
import { useRecorded } from './converted.ts'
import { devices, type Device } from './graph.ts'
import type { recordedStory } from './RecordedApp.tsx'

type Canvas = ReturnType<typeof recordedStory>
type Board = { device: Device; story: string; canvas: Canvas }

const every = Object.keys(devices) as Device[]

/** The device that somebody chose last, in any flow or example. A browser can refuse to keep it, and then nothing is remembered. */
const remembered = {
  key: 'ios-flow-device',
  read() {
    try {
      return localStorage.getItem(this.key)
    } catch {
      return null
    }
  },
  write(device: Device) {
    try {
      localStorage.setItem(this.key, device)
    } catch {
      // Nothing to do: the switch still works.
    }
  },
}

/**
 * One board for all devices of a flow or of an example. The switch above it changes the pictures, the arrows and the places
 * that are tapped at once, because each device has a recording of its own. The first story opens on the device that was
 * chosen last; the story of another device opens on that one, so that a link shows what its sender saw. `notRecorded` is
 * shown until somebody has recorded one of them. `offers` are the devices in the switch. With one there is no switch.
 * `usePictures` says what is recorded.
 */
export function onDevices(own: Device, boards: Board[], notRecorded: ReactNode, offers = every, usePictures = useRecorded): Canvas {
  const { canvas } = boards.find((one) => one.device === own)!
  const isFirst = boards[0].device === own
  const render: Canvas['render'] = (args, context) => {
    // One screen alone, or the tool that reads the definition of the flow.
    if (args.node !== 'overview' || context.loaded?.definition) return canvas.render!(args, context)
    return (
      <DeviceBoard
        wanted={((args as { device?: string }).device ?? (isFirst ? remembered.read() : undefined) ?? own) as Device}
        boards={boards}
        offers={offers}
        usePictures={usePictures}
        notRecorded={notRecorded}
        choose={(device) => {
          remembered.write(device)
          addons.getChannel().emit(UPDATE_STORY_ARGS, { storyId: context.id, updatedArgs: { device } })
        }}
        draw={(one) => one.canvas.render!(args, one.device === own ? context : { ...context, id: one.story, loaded: {} })}
      />
    )
  }
  return {
    ...canvas,
    argTypes: {
      ...canvas.argTypes,
      device: { type: { name: 'string' }, options: every, control: false, table: { disable: true } },
    },
    render,
  } as Canvas
}

/**
 * The bar stands above the canvas, which otherwise takes the whole window. Dev Mode keeps what the pointer met last outside
 * of the canvas, and shows that again in place of what somebody clicks on a screen. So the pointer goes through the words,
 * and in Dev Mode the canvas lies over the bar too.
 */
const css = `
.flow-board { position: relative; display: flex; flex-direction: column; height: 100dvh; background: var(--surface); }
.flow-board .uf-app { flex: 1; min-height: 0; height: auto; }
.flow-board .uf-app[data-inspect=true]::before { content: ''; position: absolute; inset: auto 0 100%; height: 100dvh; }
.flow-board:not([data-ready]) .uf-scroll { visibility: hidden; }
.flow-board:not([data-ready])::after {
  content: '讀取畫面中⋯'; position: absolute; inset: 50% 0 auto; pointer-events: none; text-align: center; color: var(--fg-secondary); font-size: var(--font-body-size);
}
.flow-devices {
  isolation: isolate; display: flex; flex-wrap: wrap; align-items: center; gap: var(--layout-space-tight) calc(2 * var(--layout-space-tight));
  padding: var(--layout-space-tight) calc(2 * var(--layout-space-tight)); border-bottom: 1px solid var(--border-opaque);
}
.flow-devices p { margin: 0; color: var(--fg-secondary); font-size: var(--font-body-size); line-height: 1.5; }
@media (max-width: 640px) { .flow-devices .flow-phone { display: none; } }
`

type Choice = {
  wanted: Device
  boards: Board[]
  offers: Device[]
  usePictures: typeof useRecorded
  notRecorded: ReactNode
  choose: (device: Device) => void
  draw: (board: Board) => ReactNode
}

function DeviceBoard(props: Choice) {
  const recorded = props.usePictures()
  if (!recorded) return <p role="status" className="document-text p-[var(--layout-space-loose)]">讀取畫面中⋯</p>
  const present = props.boards.filter(({ story }) => recorded[story])
  if (present.length === 0) return props.notRecorded
  const shown = present.find(({ device }) => device === props.wanted) ?? present[0] ?? props.boards[0]
  return <Shown {...props} shown={shown} present={present} />
}

function Shown({ wanted, boards, offers, choose, draw, shown, present }: Choice & { shown: Board; present: Board[] }) {
  const board = useRef<HTMLDivElement>(null)
  /** What was in view before the switch, and how large we made it: a point keeps its size however often somebody switches. */
  const before = useRef<View>(undefined)
  const made = useRef<{ points: number; wanted: number }>(undefined)
  const { device, story } = shown
  // A flow can lack the recording of the iPhone. Then the first one that there is gives the size of a point.
  const first = (present[0] ?? boards[0]).story

  // The screens stay hidden until they are as large as they have to be, so that nothing jumps under a finger.
  useLayoutEffect(() => {
    const abort = new AbortController()
    const { signal } = abort
    // Nothing is enlarged on the first device, so there is nothing to wait for.
    if (story !== first || before.current) board.current!.removeAttribute('data-ready')
    void (async () => {
      const [width, firstWidth] = await Promise.all([widthOf(story, signal), widthOf(first, signal)])
      if (!width || !firstWidth) return
      const wider = width / firstWidth
      if (!(await fitted(board.current!, width, signal))) return
      const now = viewOf(board.current!)!
      const wantedPoints = before.current?.points ?? now.points * wider
      await enlarge(board.current!, wantedPoints, before.current?.task, signal)
      made.current = { points: viewOf(board.current!)!.points, wanted: wantedPoints }
      // A task that is chosen in the bar of the canvas fits into it again.
      board.current!.addEventListener(
        'click',
        ({ target }) => {
          const button = (target as Element).closest<HTMLElement>('.uf-toolbar nav button')
          if (wider <= 1 || !button || !button.previousElementSibling) return
          const { points } = viewOf(board.current!)!
          void still(board.current!, signal).then(() => {
            const fits = viewOf(board.current!)!.points
            if (fits !== points) return enlarge(board.current!, fits * wider, button.textContent!, signal)
            goTo(board.current!, button.textContent!)
          }, () => undefined)
        },
        { capture: true, signal }
      )
    })().catch((error) => {
      if (!signal.aborted) throw error
    }).finally(() => signal.aborted || board.current!.setAttribute('data-ready', ''))
    return () => abort.abort()
  }, [story, first])

  const missing = offers.filter((one) => !present.some((other) => other.device === one))
  const names = (some: Device[]) => some.map((one) => devices[one].choice).join('、')
  return (
    <div className="flow-board" ref={board} data-ready={story === first ? '' : undefined}>
      <style>{css}</style>
      {offers.length > 1 && <div className="flow-devices">
        <SegmentedControl
          size="sm"
          aria-label="裝置"
          value={device}
          onValueChange={(value) => {
            const view = viewOf(board.current!)
            const isAsMade = view && made.current && Math.abs(view.points / made.current.points - 1) < 0.01
            before.current = view && isAsMade ? { ...view, points: made.current!.wanted } : view
            choose(value as Device)
          }}
        >
          {offers.map((one) => (
            <SegmentedControlItem key={one} value={one} disabled={missing.includes(one)}>
              {devices[one].choice.startsWith('iPhone Duo') ? <span className="flow-phone">iPhone </span> : null}
              {devices[one].choice.replace(/^iPhone (?=Duo)/, '')}
            </SegmentedControlItem>
          ))}
        </SegmentedControl>
        {missing.length > 0 && (
          <p role="status">
            沒有錄 {names(missing)}。{missing.includes(wanted) && `這裡是 ${devices[device].choice}。`}
          </p>
        )}
      </div>}
      <Fragment key={device}>{draw(shown)}</Fragment>
    </div>
  )
}

type View = { points: number; task?: string }

/** How large a point of the screens is now, and the task that is in view when it is not the whole board. */
function viewOf(board: HTMLElement): View | undefined {
  const world = board.querySelector<HTMLElement>('.uf-world')
  if (!world) return undefined
  const points = (world.getBoundingClientRect().width / world.offsetWidth) * Number(world.dataset.base)
  const [whole, ...tasks] = board.querySelectorAll('.uf-toolbar nav button')
  if (whole?.getAttribute('aria-pressed') === 'true') return { points }
  return { points, task: tasks.find((one) => one.getAttribute('aria-pressed') === 'true')?.textContent ?? undefined }
}

/** The width of the screens of a recording, in points. */
async function widthOf(story: string, signal: AbortSignal) {
  const response = await fetch(`./ui-flow/${story}/anchors.json`, { signal })
  return response.ok ? ((await response.json()) as { width: number }).width : undefined
}

/**
 * The canvas learns the size of the screens a moment later than it stands there, and fits itself to it in that frame.
 * It never does when it cannot use the recording. Then it says so.
 */
async function fitted(board: HTMLElement, width: number, signal: AbortSignal) {
  while (Number(board.querySelector('.uf-open img')?.getAttribute('width')) !== width) {
    if (board.querySelector('.uf-alert')) return false
    await frame(signal)
  }
  await frame(signal)
  return true
}

/** The canvas moves in a transform and takes over the place of the scroll bars at the end, so nobody scrolls before that. */
async function still(board: HTMLElement, signal: AbortSignal) {
  const pane = board.querySelector<HTMLElement>('.uf-scroll')!
  do await frame(signal)
  while (pane.dataset.animating)
}

async function frame(signal: AbortSignal) {
  await new Promise((resolve) => requestAnimationFrame(resolve))
  signal.throwIfAborted()
}

/**
 * The canvas draws the screens of every device equally wide, so that a point of an iPad or an open Duo would be less than
 * half as large as one of an iPhone, and its words too small to read. This enlarges the board until a point is as large as
 * it was, and goes to the start of the task.
 */
async function enlarge(board: HTMLElement, wanted: number, task: string | undefined, signal: AbortSignal) {
  // The button of the canvas makes one step of a quarter.
  const steps = Math.ceil(Math.log(Math.min(1, wanted) / viewOf(board)!.points) / Math.log(1.25) - 0.05)
  if (steps <= 0) return
  for (let step = 0; step < steps; step += 1) board.querySelector<HTMLElement>('.uf-zoom button:last-child')!.click()
  await still(board, signal)
  // It enlarges around its middle. A flow is read from its start.
  goTo(board, task)
}

/** To the start of a task: with its name, or to its first screen when both are too high for the window. */
function goTo(board: HTMLElement, task: string | undefined) {
  const sections = [...board.querySelectorAll<HTMLElement>('.uf-journey')]
  const start = sections.find((one) => one.getAttribute('aria-label') === task) ?? sections[0]
  const pane = board.querySelector('.uf-scroll')!
  const screen = start.querySelector('.uf-frame')!
  const [from, to] = [start.getBoundingClientRect(), pane.getBoundingClientRect()]
  const top = screen.getBoundingClientRect().bottom - from.top <= to.height ? from.top : screen.querySelector('h3')!.getBoundingClientRect().top
  pane.scrollBy({ left: from.left - to.left - 24, top: top - to.top, behavior: 'instant' })
}
