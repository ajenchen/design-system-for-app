#!/usr/bin/env node
// Shows a finished Storybook on this computer. It needs nothing but Node.js, and no network. pack-storybook.mjs puts this
// file beside the site, as the command of the package that it makes; check-storybook.mjs looks at a site through it.
//
//   node serve.mjs [--port=6106]
import { realpathSync } from 'node:fs'
import { readFile } from 'node:fs/promises'
import { createServer } from 'node:http'
import { extname, join, normalize } from 'node:path'
import { fileURLToPath } from 'node:url'

const types = {
  '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.css': 'text/css', '.png': 'image/png', '.webp': 'image/webp',
  '.svg': 'image/svg+xml', '.woff2': 'font/woff2',
}

/** Serves `site` below `folder`, only to this computer, and says where. Port 0 is any that is free. */
export async function serve(site, { folder = '/', port = 0 } = {}) {
  const server = createServer(async (request, response) => {
    const address = normalize(decodeURIComponent(new URL(request.url, 'http://localhost').pathname))
    const path = address.startsWith(folder) ? address.slice(folder.length) : 'outside of the folder'
    const file = join(site, path === '' || path.endsWith('/') ? `${path}index.html` : path)
    try {
      const body = await readFile(file)
      response.writeHead(200, { 'content-type': types[extname(file)] ?? 'application/octet-stream' }).end(body)
    } catch {
      // Browsers ask for this one by themselves.
      response.writeHead(address === '/favicon.ico' ? 204 : 404).end()
    }
  })
  const listen = (at) => new Promise((ready, fail) => server.once('error', fail).listen(at, '127.0.0.1', ready))
  await listen(port).catch((error) => {
    if (error.code !== 'EADDRINUSE') throw error
    return listen(0)
  })
  return { server, address: `http://127.0.0.1:${server.address().port}${folder}` }
}

if (process.argv[1] && realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const port = Number(process.argv.find((one) => one.startsWith('--port='))?.slice('--port='.length) ?? 6106)
  const { address } = await serve(fileURLToPath(new URL('./site', import.meta.url)), { port })
  console.log(`Storybook: ${address}\nCtrl+C stops it.`)
}
