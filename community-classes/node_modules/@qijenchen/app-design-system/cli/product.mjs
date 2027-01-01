// What init, add and update share.
import { spawnSync } from 'node:child_process'
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'

export const packageRoot = fileURLToPath(new URL('..', import.meta.url))
export const read = (path) => JSON.parse(readFileSync(path, 'utf8'))
export const own = read(join(packageRoot, 'package.json'))
/** The version of the web design system that this package was made with: the one that its colours are from. */
export const designSystem = () => read(join(packageRoot, 'tools/web-colors.json')).version

export function stop(message) {
  console.error(message)
  process.exit(1)
}

/** The package with the pictures of the components. It always has the version of this one. */
export const picturesOf = (name) => `${name}-pictures`

/** Runs a program and stops when it fails. */
export function run(folder, [command, ...rest], stdout = 'inherit') {
  const { status, error } = spawnSync(command, rest, { cwd: folder, stdio: ['inherit', stdout, 'inherit'] })
  if (error || status !== 0) stop(`This did not work: ${command} ${rest.join(' ')}${error ? `\n${error.message}` : ''}`)
}

/** A text of the template for the app `garden-club`, in Swift `GardenClub`, in its folder. The template is two folders deep. */
export const named = (text, { name, module, app }) => text
  .replace(/(?:\.\.\/)+(?=node_modules\/)/g, (up) => `${up}${'../'.repeat(app.split('/').length - 2)}`)
  .replace(/apps\/starter|[Ss]tarter/g, (one) => ({ Starter: module, starter: name })[one] ?? app)

/** The commands themselves stay in the package, so an update brings the new ones. */
export const ownScripts = {
  ...Object.fromEntries(['check', 'stories', 'storybook', 'handoff', 'record', 'import', 'convert', 'check-storybook']
    .map((command) => [`ios:${command}`, `app-design-system ${command}`])),
  'ios:build-storybook': 'app-design-system storybook --build',
}

/**
 * The package.json of a product that uses exactly the version of the package that runs this, and what it raised.
 * @param packages What the package-lock.json of the product has.
 */
export function usePackage(manifest, packages = {}) {
  const using = (list, name) => Object.fromEntries(Object.entries({ ...list, [name]: own.version }).sort(([a], [b]) => a.localeCompare(b)))
  const dependencies = using(manifest.dependencies, own.name)
  const devDependencies = using(manifest.devDependencies, picturesOf(own.name))
  const next = { ...manifest, dependencies, devDependencies, scripts: { ...manifest.scripts, ...ownScripts } }
  // Repaired versions of what the design system installs. Nothing to raise as soon as its own are as new.
  const raised = raisePins(next, read(join(packageRoot, 'security-pins.json')).overrides, packages)
  return { manifest: next, raised }
}

export const newer = (a, b) => a.localeCompare(b, 'en', { numeric: true }) > 0

/** Whether a product installs a version of a package that is older. What another package has inside its own file cannot be raised. */
const hasOlder = (packages, name, version) => Object.entries(packages).some(([place, entry]) => place.endsWith(`node_modules/${name}`) && !entry.inBundle && entry.version && newer(version, entry.version))

/** Pins in `overrides` what the product installs in an older version than ours, and returns what it pinned. A product without a package gets no line about it. */
export function raisePins(manifest, pins, packages) {
  const older = Object.entries(pins).filter(([name, version]) => {
    // A product that wrote a range or a nested rule decides for itself.
    const isOpen = /^[\d.]+$/.test(manifest.overrides?.[name] ?? '0')
    return isOpen && hasOlder(packages, name, version)
  })
  if (older.length) manifest.overrides = { ...manifest.overrides, ...Object.fromEntries(older) }
  return older.map(([name, version]) => `${name} ${version}`)
}

/** Writes the versions of package.json into package-lock.json. */
export const lock = ['npm', 'install', '--package-lock-only', '--no-audit', '--no-fund']
