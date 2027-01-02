import type { Meta, StoryObj } from '@storybook/react-vite'
import use from '../../../../../../docs/ios-use.md?raw'
import { Page } from '../parts.tsx'
import { Prose } from '../Prose.tsx'

export default { id: 'ios-use' } satisfies Meta

export const All: StoryObj = {
  name: '安裝與使用',
  parameters: { layout: 'padded' },
  render: () => <Page title="安裝與使用"><Prose>{use}</Prose></Page>,
}
