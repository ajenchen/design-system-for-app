// Turns on the comparison before each push (git-hooks/pre-push) for this clone. Every command of the library does it, so
// nobody has to know about it. npm cannot: the .npmrc of the design system lets no script run on its own.
import { execFileSync } from 'node:child_process'

const hooks = 'scripts/ios/git-hooks'
const git = (...args) => {
  try {
    return execFileSync('git', args, { stdio: ['ignore', 'pipe', 'ignore'] }).toString().trim()
  } catch {
    return undefined
  }
}

if (!process.env.CI && git('rev-parse', '--git-dir')) {
  const now = git('config', '--get', 'core.hooksPath')
  if (!now) {
    git('config', 'core.hooksPath', hooks)
    console.error(`From now on, what you push is compared with the private terms first (core.hooksPath = ${hooks}).`)
  } else if (now !== hooks) {
    console.error(`What you push is not compared with the private terms: core.hooksPath is ${now}. Call ${hooks}/pre-push from the hook there.`)
  }
}
