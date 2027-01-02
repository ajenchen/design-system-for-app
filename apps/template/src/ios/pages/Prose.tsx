import { Children, Fragment, isValidElement, type CSSProperties, type ReactNode } from 'react'
import { ScrollArea, ScrollBar } from '@qijenchen/design-system'
import { Markdown } from '@storybook/addon-docs/blocks'
import { aboutStoryId, devicesOf, exampleName, faultSet, lineOf, productStoryId } from '../graph.ts'
import { components, drawingOf, products, storyOfRecording } from './library.ts'
import { proofOf } from '../not-native.ts'
import { FactRow, Facts, StoryLink, type Fact } from './parts.tsx'
import { Proofs } from './Proofs.tsx'
import { SwiftCode } from './SwiftCode.tsx'

type Parts = { children?: ReactNode }

const look = (Tag: 'p' | 'ul' | 'ol' | 'blockquote', className: string) => ({ children }: Parts) =>
  <Tag className={className}>{children}</Tag>
const heading = (Tag: 'h2' | 'h3' | 'h4') => ({ children }: Parts) =>
  <Tag data-document-level={Tag[1]} className={`document-${Tag}`}>{children}</Tag>

const partsOf = (node: ReactNode) => Children.toArray(node).filter((part) => isValidElement<Parts>(part))
const isFilled = (node: ReactNode) => Children.toArray(node).some((part) => typeof part !== 'string' || part.trim())
const cellsOf = (row: ReactNode) => partsOf(row).map((cell) => cell.props.children)

/** A basis says how it was checked in the simulator, such as `實測：notice-close`. The page shows the numbers, then what comes after. */
function Checked({ how }: { how: string }) {
  const { text, proofs } = proofOf(decodeURIComponent(how))
  return <><Proofs of={proofs} />{text && <Inline>{text}</Inline>}</>
}
/** In brackets it ends with them: 「（實測：notice-close）」. */
const withChecks = (text: string) =>
  text.replace(/(?<=^\|.*)(?:實測|測試|(?<!的)畫面|模擬器量不到|位置)：(?:（[^（）|\n]*）|[^（）|\n])*(?<!\s)/gm, (how) => `<Checked how="${encodeURIComponent(how)}" />`)

