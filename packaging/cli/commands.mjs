// What `app-design-system <command>` runs: in the folder of each app, and what is `isOfAll` once. `scripts/ios/pack.mjs` puts
// exactly these tools in the package.
export const commands = {
  init: { file: 'init.mjs', isOfAll: true, does: 'makes a new iOS app: init my-app [--closed-network] [--setup]' },
  add: { file: 'add.mjs', isOfAll: true, does: 'puts an iOS app, or one more, into a product that exists: add my-app [--yes]' },
  update: { file: 'update.mjs', isOfAll: true, does: 'moves the product in this folder, with all its apps, to this version of the package' },
  check: { file: '../tools/check-app.mjs', does: 'checks the app: its Swift, its plan and what was asked for. Needs no Mac and no network' },
  stories: { file: '../tools/generate-stories.mjs', does: 'writes the Storybook pages of the flows' },
  storybook: { file: '../tools/storybook.mjs', does: 'opens the Storybook of the app, or builds it with --build, and with --package makes one npm package of it for a network without internet' },
  record: { file: '../tools/record.mjs', does: 'builds the app and records its flows, here on a Mac with Xcode 27.1 or later, elsewhere on one of GitHub: record [--changed]' },
  handoff: { file: 'handoff.mjs', isOfAll: true, does: 'packs the apps for a Mac that has only Xcode 27.1 or later and no network: it builds and records from that file alone' },
  import: { file: '../tools/import-recordings.mjs', does: 'takes in the file that such a Mac made: import <file>' },
  convert: { file: '../tools/convert-recordings.mjs', does: 'turns a recording into what Storybook shows' },
  'check-storybook': { file: '../tools/check-storybook.mjs', does: 'checks in a browser that Dev Mode shows what was recorded' },
}
