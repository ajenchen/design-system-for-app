// Which iOS apps a command is about. Each has app-design-system.json in its own folder, so no list of them can be wrong.
import { globSync } from 'node:fs'
import { join } from 'node:path'
import { stop } from './product.mjs'

export const settings = 'app-design-system.json'

/** The folders of the apps in this folder: the main folder of a product, that of one of its products in apps/, or an app. */
export const appsIn = (folder) => ['', '*/', 'apps/*/', 'apps/*/*/'].flatMap((place) => globSync(place + settings, { cwd: folder }))
  .map((file) => join(folder, file, '..')).sort()

/** All apps here, or those in the folder after `--app`, and the other words of the command. */
export function chosen(args) {
  const index = args.indexOf('--app')
  const apps = appsIn(index < 0 ? '.' : args[index + 1] ?? '')
  if (apps.length === 0) {
    const there = appsIn('.')
    stop(there.length > 0 ? whichOf(there) : `There is no iOS app here. Run this in the main folder of the product, or make one: npx @qijenchen/app-design-system add my-app`)
  }
  return { apps, rest: index < 0 ? args : args.toSpliced(index, 2) }
}
export const whichOf = (apps) => `Which app?\n${apps.map((app) => `\n  --app ${app}`).join('')}`

/** With one app nobody has to read which one it is. */
export const sayWhich = (app, apps) => apps.length > 1 && console.log(`\n== ${app}`)