/** A basis names a place where iOS is broken by its recording. The page shows it with its title, one tap away. */
function FaultLink({ name }: { name: string }) {
  const story = storyOfRecording(name)
  const example = components.find(({ component }) => component === faultSet)?.examples.find(({ id }) => exampleName(faultSet, id) === name)
  return story && example ? <StoryLink story={story}>{example.title}</StoryLink> : <code className="document-code">{name}</code>
}
const withFaults = (text: string) =>
  text.replace(/(?<![\w`/-])iosfaults-[a-z0-9-]+/g, (name) => `<FaultLink name="${name}" />`)

/**
 * In code within a line this Markdown takes away a `\` before a sign, as if it was text: `\.today` became `.today`. Of two it
 * leaves one. In a table `\|` is how Markdown writes `|`, in code too. A block of code stays as it is.
 */
const withBackslashes = (text: string) =>
  text.replace(/^ *(```+)[^]*?^ *\1|(`+)(?:(?!\2)`|[^`])+\2/gm, (found, _, code, at) => {
    if (!code) return found
    const isInTable = text[text.lastIndexOf('\n', at) + 1] === '|'
    return found.replace(isInTable ? /\\(?!\|)/g : /\\/g, '\\\\')
  })

/** The rows of a table below each other. A table that has its two columns twice is a list of names and what they mean. */
function PhoneTable({ titles, rows }: { titles: ReactNode[]; rows: ReactNode[][] }) {
  if (titles.length === 4 && titles.slice(0, 2).join() === titles.slice(2).join()) {
    const facts = rows.flatMap(([name, text, nextName, nextText]) => [[name, text], [nextName, nextText]] as Fact[])
    return <div className="md:hidden"><Facts facts={facts.filter(([name]) => isFilled(name))} /></div>
  }
  return (
    <ul className="document-flow md:hidden">
      {rows.map(([item, ...cells], index) => {
        const facts = cells.map((text, column): Fact => [titles[column + 1], text])
        return <FactRow key={index} item={item} facts={facts.filter(([, text]) => isFilled(text))} />
      })}
    </ul>
  )
}

function Table({ children }: Parts) {
  const [head, body] = partsOf(children)
  return (
    <>
      <ScrollArea aria-label="表格" className="document-table-frame max-md:hidden">
        <table className="document-table">{children}</table>
        <ScrollBar orientation="horizontal" />
      </ScrollArea>
      <PhoneTable
        titles={cellsOf(partsOf(head.props.children)[0].props.children)}
        rows={partsOf(body.props.children).map((row) => cellsOf(row.props.children))}
      />
    </>
  )
}

/** On a phone a line that is too long goes on below, a little further in (.storybook/storybook.css). */
function CodeLine({ isSwift, children: line }: { isSwift: boolean; children: string }) {
  const code = line.trimStart()
  const indent = line.slice(0, line.length - code.length)
  return (
    <span className="code-line" style={{ '--indent': indent.length } as CSSProperties}>
      <span className="max-md:hidden">{indent}</span>
      {isSwift ? <SwiftCode>{code}</SwiftCode> : code}
      {'\n'}
    </span>
  )
}

/** What a screen reader calls every code block, by its code: the heading above it, with a number when there are several. */
function namesOfCode(text: string) {
  const blocks: { heading: string; code: string }[] = []
  let [heading, open] = ['', false]
  for (const line of text.split('\n')) {
    if (line.startsWith('```')) {
      open = !open
      if (open) blocks.push({ heading, code: '' })
    } else if (open) blocks[blocks.length - 1].code += `${line}\n`
    else heading = /^#+ (.+)/.exec(line)?.[1] ?? heading
  }
  return new Map(blocks.map((block) => {
    const same = blocks.filter((one) => one.heading === block.heading)
    const number = same.length > 1 ? ` ${same.indexOf(block) + 1}` : ''
    return [block.code.trimEnd(), block.heading ? `程式碼：${block.heading}${number}` : '程式碼']
  }))
}

const codeBlock = (names: Map<string, string>) => ({ children }: Parts) => {
  const code = Children.toArray(children)[0]
  if (!isValidElement<Parts & { className?: string }>(code)) return <pre className="document-pre">{children}</pre>
  const text = String(code.props.children).trimEnd()
  const lines = text.split('\n')
  const isSwift = Boolean(code.props.className?.includes('swift'))
  return (
    <ScrollArea aria-label={names.get(text) ?? '程式碼'} className="document-pre-frame">
      <pre className="document-pre-text max-md:whitespace-pre-wrap max-md:wrap-anywhere">
        {lines.map((line, index) => <CodeLine key={index} isSwift={isSwift}>{line}</CodeLine>)}
      </pre>
      <ScrollBar orientation="horizontal" />
    </ScrollArea>
  )
}

/** A drawing that is next to the specification: `![what it shows](Layout.rows.spec.svg)`. */
const Drawing = ({ src, alt }: { src?: string; alt?: string }) =>
  <img className="block h-auto max-w-full rounded-lg border border-divider" src={drawingOf(src)} alt={alt} />

function Link({ href = '', children }: Parts & { href?: string }) {
  return <a className="document-link" href={href} target="_blank" rel="noreferrer">{children}</a>
}

const codeAbout = (about?: string) => ({ children: text }: Parts) => {
  if (about === 'iOS') return <code className="document-code">{text}</code>
  const flow = products.find((one) => one.name === text)?.flow
  if (flow) {
    return (
      <StoryLink story={productStoryId(String(text), devicesOf(flow)[0])}>{`${flow.product}：${flow.title}`}</StoryLink>
    )
  }
  const [name, id] = String(text).split('/')
  const component = components.find((one) => one.component === name)
  const example = component?.examples.find((one) => one.id === id)
  if (example) {
    return <StoryLink story={lineOf(name, example)}>{`${name} › ${example.title}`}</StoryLink>
  }
  if (component && !id && name !== about) return <StoryLink story={aboutStoryId(name)}>{name}</StoryLink>
  return <code className="document-code">{text}</code>
}

type Text = {
  /** The component that the text is about. Its own name is not a link. About `iOS` no name is: `Slider` is Apple's there. */
  about?: string
  children: string
}

/**
 * Markdown in the DS's own look for documents.
 *
 * The name of a component as code leads to its page: `Search`. With an example it leads to that: `Search/tokens`.
 * The name of a flow leads to its canvas: `equipment-loan-borrow`.
 * A drawing is a file next to the specification: `![what it shows](Layout.rows.spec.svg)`.
 */
export function Prose({ about, children }: Text) {
  return (
    <Markdown
      options={{
        wrapper: Fragment,
        forceBlock: true,
        overrides: {
          h2: heading('h2'), h3: heading('h3'), h4: heading('h4'),
          p: look('p', 'document-text'),
          ul: look('ul', 'document-list'), ol: look('ol', 'document-list'),
          blockquote: look('blockquote', 'document-quote'),
          table: Table, pre: codeBlock(namesOfCode(children)), code: codeAbout(about), a: Link, img: Drawing, Checked, FaultLink,
        },
      }}
    >
      {withBackslashes(withFaults(withChecks(children)))}
    </Markdown>
  )
}

/** A few words of Markdown inside other text. */
export function Inline({ about, children }: Text) {
  return (
    <Markdown options={{ wrapper: Fragment, forceInline: true, overrides: { code: codeAbout(about), a: Link, FaultLink } }}>
      {withBackslashes(withFaults(children))}
    </Markdown>
  )
}
