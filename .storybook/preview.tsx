import './storybook.css'
import shared from '@qijenchen/storybook-config/preview'
import type { Preview } from '@storybook/react-vite'

// The order of the sidebar is the order of `stories` in main.ts, so there is no storySort here.
// Storybook looks for accessibility problems after it shows a page. On a long page nobody can scroll or click for as long
// as that takes, ten seconds on 我們自己做的地方. The panel still does it on request, and `npm run audit:a11y` has its own browser.
const preview: Preview = { ...shared, initialGlobals: { ...shared.initialGlobals, a11y: { manual: true } } }

export default preview
