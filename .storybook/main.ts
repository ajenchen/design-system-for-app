import { existsSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import type { StorybookConfig } from '@storybook/react-vite'
import preset, { sharedAddons } from '@qijenchen/storybook-config/preset'
import { isSet } from '../apps/template/src/ios/graph.ts'
import { components, groups, products } from '../scripts/ios/definitions.mjs'
import '../scripts/ios/generate-stories.mjs'

// The recorded iOS screens. They are made by CI or on a Mac and never committed (npm run ios:recordings).
const recordings = fileURLToPath(new URL('./ui-flow', import.meta.url))

// The sidebar follows the order of this list: how to start, the products, then the components in the groups of the
// catalog app. Titles come from here, so the story files have none. A story that has the name of its page is one line with it.
// scripts/ios/check-storybook.mjs says when a line only repeats another one.
const page = (folder: string, titlePrefix: string, files = 'index.stories.tsx') => ({
  directory: `../apps/template/src/ios/${folder}`,
  files,
  titlePrefix,
})
const stories = [
  page('pages/start', '開始/總覽'),
  page('pages/use', '開始/安裝與使用'),
  page('pages/needs', '開始/找元件'),
  page('pages/own', '開始/我們自己做的地方'),
  ...products.map(({ name, flow }) => page(`generated/${name}`, `產品/${flow.product}/${flow.title}`)),
  ...groups.flatMap((group: string) =>
    components
      .filter((one) => one.group === group)
      .map(({ component }) => page('generated', `元件/${group}`, `${component}.stories.tsx`)),
  ),
  // Proof for the components, so the sidebar leaves it out (scripts/ios/generate-stories.mjs). Their pages lead to it.
  ...components.filter(({ component }) => isSet(component)).map(({ component, group }) => page(`generated/${component}`, group)),
]

// Where the portraits come from, and what on a recorded screen belongs to Apple, goes along with the site.
const about = '@qijenchen/storybook-config/addons/third-party-notices/preset'
const extraNotices = [{ title: 'The recorded screens', path: 'THIRD_PARTY_NOTICES.md' }]

const config: StorybookConfig = {
  ...preset,
  addons: sharedAddons.map((addon) => (addon === about ? { name: addon, options: { extraNotices } } : addon)),
  stories,
  staticDirs: existsSync(recordings) ? [{ from: './ui-flow', to: '/ui-flow' }] : [],

  // The utility classes of the DS only work when Storybook's own build runs Tailwind too.
  viteFinal: async (vite) => {
    const tailwindcss = (await import('@tailwindcss/vite')).default
    vite.plugins = vite.plugins || []
    vite.plugins.push(tailwindcss())
    return vite
  },
}

export default config
