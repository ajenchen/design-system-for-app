/// <reference types="vite/client" />
import catalog from '../../../../../Catalog/Catalog/App/Catalog.swift?raw'
import { useConverted } from '../converted.ts'
import { byOrder, devicesOf, exampleName, exampleStoryId, groupsIn, isOnlyForTests, type Component, type Product } from '../graph.ts'
import { levelIn, readNotNative } from '../not-native.ts'
import { ownFolder, type OwnSpec } from '../own.ts'

// Everything the pages say about the library, read from the files next to the Swift code.

const definitions = import.meta.glob<Component>('../../../../../Catalog/Catalog/**/*.examples.json', {
  eager: true,
  import: 'default',
})
const flows = import.meta.glob<Product>('../../../../../Catalog/Catalog/**/*.flow.json', {
  eager: true,
  import: 'default',
})
const specs = import.meta.glob<string>('../../../../../Sources/AppDesignSystem/Components/**/*.spec.md', {
  eager: true,
  query: '?raw',
  import: 'default',
})

const drawings = import.meta.glob<string>('../../../../../Sources/AppDesignSystem/Components/**/*.spec.{svg,png}', {
  eager: true,
  query: '?url',
  import: 'default',
})

const fileName = (path: string, ending: string) => path.slice(path.lastIndexOf('/') + 1, -ending.length)

export const components = Object.values(definitions)
  .map((one) => ({ ...one, examples: one.examples.filter((example) => !isOnlyForTests(example)) }))
  .sort((a, b) => a.component.localeCompare(b.component))
export const groups = groupsIn(catalog).map((name) => ({
  name,
  components: components.filter((one) => one.group === name),
}))
export const products = Object.entries(flows)
  .map(([file, flow]) => ({ file, name: fileName(file, '.flow.json'), flow }))
  .sort(byOrder)
export const productNames = [...new Set(products.map(({ flow }) => flow.product))]

export function find(name: string) {
  const component = components.find((one) => one.component === name)
  if (!component) throw Error(`There is no component called ${name}`)
  return component
}

/** The address of a drawing that is next to a specification, such as `Layout.rows.spec.svg`. */
export const drawingOf = (file = '') => Object.entries(drawings).find(([path]) => path.endsWith(`/${file}`))?.[1]

/** The specification in two parts: the paragraph under the title, and the rest. */
export function specOf(name: string) {
  const text = Object.entries(specs).find(([path]) => fileName(path, '.spec.md') === name)?.[1]
  if (!text) return
  const body = text.replace(/^# .*\n+/, '')
  const end = body.search(/\n\s*\n/)
  return end < 0 ? { intro: body, rest: '' } : { intro: body.slice(0, end), rest: body.slice(end).trim() }
}

export const levelOf = (name: string) => levelIn(specOf(name)?.intro ?? '')

/** What every component has that does not come from iOS. */
export const notNative = readNotNative(
  Object.entries(specs).map(([path, text]) => ({ name: fileName(path, '.spec.md'), text })),
  components,
)

export { useRecorded } from '../converted.ts'

/** Whether the page of a component lists this screen. Here also one that waits for its recording. */
export const isShown = (_story: string, _screen: string) => true

/** What scripts/ios/measures.mjs found: how long something is in iOS and in ours, on every device. */
export type Measured = {
  pair: string
  ios: string
  ours: string
  state: 'same' | 'different' | 'waiting'
  results: { place: string; ios: number | string; ours: number | string; isSame: boolean }[]
}
export const useMeasured = () => useConverted<Record<string, Measured>>('measures.json')

/** What scripts/ios/own-specs.mjs measured of a component that iOS does not have. */
export const useOwnSpec = (name: string) => useConverted<Record<string, OwnSpec>>(`${ownFolder}/specs.json`)?.[name]

/** The story that shows a recording, or nothing when it is a walk through the apps of iOS. */
export const storyOfRecording = (name: string) =>
  components.flatMap(({ component, examples }) => examples.map((example) => ({ component, example })))
    .filter(({ component, example }) => exampleName(component, example.id) === name)
    .map(({ component, example }) => exampleStoryId(component, example.id, devicesOf(example)[0]))[0]
