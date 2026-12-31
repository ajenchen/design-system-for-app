// One way to start Chromium for every iOS script. A hosted container can ship its own Chromium instead of the build
// that this repository's locked Playwright would download. In a closed network the Chrome of the computer does it.
import { existsSync } from 'node:fs'
import { chromium } from 'playwright'

const provided = ['/opt/pw-browsers/chromium', process.env.CHROMIUM_PATH].filter(Boolean).reverse().find(existsSync)
export const launch = () =>
  chromium.launch(existsSync(chromium.executablePath()) ? {} : provided ? { executablePath: provided } : { channel: 'chrome' })
