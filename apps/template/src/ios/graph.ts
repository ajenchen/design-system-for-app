import type { Flow } from '@qijenchen/storybook-config/ui-flow'

// The definitions live next to the Swift code they describe (Catalog/Catalog/**/*.examples.json and *.flow.json). This
// file turns them into the graph of the flow canvas. The stories and scripts/ios/ both use it, so they cannot differ.

/**
 * The devices of the recordings. The iPhone shows everything; the others what changes with the width. An iPhone Duo is
 * open; what also differs on its outer display is recorded folded, too. On a wide one a list and what it opens stand
 * beside each other. `choice` is the name in the switch of a flow, where both sides of the Duo stand beside each other.
 */
export const devices = {
  iphone: { title: 'iPhone', choice: 'iPhone', suffix: '', isWide: false },
  ipad: { title: 'iPad', choice: 'iPad', suffix: '-ipad', isWide: true },
  duo: { title: 'iPhone Duo', choice: 'iPhone Duo 打開', suffix: '-duo', isWide: true },
  'duo-folded': { title: 'iPhone Duo 摺起', choice: 'iPhone Duo 摺起來', suffix: '-duo-folded', isWide: false },
} as const
export type Device = keyof typeof devices
/** Every device a definition is recorded on. What an iPhone cannot do says `"iphone": false`. */
export const devicesOf = (definition: { devices?: string[]; iphone?: boolean }): Device[] =>
  (Object.keys(devices) as Device[]).filter((device) =>
    device === 'iphone' ? definition.iphone !== false : definition.devices?.includes(device))

export type Example = { id: string; title: string; detail: string; proof?: boolean; only?: string; tap?: string; press?: string; swipe?: string; pull?: string; waitFor?: string; thenTap?: string; fullScreen?: boolean; devices?: string[]; iphone?: boolean }

export type Component = { component: string; group: string; summary: string; examples: Example[]; decided?: Decided[] }

/** What the user decided about some of the places where iOS is broken: his words and the day, or the specification that has them. */
export type Decided = { for: string[] } & ({ words: string; date: string } | { spec: string })

/**
 * The set of examples that shows where iOS itself is broken. It is no component: it has a page of its own instead of a
 * specification, and neither the catalog app nor the sidebar lists it. The pages of the components lead to it (`usersOf`).
 */
export const faultSet = 'IOSFaults'
/** `small-button-ours` is the screen of the fault `small-button` with what the library does instead. It is no fault. */
export const repairOf = (id: string) => `${id}-ours`
export const isRepair = ({ id }: { id: string }) => id.endsWith(repairOf(''))
/** What the test of a fault recorded besides the looks of its page, and what that shows: `look` of a fault. */
export const walkOf = (name: string, device: Device = 'iphone') => {
  const { suffix } = devices[device]
  return `${name.slice(0, name.length - suffix.length)}-walk${suffix}`
}
export const isFromTest = (look?: string) => ['end', 'written', 'chosen'].includes(look ?? '')
/** The set of whole screens that iOS draws alone. The measures of the specifications compare our screens with them. */
export const layoutSet = 'IOSLayout'
/** Proof for the components, and nothing that somebody could choose. */
export const isSet = (component: string) => component === faultSet || component === layoutSet

/**
 * A screen that only measures or tries something. It is recorded and measured as the others, but nobody should take it for
 * an example: the catalog app, the sidebar and the page of its component leave it out. A link still opens it.
 */
export const isProof = ({ component }: { component: string }, { proof }: Example) => component === layoutSet || proof === true

/** A page that tests open and measure, and nobody looks at. It has no picture, and nothing lists it. */
export const isOnlyForTests = ({ only }: Example) => only === 'test'

/** What the sidebar has a line for. */
export const isPublic = (component: { component: string }, example: Example) =>
  !isSet(component.component) && !isProof(component, example)

/** The components whose pages lead to an example of a set. */
export function usersOf(set: { component: string; examples: Example[] }, example: Example): string[] {
  if (set.component === layoutSet) return ['Layout']
  const fault = set.examples.find(({ id }) => repairOf(id) === example.id) ?? example
  return (fault as Partial<Fault>).usedBy ?? []
}

/** One of the places where iOS is broken. `title` and `detail` say what is wrong, and on which device when it is not on all. */
export type Fault = Example & {
  /** The code of iOS that shows it. */
  native: string
  /** What the library does instead. */
  instead: string
  /** What Apple writes about the way of the library, with the page. Also what of it does not fit. */
  apple?: string
  /** The components that do. */
  usedBy: string[]
  /** The version of iOS in which somebody saw it. */
  seen: string
  /**
   * What turns red when Apple has repaired it: a test, or a measure of the page that is only iOS, as in a measures.json. It is
   * broken `under` or `over` a number. `contrast`, `count` and `unlike` are only for this; `on` is an iPhone when nothing is said.
   */
  still: string | { on?: Device[]; what: string; under?: number; over?: number; from: string; to?: string }
  /** The look that shows it, when the standard one does not. Its own test scrolled to the `end`, has `written` or `chosen`: `walkOf`. */
  look?: 'dark' | 'largest' | 'end' | 'written' | 'chosen'
}

type Step = Flow['nodes'][string]

