// Everything that is handed out says where it comes from. convert-recordings.mjs asks this before the Storybook and the
// packages get a picture, and pack.mjs before it packs. Handed out is also what is in git, because the repository is public.
//
// - What is no text (a picture, a font, a sound, a film) has a row in THIRD_PARTY_NOTICES.md with its source and licence, and
//   with the sum of the file, so that another picture cannot take its name.
// - A recorded screen is of our own app. Apple's texts let nobody hand out pictures of Apple's apps, so those that the tests
//   record to compare with stay out of git, the packages and the Storybook.
//
//   node scripts/ios/origins.mjs     what is in git, and first the proof that it finds a picture without a row, one that was
//                                    exchanged, and an app of Apple
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { createHash } from 'node:crypto'
import { existsSync, readFileSync } from 'node:fs'
import { basename, join } from 'node:path'
import { pathToFileURL } from 'node:url'
import { app, root, scheme } from './project.mjs'

export const notices = join(root, 'THIRD_PARTY_NOTICES.md')

/** A drawing is written as text too, and is still a picture. */
const isText = (path, content) => !/\.(svg|pdf|eps|ai)$/i.test(path) && !content.includes(0)
const sumOf = (content) => createHash('sha256').update(content).digest('hex').slice(0, 8)

/** What `files` ([path, content]) lacks in the tables of the notices. */
function lacks(files, text) {
  const rows = new Map(text.split('\n').filter((line) => line.startsWith('| `'))
    .map((line) => line.slice(1, -1).split('|').map((cell) => cell.trim())).map(([file, ...cells]) => [file.replaceAll('`', ''), cells]))
  const found = files.filter(([path, content]) => !isText(path, content)).map(([path, content]) => [path, sumOf(content)])
  const names = new Set(found.map(([path]) => basename(path)))
  return [
    ...found.flatMap(([path, sum]) => {
      const [source, author, date, licence, written] = rows.get(basename(path)) ?? []
      if (!source || !author || !date || !licence) return [`${path}: THIRD_PARTY_NOTICES.md does not say where it comes from and under which licence. Its sum is ${sum}`]
      return written === `\`${sum}\`` ? [] : [`${path} is another file than the one in THIRD_PARTY_NOTICES.md. Look where this one comes from. Its sum is ${sum}`]
    }),
    ...[...rows.keys()].filter((name) => !names.has(name)).map((name) => `THIRD_PARTY_NOTICES.md has a row for ${name}, which is not here`),
  ]
}

/** What is in git, or would be with the next commit, without a source. */
export function withoutSource() {
  const paths = execFileSync('git', ['ls-files', '-z', '--cached', '--others', '--exclude-standard', '--deduplicate'], { cwd: root, maxBuffer: 1e8 }).toString().split('\0')
  return lacks(paths.filter((path) => path && existsSync(join(root, path))).map((path) => [path, readFileSync(join(root, path))]), readFileSync(notices, 'utf8'))
}

const project = readFileSync(join(root, app, `${scheme}.xcodeproj/project.pbxproj`), 'utf8')
const ownApp = /INFOPLIST_KEY_CFBundleDisplayName = "?([^";]+)/.exec(project)[1]

/** The name of the app on a recorded screen when it is not ours. XCUITest writes it at the top of what it saw. */
export const otherApp = ({ system }) => (system?.type === 'Application' && system.label === ownApp ? undefined : system?.label || system?.type || 'an unknown app')

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const photo = Buffer.from([0xff, 0xd8, 0, 1])
  const row = (sum, licence = 'CC0 1.0') => `| \`garden.jpg\` | [a page](https://example.com) | Robin | 2027-01-04 | ${licence} | \`${sum}\` |`
  const drawing = ['docs/plan.svg', Buffer.from('<svg/>')]
  assert.deepEqual(lacks([['a/garden.jpg', photo], ['a/readme.md', Buffer.from('text')]], row(sumOf(photo))), [])
  assert.match(lacks([['a/garden.jpg', photo]], '').join(), /garden\.jpg: .* does not say where it comes from/)
  assert.match(lacks([['a/garden.jpg', photo]], row(sumOf(photo), '')).join(), /does not say .* under which licence/)
  assert.match(lacks([['a/garden.jpg', Buffer.from([0, 2])]], row(sumOf(photo))).join(), /another file than the one/)
  assert.match(lacks([drawing], '').join(), /plan\.svg: /)
  assert.match(lacks([], row(sumOf(photo))).join(), /has a row for garden\.jpg, which is not here/)
  assert.equal(otherApp({ system: { type: 'Application', label: ownApp } }), undefined)
  assert.equal(otherApp({ system: { type: 'Application', label: '提醒事項' } }), '提醒事項')
  assert.equal(otherApp({ system: { type: 'Alert', label: '' } }), 'Alert')
  const problems = withoutSource()
  console.log([...problems, 'A picture without a source, an exchanged one and an app of Apple are found.'].join('\n'))
  if (problems.length > 0) process.exitCode = 1
}
