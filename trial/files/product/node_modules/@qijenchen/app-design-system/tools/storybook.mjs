#!/usr/bin/env node
// Opens the Storybook of the iOS app, or builds it into build/storybook. With --package it also makes that one npm package,
// for people who cannot open a web site from outside: pack-storybook.mjs says which options it takes.
//
//   app-design-system storybook [--build [--package]]
import { spawnSync } from 'node:child_process'
import { relative } from 'node:path'
import { packStorybook, readOptions } from './pack-storybook.mjs'
import { library, root, site, specs, storybook } from './project.mjs'

const isBuild = process.argv.includes('--build')
const wanted = process.argv.includes('--package') ? readOptions() : undefined
// A build tells a hundred things about the packages that it reads. Only what is wrong is worth reading.
const what = isBuild ? ['build', '--output-dir', relative(root, site), '--loglevel', 'error'] : ['dev', '--port', '6007']
const { status, error } = spawnSync('npx', ['--no-install', 'storybook', ...what, '--config-dir', relative(root, storybook)], { cwd: root, stdio: 'inherit' })
if (error) throw error
if (isBuild && status === 0) console.log(`Storybook: ${relative(root, site)}`)
if (isBuild && status === 0 && wanted) packStorybook(wanted)
if (!specs && !library) console.log('沒有裝 @qijenchen/app-design-system-pictures，所以這裡沒有元件庫的元件頁，只有 app 自己的流程。')
process.exit(status ?? 1)
