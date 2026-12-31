// What a check found on a recorded screen stays in build/kept until the recording or the code that reads it changes. So
// the second run of a check opens only what is new. The cloud keeps nothing: it looks at every recording each time.
import { createHash } from 'node:crypto'
import { closeSync, existsSync, fstatSync, mkdirSync, openSync, readFileSync, readSync, renameSync, writeFileSync } from 'node:fs'
import { basename, dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { deserialize, serialize } from 'node:v8'
import { root } from './project.mjs'

const hash = (...parts) => parts.reduce((all, one) => all.update(one), createHash('sha1')).digest('base64')

/** The text of a module and of every module of ours that it imports. */
function codeBehind(url, seen = new Map()) {
  if (seen.has(url)) return seen
  seen.set(url, readFileSync(fileURLToPath(url), 'utf8'))
  for (const [, path] of seen.get(url).matchAll(/from '(\.[^']+)'/g)) codeBehind(new URL(path, url).href, seen)
  return seen
}

/** The end of a PNG is the check sum of all its pixels, so nobody has to read the rest to see that it is another one. */
function endOf(picture) {
  const file = openSync(picture)
  try {
    const { size } = fstatSync(file)
    const end = Buffer.alloc(20)
    readSync(file, end, 0, 20, Math.max(0, size - 20))
    return `${size} ${end.toString('base64')}`
  } finally {
    closeSync(file)
  }
}

/**
 * `ask(file, question, find)` is `find()`, or what that was the last time. `file` is the picture or the words of a screen,
 * and `question` has everything else on which the answer depends. A refusal is an answer as well.
 */
export function keeper(url) {
  const [code, answers] = [hash(...codeBehind(url).values()), new Map()]
  const home = join(root, 'build/kept', basename(fileURLToPath(url), '.mjs'))
  let changed
  const save = () => {
    if (!changed || process.env.CI) return
    const { path, sign, known } = changed
    changed = undefined
    mkdirSync(dirname(path), { recursive: true })
    writeFileSync(`${path}.${process.pid}`, serialize({ sign, known }))
    renameSync(`${path}.${process.pid}`, path)
  }
  const open = (screen) => {
    const [picture, words] = [`${screen}.png`, `${screen}.json`]
    const sign = hash(code, existsSync(picture) ? endOf(picture) : '', existsSync(words) ? readFileSync(words) : '')
    const path = join(home, basename(dirname(screen)), basename(screen))
    const last = !process.env.CI && existsSync(path) && deserialize(readFileSync(path))
    return { path, sign, known: last?.sign === sign ? last.known : new Map() }
  }
  return (file, question, find) => {
    const [screen, key] = [file.replace(/\.(png|json)$/, ''), JSON.stringify(question)]
    if (!answers.has(screen)) answers.set(screen, open(screen))
    const one = answers.get(screen)
    if (!one.known.has(key)) {
      let answer
      try {
        answer = { value: find() }
      } catch (error) {
        answer = { refused: error.message }
      }
      one.known.set(key, serialize(answer))
      if (changed !== one) save()
      if (!changed) setImmediate(save)
      changed = one
    }
    const { value, refused } = deserialize(one.known.get(key))
    if (refused !== undefined) throw Error(refused)
    return value
  }
}
