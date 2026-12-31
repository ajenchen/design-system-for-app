import { useEffect, useRef, useState } from 'react'
import { ownFolder, type Figure, type Used } from '../own.ts'
import { useOwnSpec } from './library.ts'
import { Heading, StoryLink } from './parts.tsx'

// Everything here is in pixels of the page, except what comes from a figure: that is in points of the phone.
const side = 32
const ruler = 20
const rulerOfSizes = 16
const largest = 3

/** A pixel of the phone is a third of a point, so that much is not a difference. */
const shown = (length: number) =>
  String(Math.abs(Math.round(length) - length) < 0.35 ? Math.round(length) : Math.round(length * 2) / 2)

/** How much room there is. */
function useWidth() {
  const element = useRef<HTMLDivElement>(null)
  const [width, setWidth] = useState(0)
  useEffect(() => {
    const observer = new ResizeObserver(([entry]) => setWidth(entry.contentRect.width))
    observer.observe(element.current!)
    return () => observer.disconnect()
  }, [])
  return { element, width }
}

function Numbers({ figure, scale, left, top }: { figure: Figure; scale: number; left: number; top: number }) {
  const x = (points: number) => left + points * scale
  const y = (points: number) => top + points * scale
  const start = top - figure.around[1] * scale
  const end = y(figure.height + figure.around[3])
  return (
    <>
      {[...figure.top, ...figure.bottom].filter((one) => !one.isSize).map((one, index) => (
        <rect
          key={index} className="measure-room"
          x={x(one.from)} width={(one.to - one.from) * scale}
          y={y(one.span[0])} height={(one.span[1] - one.span[0]) * scale}
        />
      ))}
      {figure.left.map((one, index) => (
        <rect
          key={index} className="measure-room"
          x={x(one.span[0])} width={(one.span[1] - one.span[0]) * scale}
          y={y(one.from)} height={(one.to - one.from) * scale}
        />
      ))}
      {figure.top.map((one, index) => {
        const line = one.isSize ? start - ruler - 4 : start - 4
        const reach = one.isSize ? line + 4 : y(one.reach)
        return (
          <g key={index}>
            <path className="measure-line" fill="none" d={`M${x(one.from)} ${reach}V${line}H${x(one.to)}V${reach}`} />
            <text className="measure-number" textAnchor="middle" x={x((one.from + one.to) / 2)} y={line - 4}>{shown(one.length)}</text>
          </g>
        )
      })}
      {figure.bottom.filter((one) => !one.isSize).map((one, index) => (
        <g key={index}>
          <path
            className="measure-line" fill="none"
            d={`M${x(one.from)} ${y(figure.height - one.reach)}V${end + 4}H${x(one.to)}V${y(figure.height - one.reach)}`}
          />
          <text className="measure-number" textAnchor="middle" x={x((one.from + one.to) / 2)} y={end + 16}>{shown(one.length)}</text>
        </g>
      ))}
      {figure.left.map((one, index) => (
        <g key={index}>
          <path className="measure-line" fill="none" d={`M${x(one.reach)} ${y(one.from)}H${side - 4}V${y(one.to)}H${x(one.reach)}`} />
          <text className="measure-number" textAnchor="end" dominantBaseline="central" x={side - 8} y={y((one.from + one.to) / 2)}>
            {shown(one.length)}
          </text>
        </g>
      ))}
    </>
  )
}

/**
 * A recorded component, up to three times as large, with its distances. The numbers stand outside of the picture and the
 * lines end at the things they measure, so nothing goes through a word.
 */
function Drawing({ figure }: { figure: Figure }) {
  const { element, width: room } = useWidth()
  const [left, top, right, bottom] = figure.around
  const [width, height] = [figure.width + left + right, figure.height + top + bottom]
  const scale = Math.min(largest, (room - side) / width)
  const above = (figure.top.length > 0 ? ruler : 0) + (figure.top.some((one) => one.isSize) ? rulerOfSizes + 4 : 0)
  const below = figure.bottom.some((one) => !one.isSize) ? ruler : 0
  const size = { width: side + width * scale, height: above + height * scale + below }
  const facts = [['寬', figure.width], ['高', figure.height], ['圓角', figure.radius]] as const
  return (
    // As wide as the picture can become, so that small components stand beside each other.
    <li className="document-measure w-full" style={{ flexBasis: side + width * largest, flexGrow: 0 }}>
      <div ref={element} className="w-full">
        {scale > 0 && (
          <div className="relative" style={size}>
            <img
              className="absolute rounded-md border border-divider"
              style={{ left: side, top: above, width: width * scale, height: height * scale }}
              src={`./ui-flow/${ownFolder}/${figure.picture}`}
              alt={figure.title}
            />
            <svg className="absolute inset-0" {...size} aria-hidden>
              <Numbers figure={figure} scale={scale} left={side + left * scale} top={above + top * scale} />
            </svg>
          </div>
        )}
      </div>
      <StoryLink story={figure.story} className="document-link document-gap-tight block text-body">{figure.title}</StoryLink>
      <span className="document-label block">
        {facts.filter(([, length]) => length).map(([name, length]) => `${name} ${shown(length!)}`).join('，')}
      </span>
    </li>
  )
}

const Swatch = ({ color }: { color: string }) => (
  <span className="inline-block size-4 rounded-sm border border-divider align-text-bottom" style={{ background: color }} />
)

/** Fonts, colours and numbers with the name that the code uses. */
const Names = ({ of }: { of: Used[] }) => (
  <dl className="document-measure document-inline grid grid-cols-[auto_1fr] items-baseline gap-x-[var(--layout-space-tight)]">
    {of.map(({ what, name, value, light, dark }) => (
      <div key={what + name} className="contents">
        <dt className="document-label">{what}</dt>
        <dd className="min-w-0 wrap-anywhere text-body text-foreground">
          {light && dark && <><Swatch color={light} /> <Swatch color={dark} /> </>}
          {light ? '' : `${value}　`}<code>{name}</code>
        </dd>
      </div>
    ))}
  </dl>
)

/** How large everything in a component of our own is, and how far apart. Nothing for the others. */
export function Drawings({ of: name }: { of: string }) {
  const spec = useOwnSpec(name)
  if (!spec || spec.figures.length === 0) return null
  return (
    <>
      <Heading>尺寸和距離</Heading>
      <p className="document-text">圖和數字都來自模擬器，單位是 pt。粉紅色是留白，數字是它的寬或高；文字從行高的框量起。</p>
      <ul className="flex flex-wrap items-start gap-[var(--layout-space-loose)]">
        {spec.figures.map((figure) => <Drawing key={figure.picture} figure={figure} />)}
      </ul>
      <Names of={spec.used} />
    </>
  )
}
