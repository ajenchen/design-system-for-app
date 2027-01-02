/// <reference types="vite/client" />
import type { Meta, StoryObj } from '@storybook/react-vite'
import { Heading, Page } from '../parts.tsx'
import { Prose } from '../Prose.tsx'
import needs from './needs.md?raw'

/** What iOS answers without a component of the library. */
const native = import.meta.glob<string>('./native.md', { eager: true, query: '?raw', import: 'default' })['./native.md']

export default { id: 'ios-needs' } satisfies Meta

export const All: StoryObj = {
  name: '找元件',
  parameters: { layout: 'padded' },
  render: () => (
    <Page title="找元件">
      <Prose>{needs}</Prose>
      {native && <Heading>iOS 本來就有的</Heading>}
      {native && <section id="native" className="document-flow"><Prose>{native}</Prose></section>}
    </Page>
  ),
}
