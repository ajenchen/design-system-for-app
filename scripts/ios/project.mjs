// Where the tools in this folder find things. They run in this repository and, from the npm package, in every product, so
// nothing may depend on where the tools themselves are. `app-design-system.json` in the current folder says it:
//
//   version     the version of the package that the files of the template are from. Only `update` changes it.
//   app         the folder with the Xcode project. The project gives the name of the scheme and of the source folder.
//   stories     the folder for the generated stories
//   storyTitle  the title of the stories of a flow, with {product} and {flow}. Without it Storybook makes them of the folders.
//   componentTitle  the title of the pages about the components, with {group} and {component}
//   language    language and region of the app in the recordings, such as en-US (without it zh-Hant-TW)
//   storybook   the folder with the settings of the Storybook for the app, in a product. One for all apps of it would serve
//               the recorded screens where the design system puts the flows of the web apps, and refuses anything else.
//   specs       the folder with the specs of the components, only in the library itself
import { execFileSync } from 'node:child_process'
import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { basename, join, resolve } from 'node:path'

const file = 'app-design-system.json'
export const root = process.cwd()

function read() {
  try {
    return JSON.parse(readFileSync(join(root, file), 'utf8'))
  } catch (error) {
    throw new Error(`Run this in the folder with ${file}. ${error.message}`)
  }
}

export const settings = read()
if (settings.language && !/^[a-z]{2,3}(-[A-Z][a-z]{3})?-[A-Z]{2}$/.test(settings.language)) {
  throw new Error(`language in ${file} is a language and a region, such as en-US or zh-Hant-TW, not ${settings.language}.`)
}
const xcode = readdirSync(join(root, settings.app)).find((name) => name.endsWith('.xcodeproj'))
if (!xcode) throw new Error(`There is no Xcode project in ${settings.app}.`)

export const app = settings.app
export const scheme = xcode.replace('.xcodeproj', '')
export const definitions = resolve(root, app, scheme)
export const stories = resolve(root, settings.stories)
export const storybook = resolve(root, settings.storybook ?? '.storybook')
export const site = resolve(root, settings.storybook ? 'build/storybook' : 'storybook-static')
/** Another ending than the web apps have, whose Storybook would take these stories too. */
export const ending = settings.storybook ? '.story.tsx' : '.stories.tsx'
export const specs = settings.specs && resolve(root, settings.specs)
// The library itself is public, so what is pushed is compared first. Not from '…', so that no product gets this file.
if (specs) await import('./hook.mjs')
export const storyTitle = settings.storyTitle
export const componentTitle = settings.componentTitle ?? '元件/{group}/{component}'
export const storybookModule = specs ? '../stories' : '@qijenchen/app-design-system/storybook'

/** In a product, the package with the pictures of the library's components: `folder`, and what components.json says. */
const folder = join(root, 'node_modules/@qijenchen/app-design-system-pictures')
export const library = !specs && existsSync(folder) ? { folder, ...JSON.parse(readFileSync(join(folder, 'components.json'), 'utf8')) } : undefined

export const readJson = (path) => JSON.parse(readFileSync(path, 'utf8'))
/** What stands beside the components with this ending, such as `.spec.md`: the name of the component and the path. */
export const besideComponents = (ending) => readdirSync(specs, { recursive: true }).filter((file) => file.endsWith(ending)).sort().map((file) => [basename(file, ending), join(specs, file)])
/** The specification of every component. */
export const specifications = () => besideComponents('.spec.md').map(([name, path]) => ({ name, path, text: readFileSync(path, 'utf8') }))
/** What git knows or would take with the next commit, so that nothing private or built gets in. */
export const filesOfGit = (...folders) => execFileSync('git', ['ls-files', '-z', '--cached', '--others', '--exclude-standard', '--deduplicate', ...folders], { cwd: root, encoding: 'utf8', maxBuffer: 1 << 26 }).split('\0').filter(Boolean)
