// Writes the pages of the flows from their *.flow.json, and those of the components of the design system. They are not in git.
import { staticDirs } from '@qijenchen/app-design-system/generate-stories'
import preset from '@qijenchen/storybook-config/preset'
import type { StorybookConfig } from '@storybook/react-vite'

const config: StorybookConfig = {
  ...preset,
  // First the flows of the app, then the components.
  stories: ['./flows/*/index.story.tsx', './flows/library/*/*.story.tsx'],
  // The recorded screens. They are made on a Mac and never committed (npm run ios:record, npm run ios:convert). Those of the
  // components come with the design system.
  staticDirs: [{ from: './ui-flow', to: '/ui-flow' }, ...staticDirs],
  // The utility classes of the design system only work when Storybook's own build runs Tailwind too.
  viteFinal: async (vite) => {
    const tailwindcss = (await import('@tailwindcss/vite')).default
    vite.plugins = [...(vite.plugins ?? []), tailwindcss()]
    return vite
  },
}

export default config
