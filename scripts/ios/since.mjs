// Since which commit each recorded picture looks as it does now. A change in the code records every page again that uses it, and
// most of them look as before: 731 of 824 pictures had the very same bytes. So whoever reads gets only the others (reading.mjs).
//
// It stands in since.json beside the recordings. In the library the run that records writes it, in a product whoever has read.
import { createHash } from 'node:crypto'
import { existsSync, readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'

const fileIn = (recordings) => join(recordings, 'since.json')
export const sinceIn = (recordings) => (existsSync(fileIn(recordings)) ? JSON.parse(readFileSync(fileIn(recordings), 'utf8')) : {})
export const writeSince = (recordings, all) => writeFileSync(fileIn(recordings), JSON.stringify(all, null, 1))

/** The pictures of one recording: [what is in it, since when]. What `before` does not have like this is so since `commit`. */
export const picturesSince = (folder, commit, before = {}) => Object.fromEntries((existsSync(folder) ? readdirSync(folder) : []).filter((name) => name.endsWith('.png')).map((name) => {
  const content = createHash('sha256').update(readFileSync(join(folder, name))).digest('hex').slice(0, 16)
  const [same, since] = before[name] ?? []
  return [name, [content, same === content && since ? since : commit]]
}))
