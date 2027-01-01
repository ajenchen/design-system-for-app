// Makes the second npm package, @qijenchen/app-design-system-pictures: what the components look like, recorded in iOS, with
// what Dev Mode says about them and their specifications. A product shows it in its Storybook, so that nobody needs a Mac or
// a network to see a component. It has no code. The main package stays small, because every command of it loads it anew.
//
// It takes the converted recordings (npm run ios:convert) and leaves out what a reader does not need:
// - The first example of a component has all three looks: light, dark and the largest text. The others are light.
// - iPad and iPhone Duo are light, and only those examples have them whose look differs there.
// - Two pixels for a point, as on the screen of a Mac, instead of the three of an iPhone.
import { createHash } from 'node:crypto'
import { cpSync, existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { basename, dirname, join } from 'node:path'
import { devicesOf, exampleGraph, exampleStoryId, isProof, lineOf } from '../../apps/template/src/ios/graph.ts'
import { picturesOf } from '../../packaging/cli/product.mjs'
import { components, groups } from './definitions.mjs'
import { notices } from './origins.mjs'
import { shrink } from './pictures.mjs'
import { root, storybook } from './project.mjs'

/** For a point. */
const pixels = 2
const quality = 0.8
const source = join(storybook, 'ui-flow')
const sha256 = (bytes) => createHash('sha256').update(bytes).digest('hex')

/** The screens of every example that the package has. */
function chosen() {
  return components.filter(({ group }) => groups.includes(group)).flatMap((component) => {
    const examples = component.examples.filter((one) => !isProof(component, one))
    return examples.flatMap((example, index) => devicesOf(example).map((device) => ({
      component: component.component, example, story: exampleStoryId(component.component, example.id, device),
      screens: Object.keys(exampleGraph(component, example.id, device).nodes).filter((screen) => screen === 'standard' || (index === 0 && device === 'iphone')),
    })))
  })
}

/**
 * Writes the package into `stage`.
 * @param specs The specification files, below the main folder of the repository.
 * @returns The examples without a recording.
 */
export async function packPictures(stage, manifest, specs) {
  const recorded = JSON.parse(readFileSync(join(source, 'recordings.json'), 'utf8'))
  const wanted = chosen()
  const missing = wanted.filter(({ story }) => !recorded[story]).map(({ story }) => story)
  const pictures = {}
  /** Everything leads to an example through the story of its first device. */
  const isThere = (component, example) => Boolean(recorded[lineOf(component, example)])
  await shrink((encode) => Promise.all(wanted.filter(({ component, example, story }) => recorded[story] && isThere(component, example)).map(async ({ story, screens }) => {
    const [from, to] = [source, join(stage, 'ui-flow')].map((folder) => join(folder, story))
    mkdirSync(to, { recursive: true })
    const { edges, specs, ...size } = JSON.parse(readFileSync(join(from, 'anchors.json'), 'utf8'))
    const images = {}
    pictures[story] = { width: size.width, height: size.height, screens: {} }
    for (const screen of screens) {
      const large = readFileSync(join(from, `${screen}.png`))
      const small = await encode(large, { across: size.width * pixels })
      writeFileSync(join(to, `${screen}.png`), small)
      cpSync(join(from, `${screen}.spec.bin`), join(to, `${screen}.spec.bin`))
      images[screen] = sha256(small)
      pictures[story].screens[screen] = { ...recorded[story].screens[screen], version: images[screen].slice(0, 12) }
    }
    writeFileSync(join(to, 'anchors.json'), JSON.stringify({
      width: size.width, height: size.height, edges: edges.filter(({ from, to }) => screens.includes(from) && screens.includes(to)), images,
      specs: Object.fromEntries(Object.entries(specs).filter(([screen]) => screens.includes(screen))),
    }))
  })), quality)

  const drawings = join(stage, 'ui-flow/drawings')
  const specOf = (name) => {
    const file = specs.find((path) => basename(path) === `${name}.spec.md`)
    const text = readFileSync(join(root, file), 'utf8')
    for (const [, drawing] of text.matchAll(/!\[[^\]]*\]\(([^)/]+)\)/g)) {
      mkdirSync(drawings, { recursive: true })
      cpSync(join(root, dirname(file), drawing), join(drawings, drawing))
    }
    return text
  }
  const about = components.filter(({ group }) => groups.includes(group)).map(({ file, examples, ...component }) => ({
    ...component,
    spec: specOf(component.component),
    // A page has no line for an example that nobody can see.
    examples: examples.filter((one) => !isProof(component, one) && isThere(component.component, one)).map(({ id, title, detail, devices, iphone }) => ({ id, title, detail, devices, iphone })),
  }))
  writeFileSync(join(stage, 'components.json'), JSON.stringify({ groups, components: about, pictures }))
  writeFileSync(join(stage, 'package.json'), JSON.stringify({
    ...Object.fromEntries(['version', 'license', 'repository', 'homepage', 'publishConfig'].map((field) => [field, manifest[field]])),
    name: picturesOf(manifest.name),
    description: `Pictures of the components of ${manifest.name}, recorded in iOS, for the Storybook of a product. No code.`,
    keywords: ['swiftui', 'ios', 'design-system', 'storybook'],
    exports: { './*': './*' },
  }, null, 2) + '\n')
  writeFileSync(join(stage, 'README.md'), `# ${picturesOf(manifest.name)}

\`${manifest.name}\` 每個元件在 iOS 上的樣子，加上 Dev Mode 的尺寸和規格。圖都是模擬器錄的，沒有程式。

\`app-design-system init\` 和 \`add\` 會裝好它，版號跟 \`${manifest.name}\` 一樣。產品的 Storybook 用它顯示元件，不需要 Mac，也不需要網路。

圖上的人像、iOS 的圖示和字型從哪裡來、用什麼授權，寫在 \`THIRD_PARTY_NOTICES.md\`。
`)
  cpSync(join(root, 'LICENSE'), join(stage, 'LICENSE'))
  // The second one goes along into the Storybook of a product, which serves this folder.
  for (const folder of ['.', 'ui-flow']) cpSync(notices, join(stage, folder, basename(notices)))
  return missing
}

export const hasRecordings = () => existsSync(join(source, 'recordings.json'))
