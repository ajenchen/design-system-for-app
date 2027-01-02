// The table 「在 iOS 哪裡做同一件事」 of a specification.
import { cellsOf, jobHeading as title } from '../../apps/template/src/ios/not-native.ts'

export const columns = ['範例', '這裡的人在做什麼', 'iOS 裡做同一件事的地方', '從那裡拿的', '也找過']
export const nothing = '沒有找到'

export const inCode = (text) => [...text.matchAll(/`([^`]+)`/g)].map(([, code]) => code)

export function tableIn(spec) {
  const sections = spec.split(/^## /m).slice(1)
  const at = sections.findIndex((section) => section.startsWith(`${title}\n`))
  if (at < 0) return { fault: `沒有「${title}」這一段` }
  const others = ['從 iOS 拿的', '不是 iOS 給的'].map((other) => sections.findIndex((section) => section.startsWith(`${other}\n`))).filter((one) => one >= 0)
  if (others.some((one) => one < at)) return { fault: `「${title}」要在「從 iOS 拿的」和「不是 iOS 給的」的上面：先找到，再拿` }
  const [titles, , ...rows] = sections[at].split('\n').filter((line) => line.startsWith('|')).map(cellsOf)
  if (titles?.join() !== columns.join()) return { fault: `「${title}」的欄位是${columns.join('、')}` }
  return { rows: rows.map(([examples, job, place, parts, looked = '']) => ({
    examples: inCode(examples), job, place, looked,
    parts: parts.split('；').map((one) => one.trim()).filter((one) => one && one !== '—'),
  })) }
}
