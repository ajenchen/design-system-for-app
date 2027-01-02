// Makes the recorded pictures small: WebP at the full 3x size is about a third of the PNG, and the difference cannot be
// seen on the flow canvas. The canvas asks for <screen>.png; a browser goes by the content, so the name can stay.
import { createHash } from 'node:crypto'
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { cpus } from 'node:os'
import { join } from 'node:path'
import { launch } from './browser.mjs'
import { root } from './project.mjs'

const kept = join(root, 'build/pictures')

async function encodeInPage([png, quality, cut]) {
  const bytes = Uint8Array.from(atob(png), (letter) => letter.charCodeAt(0))
  const image = await createImageBitmap(new Blob([bytes], { type: 'image/png' }), { colorSpaceConversion: 'none' })
  const { x = 0, y = 0, width = image.width, height = image.height, across = width, scale = across / width } = cut ?? {}
  const canvas = new OffscreenCanvas(Math.round(width * scale), Math.round(height * scale))
  const context = canvas.getContext('2d')
  context.imageSmoothingQuality = 'high'
  context.drawImage(image, x, y, width, height, 0, 0, canvas.width, canvas.height)
  const file = await canvas.convertToBlob({ type: 'image/webp', quality })
  const reader = new FileReader()
  await new Promise((done) => {
    reader.onload = done
    reader.readAsDataURL(file)
  })
  return reader.result.slice(reader.result.indexOf(',') + 1)
}

/**
 * Calls `work` with a function that turns the bytes of a PNG, or of a picture that this made before, into the bytes of a
 * smaller one. With `cut` that shows only a part of it: `{ x, y, width, height }` in pixels, drawn at `scale`, or `across` pixels wide.
 */
export async function shrink(work, quality = 0.95) {
  mkdirSync(kept, { recursive: true })
  let browser
  const pages = []
  const waiting = []
  const start = async () => {
    try {
      browser = await launch()
    } catch {
      console.log('There is no Chromium here, so the pictures stay large. npx playwright install chromium')
      return
    }
    // One context for each core, because the pages of one context share a process.
    const contexts = await Promise.all(cpus().map(() => browser.newContext()))
    pages.push(...(await Promise.all(contexts.map((context) => context.newPage()))))
  }
  let started
  const free = async () => pages.pop() ?? new Promise((resolve) => waiting.push(resolve))
  const encode = async (png, cut) => {
    const file = join(kept, createHash('sha256').update(png).update(quality + (cut ? JSON.stringify(cut) : '')).digest('hex') + '.webp')
    if (existsSync(file)) return readFileSync(file)
    await (started ??= start())
    if (!browser) return png
    const page = await free()
    try {
      const picture = Buffer.from(await page.evaluate(encodeInPage, [png.toString('base64'), quality, cut]), 'base64')
      writeFileSync(file, picture)
      return picture
    } finally {
      const next = waiting.shift()
      if (next) next(page)
      else pages.push(page)
    }
  }
  try {
    await work(encode)
  } finally {
    await browser?.close()
  }
}
