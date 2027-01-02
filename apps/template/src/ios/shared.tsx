import type { MouseEvent, ReactNode } from 'react'
import { SELECT_STORY } from 'storybook/internal/core-events'
import { addons } from 'storybook/preview-api'
import type { Shot } from './graph.ts'

// What the pages about the library and the flows of a product both show.

/** Goes to another page of this Storybook without loading Storybook again. */
export function StoryLink({ story, className = 'document-link', children }: {
  story: string
  className?: string
  children: ReactNode
}) {
  const open = (event: MouseEvent) => {
    if (window.parent === window || event.metaKey || event.ctrlKey || event.altKey || event.shiftKey) return
    event.preventDefault()
    addons.getChannel().emit(SELECT_STORY, { storyId: story })
  }
  return (
    <a className={className} href={`./?path=/story/${story}`} onClick={open}>
      {children}
    </a>
  )
}

/** The part of a recorded screen that shows the component, always 4:3. Or the whole screen. */
export function ShotPicture({ shot, alt, isWhole = false, children }: {
  shot: Shot | undefined
  alt: string
  isWhole?: boolean
  /** Instead of a picture that is not there. */
  children?: ReactNode
}) {
  const isCut = !isWhole || !shot
  return (
    <span className={`block overflow-hidden rounded-lg border border-divider bg-muted ${isCut ? 'aspect-[4/3]' : ''}`}>
      {shot ? (
        <img
          className={isCut && shot.width / shot.height > 4 / 3 ? 'block h-full w-full object-cover' : 'block h-auto w-full'}
          style={isCut ? { transform: `translateY(${(-100 * shot.top) / shot.height}%)` } : { aspectRatio: shot.width / shot.height }}
          src={`./ui-flow/${shot.story}/${shot.screen}.png?v=${shot.version}`}
          alt={alt}
          loading="lazy"
        />
      ) : children}
    </span>
  )
}

export const Cards = ({ children }: { children: ReactNode }) => (
  <ul className="grid grid-cols-2 md:grid-cols-4 lg:grid-cols-5 gap-[var(--layout-space-loose)]">{children}</ul>
)

/** A picture with a title and a line of text; all of it leads to a page. */
export function LinkedCard({ story, title, picture, children }: { story: string; title: string; picture?: ReactNode; children?: ReactNode }) {
  return (
    <li>
      <StoryLink story={story} className="group block">
        {picture}
        <strong className="document-gap-tight block text-body-lg font-medium text-foreground group-hover:text-primary-hover">
          {title}
        </strong>
        {children}
      </StoryLink>
    </li>
  )
}
