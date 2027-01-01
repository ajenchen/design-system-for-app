import type { Meta, StoryObj } from '@storybook/react-vite'
import { aboutStoryId, faultSet, lineOf } from '../../graph.ts'
import { groupsOf, type Group, type NotNative } from '../../not-native.ts'
import { own } from '../../own.ts'
import { find, notNative, useMeasured } from '../library.ts'
import { Card, Cards, FactRow, Heading, JumpLink, Page, StoryLink, type Fact } from '../parts.tsx'
import { Inline } from '../Prose.tsx'

/** The components that iOS does not have. Their measures are on their pages. */
const Ours = () => (
  <Cards>
    {own.flatMap(({ components }) => components).map(({ component, title, drawn: [{ in: [example] }] }) => (
      <Card key={component} story={aboutStoryId(component)} picture={{ story: lineOf(component, find(component).examples.find(({ id }) => id === example)!), screen: 'standard' }} title={`${title} ${component}`}>
        <span className="block text-body text-fg-secondary">{find(component).summary}</span>
      </Card>
    ))}
  </Cards>
)

/** What we decided in one component. What iOS has there and how it was measured is on its page. */
const Decisions = ({ of: { name, level, decisions } }: { of: NotNative }) => (
  <section data-document-level={3} className="document-flow">
    <h3 className="document-h3">
      <StoryLink story={aboutStoryId(name)}>{name}</StoryLink>
      <span className="document-label block">{level}</span>
    </h3>
    <ul className="document-flow">
      {decisions.map(({ item, ours, why, basis, source }) => (
        <FactRow
          key={item + ours}
          item={<Inline about={name}>{item}</Inline>}
          facts={[['我們的', ours], ['為什麼', why], ['依據', basis ? source : `還沒有${source && `：${source}`}`]]
            .map(([term, text]): Fact => [term, <Inline about={name}>{text}</Inline>])}
        />
      ))}
    </ul>
  </section>
)

const Reasons = ({ of }: { of: Group[] }) => of.map(({ id, title, meaning, count, components }) => (
  <section key={id} id={id} data-document-level={2} className="document-flow">
    <h2 className="document-h2">{title}：{count} 項</h2>
    <p className="document-text">{meaning}</p>
    {components.map((one) => <Decisions key={one.name} of={one} />)}
  </section>
))

function OwnPage() {
  const measured = useMeasured()
  const groups = measured && groupsOf(notNative, measured).filter(({ count }) => count > 0)
  return (
    <Page title="我們自己做的地方">
      <p className="document-text">iOS 有的就直接用。這一頁只列其他的，每一項都寫原因和依據。點元件的名字，看它的尺寸、iOS 怎麼做和量到的數字。</p>
      <Heading>iOS 沒有的元件</Heading>
      <Ours />
      <Heading>我們決定的細節，依據是</Heading>
      {!groups && <p className="document-text">讀取中⋯</p>}
      <ul className="document-list">
        {groups?.map(({ id, title, count }) => (
          <li key={id}>
            <JumpLink to={id}>{title}</JumpLink>：{count} 項
            {id === 'faults' && <>。<StoryLink story={aboutStoryId(faultSet)}>看 iOS 壞掉的樣子</StoryLink></>}
          </li>
        ))}
      </ul>
      {groups && <Reasons of={groups} />}
    </Page>
  )
}

export default { id: 'ios-own' } satisfies Meta

export const All: StoryObj = { name: '我們自己做的地方', parameters: { layout: 'padded' }, render: () => <OwnPage /> }
