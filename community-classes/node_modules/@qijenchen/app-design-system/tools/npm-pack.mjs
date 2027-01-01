import { execFileSync } from 'node:child_process'
import { readdirSync } from 'node:fs'
import { join, relative } from 'node:path'

/** Packs a folder into a .tgz in `target` and fails when something of it is not in there. */
export function pack(folder, target) {
  const [packed] = JSON.parse(execFileSync('npm', ['pack', '--json', '--ignore-scripts', '--pack-destination', target], { cwd: folder, maxBuffer: 1e9 }))
  // npm leaves out some names without a word, such as .gitignore.
  const inPackage = new Set(packed.files.map(({ path }) => path))
  const missing = readdirSync(folder, { recursive: true, withFileTypes: true })
    .filter((entry) => entry.isFile()).map((entry) => relative(folder, join(entry.parentPath, entry.name)))
    .filter((path) => !inPackage.has(path))
  if (missing.length) throw new Error(`npm left these files out: ${missing.join(', ')}`)
  const file = join(target, packed.filename)
  console.log(`${relative(process.cwd(), file)}: ${packed.entryCount} files, ${(packed.size / 1e6).toFixed(1)} MB, ${packed.integrity}`)
  return file
}
