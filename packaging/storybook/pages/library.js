// What the pages about the components read in a product: the package with the pictures. In the library itself they read the
// files next to the Swift code, and scripts/ios/pack.mjs puts this one in the place of that.
import library from '@qijenchen/app-design-system-pictures/components.json'

export const { components, pictures } = library
/** The flows of the library's own catalogue are not in a product, so their names lead nowhere. */
export const products = []

export function find(name) {
  const component = components.find((one) => one.component === name)
  if (!component) throw Error(`There is no component called ${name}`)
  return component
}
export function specOf(name) {
  const body = find(name).spec.replace(/^# .*\n+/, '')
  const end = body.search(/\n\s*\n/)
  return end < 0 ? { intro: body, rest: '' } : { intro: body.slice(0, end), rest: body.slice(end).trim() }
}
export const drawingOf = (file) => `./ui-flow/drawings/${file}`

export const useRecorded = () => pictures
/** Only what the package has. The other screens are in the Storybook of the library. */
export const isShown = (story, screen) => Boolean(pictures[story]?.screens[screen])

/** The numbers behind a basis and the drawings with measures are in the library. */
export const useMeasured = () => undefined
export const useOwnSpec = () => undefined
export const storyOfRecording = () => undefined
