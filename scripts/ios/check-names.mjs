// Finds two types with one name in one target. That does not compile, and only a Mac can compile. Two are fine when both are
// private to their file.
import { readdirSync, readFileSync } from 'node:fs'
import { join } from 'node:path'
import { definitions, root } from './project.mjs'

const declaration = /^((?:@\w+ |public |package |private |fileprivate |final |indirect |nonisolated )*)(?:struct|class|enum|protocol|actor|typealias) (\w+)/gm

export function checkNames() {
  const sources = join(root, 'Sources')
  const faults = [...readdirSync(sources).map((name) => join(sources, name)), definitions, `${definitions}UITests`].flatMap((target) => {
    const types = new Map()
    for (const file of readdirSync(target, { recursive: true }).filter((name) => name.endsWith('.swift'))) {
      for (const [, before, name] of readFileSync(join(target, file), 'utf8').matchAll(declaration)) {
        types.set(name, [...(types.get(name) ?? []), { file, isPrivate: /private /.test(before) }])
      }
    }
    return [...types].filter(([, all]) => all.length > 1 && !all.every(({ isPrivate }) => isPrivate))
      .map(([name, all]) => `${target.slice(root.length + 1)}: two types are called ${name}: ${all.map(({ file }) => file).join(', ')}`)
  })
  if (faults.length > 0) throw Error(faults.join('\n'))
}
