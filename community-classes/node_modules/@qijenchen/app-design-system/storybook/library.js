// The components of the library in the Storybook of a product: a page for each, and its examples with Dev Mode.
import { onDevices } from './DeviceSwitch.js'
import { devicesOf, exampleGraph, exampleStoryId } from './graph.js'
import { recordedStory } from './RecordedApp.js'
import { find, isShown, pictures, useRecorded } from './pages/library.js'

export { componentPage } from './pages/component.js'

function canvasOf(name, id, story) {
  const { nodes, journeys, ...graph } = exampleGraph(find(name), id)
  const isThere = (screen) => isShown(story, screen)
  return recordedStory(story, {
    ...graph,
    nodes: Object.fromEntries(Object.entries(nodes).filter(([screen]) => isThere(screen))),
    journeys: journeys.map((journey) => ({ ...journey, path: journey.path.filter(isThere) })),
  })
}

/** An example with a switch for the devices that the package has pictures of. */
export function exampleOf(name, id, device) {
  const boards = devicesOf(find(name).examples.find((one) => one.id === id))
    .map((one) => ({ device: one, story: exampleStoryId(name, id, one) })).filter(({ story }) => pictures[story])
    .map((one) => ({ ...one, canvas: canvasOf(name, id, one.story) }))
  return onDevices(device ?? boards[0].device, boards, null, boards.map((one) => one.device), useRecorded)
}
