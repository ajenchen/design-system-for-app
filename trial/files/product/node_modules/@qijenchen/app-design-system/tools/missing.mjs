// A new component or flow has no recording until a Mac has run once. That is normal, except for what the library publishes
// from main. A product says itself when everything has to be there: npm run ios:check -- --release.
import { specs } from './project.mjs'

export const needsAll = process.argv.includes('--complete') || Boolean(specs && process.env.GITHUB_REF_NAME === 'main')

export function reportMissing(recordings) {
  if (recordings.length === 0) return
  const names = recordings.map(({ name }) => name)
  console.log(`Not recorded yet (${names.length}): ${names.join(', ')}`)
}
