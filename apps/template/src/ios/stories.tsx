import { onDevices } from './DeviceSwitch.tsx'
import {
  devicesOf,
  exampleGraph,
  exampleStoryId,
  productGraph,
  productStoryId,
  type Component,
  type Device,
  type Product,
} from './graph.ts'
import { NotRecorded, type Parts } from './NotRecorded.tsx'
import { recordedStory } from './RecordedApp.tsx'

/** The board of an example. Its switch has only the devices on which it looks different. */
export function exampleStory(component: Component, id: string, device?: Device) {
  const all = devicesOf(component.examples.find((one) => one.id === id)!)
  return onDevices(
    device ?? all[0],
    all.map((one) => {
      const story = exampleStoryId(component.component, id, one)
      return { device: one, story, canvas: recordedStory(story, exampleGraph(component, id, one)) }
    }),
    <NotRecorded graph={exampleGraph(component, id)} isExample />,
    all,
  )
}

/**
 * The board of a flow, with a switch for the device. Every device is also a story, so that a link opens it. `parts` are the
 * components it uses, for as long as nobody has recorded it.
 */
export const productStory = (name: string, flow: Product, device = devicesOf(flow)[0], parts?: Parts) =>
  onDevices(
    device,
    devicesOf(flow).map((one) => {
      const story = productStoryId(name, one)
      return { device: one, story, canvas: recordedStory(story, productGraph(flow, one)) }
    }),
    <NotRecorded graph={productGraph({ ...flow, settingsOf: undefined }, device)} parts={parts} />,
  )