export type Product = Omit<Flow, 'links' | 'nodes'> & {
  /** `wide` replaces what is not the same on a wide screen: another row instead of the way back, for example. */
  nodes: Record<string, Step & { wide?: Partial<Step> }>
  /** The name people see for the product. */
  product: string
  /** Where the flow comes among those of its product: the order in which somebody would do them. */
  order?: number
  /** The screen that is also recorded in the dark and with the largest text. */
  settingsOf?: string
  devices?: string[]
  /** Why it is not walked on an iPhone Duo. */
  without?: Partial<Record<Device, string>>
  /** `false` for what an iPhone cannot do, such as folding. */
  iphone?: boolean
  links?: Flow['links']
}

const folder = (file: string) => file.slice(0, file.lastIndexOf('/'))

/** Sorts flows by the folder of their product, then by `order`. */
export const byOrder = (a: { file: string; flow: Product }, b: { file: string; flow: Product }) =>
  folder(a.file).localeCompare(folder(b.file)) || (a.flow.order ?? 99) - (b.flow.order ?? 99)

const units = '單位是 pt，在標準字級量的。'

/** The screen `from` after the person changed the settings of the phone. The UI tests record both with `shootSettings`. */
const settings = (from: string, hasDark = true): Flow['nodes'] => ({
  ...(hasDark && { dark: { title: '深色', detail: '系統改成深色時，顏色自己跟著換。', from, action: '系統改成深色' } }),
  largest: {
    title: '最大字級',
    detail: '輔助使用的最大字級，文字放大並換行。',
    from: hasDark ? 'dark' : from,
    action: hasDark ? '改回淺色，字級調到最大' : '字級調到最大',
  },
})

/**
 * An example of a component: the same screen in the standard look, in the dark and with the largest text. The dark changes
 * the colours, and those are the same on every device, so only the iPhone shows it: `ScreenRecorder.looks`.
 */
export function exampleGraph(component: Component, id: string, device: Device = 'iphone'): Flow {
  const example = component.examples.find((one) => one.id === id)
  if (!example) throw Error(`${component.component} has no example ${id}`)
  const nodes = { standard: { title: '標準', detail: `${example.detail}${units}` }, ...settings('standard', device === 'iphone') }
  return {
    title: example.title,
    start: 'standard',
    nodes,
    journeys: [{ id: 'looks', title: example.title, goal: example.detail, path: Object.keys(nodes) }],
    links: [],
  }
}

export function productGraph(flow: Product, device: Device = 'iphone'): Flow {
  const { title, start, journeys, settingsOf, links = [] } = flow
  const nodes = Object.fromEntries(Object.entries(flow.nodes).map(([id, { wide, ...node }]) =>
    [id, devices[device].isWide ? { ...node, ...wide } : node]))
  if (!settingsOf) return { title, start, nodes, journeys, links }
  return {
    title,
    start,
    nodes: { ...nodes, ...settings(settingsOf) },
    journeys: [
      ...journeys,
      {
        id: 'settings',
        title: '深色與最大字級',
        goal: '手機的設定改了，畫面跟著變。',
        path: [settingsOf, 'dark', 'largest'],
      },
    ],
    links,
  }
}

/** The name of a recording is also the name of its folder and the end of its address in Storybook. */
export const exampleName = (component: string, id: string, device: Device = 'iphone') =>
  `${component.toLowerCase()}-${id}${devices[device].suffix}`
/** Storybook makes the address from the name of the export, and there a number is a word of its own: `rows-v-4`. */
const inAddress = (id: string) => id.replace(/(?<=[a-z])(?=\d)|(?<=\d)(?=[a-z])/g, '-')
export const exampleStoryId = (component: string, id: string, device: Device = 'iphone') =>
  `ios-${component.toLowerCase()}--${inAddress(id)}${devices[device].suffix}`
/** The story that stands for an example wherever something leads to it: that of its first device, because not every one has an iPhone. */
export const lineOf = (component: string, example: Pick<Example, 'id' | 'devices' | 'iphone'>) => exampleStoryId(component, example.id, devicesOf(example)[0])
export const productName = (name: string, device: Device = 'iphone') => `${name}${devices[device].suffix}`
export const productStoryId = (name: string, device: Device = 'iphone') => `ios-${name}--flow${devices[device].suffix}`
/** The page of a component: what it is, its examples and its specification. */
export const aboutStoryId = (component: string) => `ios-${component.toLowerCase()}--about`

/** The groups of the components in their order, as Catalog.swift lists them for the catalog app. */
export function groupsIn(catalog: string): string[] {
  const list = /static let groups = \[([^\]]+)\]/.exec(catalog)?.[1]
  if (!list) throw Error('Catalog.swift no longer lists the groups')
  return [...list.matchAll(/"([^"]+)"/g)].map((match) => match[1])
}

/** What the converter found in the recordings, by story. `top` is where a 4:3 picture that shows the component starts. */
export type Recorded = Record<
  string,
  { width: number; height: number; screens: Record<string, { version: string; top: number }> }
>
/** One recorded screen, with what a page needs to show it. */
export type Shot = { story: string; screen: string; width: number; height: number; version: string; top: number }
export function shotOf(recorded: Recorded | undefined, story: string, screen: string): Shot | undefined {
  const one = recorded?.[story]
  return one?.screens[screen] && { story, screen, width: one.width, height: one.height, ...one.screens[screen] }
}
