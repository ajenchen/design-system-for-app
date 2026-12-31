import type { MouseEvent, ReactNode } from 'react'
import { shotOf } from '../graph.ts'
import { LinkedCard, ShotPicture } from '../shared.tsx'
import { useRecorded } from './library.ts'

export { Cards, StoryLink } from '../shared.tsx'

// The pages use the DS's own look for documents: the document-* classes of its stories-helpers/document.css.

export function Page({ title, children }: { title: string; children: ReactNode }) {
  return (
    <main className="document-flow">
      <h1 className="document-h1">{title}</h1>
      {children}
    </main>
  )
}

export function Heading({ level = 2, children }: { level?: 2 | 3; children: ReactNode }) {
  const Tag = level === 2 ? 'h2' : 'h3'
  return (
    <Tag data-document-level={level} className={level === 2 ? 'document-h2' : 'document-h3'}>
      {children}
    </Tag>
  )
}

export type Fact = [term: ReactNode, text: ReactNode]

/** The space between two rows lets a finger hit a link and not the one below it. */
export const Facts = ({ facts }: { facts: Fact[] }) => (
  <dl className="document-measure document-gap-tight grid grid-cols-[auto_1fr] items-baseline gap-x-[var(--layout-space-tight)] gap-y-[calc(var(--layout-space-tight)/2)]">
    {facts.map(([term, text], index) => (
      <div key={index} className="contents">
        <dt className="document-label">{term}</dt>
        <dd className="min-w-0 wrap-anywhere text-body text-foreground">{text}</dd>
      </div>
    ))}
  </dl>
)

/** A row of a table with the titles of its columns, because a phone is too narrow for the columns. */
export const FactRow = ({ item, facts }: { item: ReactNode; facts: Fact[] }) => (
  <li className="document-measure border-t border-divider pt-[var(--layout-space-tight)]">
    <strong className="block text-body-lg font-medium text-foreground">{item}</strong>
    <Facts facts={facts} />
  </li>
)

/** Goes to a part of this page. The address of the page belongs to Storybook. */
export function JumpLink({ to, children }: { to: string; children: ReactNode }) {
  const jump = (event: MouseEvent) => {
    event.preventDefault()
    document.getElementById(to)?.scrollIntoView()
  }
  return <a className="document-link" href={`#${to}`} onClick={jump}>{children}</a>
}

/** The part of a recorded screen that shows the component, always 4:3. Or the whole screen. */
export function Picture({ story, screen, alt, isWhole = false }: {
  story: string
  screen: string
  alt: string
  isWhole?: boolean
}) {
  const recorded = useRecorded()
  return (
    <ShotPicture shot={shotOf(recorded, story, screen)} alt={alt} isWhole={isWhole}>
      {recorded && <span className="document-label grid h-full place-items-center">還沒有錄影</span>}
    </ShotPicture>
  )
}

/** A picture with a title and a line of text; all of it leads to a page. */
export function Card({ story, picture, title, children }: {
  story: string
  /** Some components are only text. */
  picture: { story: string; screen: string } | undefined
  title: string
  children?: ReactNode
}) {
  return <LinkedCard story={story} title={title} picture={picture && <Picture {...picture} alt="" />}>{children}</LinkedCard>
}
