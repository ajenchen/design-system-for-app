import type { StoryObj } from '@storybook/react-vite'
import { aboutStoryId, devices, devicesOf, exampleStoryId, faultSet, isProof, isFromTest, isRepair, repairOf, walkOf, type Decided, type Example, type Fault } from '../graph.ts'
import { components } from './library.ts'
import { Facts, JumpLink, Page, Picture, StoryLink, type Fact } from './parts.tsx'
import { Inline } from './Prose.tsx'

const looks = { standard: '標準', dark: '深色', largest: '最大字級', end: '滑到底以後', written: '打完字以後', chosen: '選了三列以後' }

/** What the user said about it, and first what that means: alone, the words do not say it. One about one component stands in its specification. */
function Decision({ of: decision }: { of: Decided }) {
  if ('words' in decision) return `保留我們的做法：「${decision.words}」（${decision.date}）`
  return <>保留我們的做法：寫在 <StoryLink story={aboutStoryId(decision.spec)}>{decision.spec}</StoryLink> 的「不是 iOS 給的」</>
}

/** One place where iOS is broken: how it looks there, and what the library does instead. */
function FaultSection({ fault }: { fault: Fault }) {
  const repair = examples.find(({ id }) => id === repairOf(fault.id))
  const decision = set?.decided?.find(({ for: ids }) => ids.includes(fault.id))
  const { id, title, detail, native, instead, apple, usedBy, seen, look = 'standard' } = fault
  return (
    <section id={id} data-document-level={2} className="document-flow">
      <h2 className="document-h2">{title}</h2>
      <p className="document-text"><Inline about="iOS">{detail}</Inline></p>
      <ul className="document-measure grid grid-cols-2 md:grid-cols-3 items-start gap-[var(--layout-space-tight)]">
        {devicesOf(fault).flatMap((device) => [fault, repair].map((example) => ({ device, example }))).map(({ device, example }) => {
          if (!example || !devicesOf(example).includes(device)) return null
          const story = exampleStoryId(faultSet, example.id, device)
          const parts = [...(repair ? [example === fault ? 'iOS 本來的樣子' : '我們改過的樣子'] : []), devices[device].title]
          const name = [...parts, ...(look === 'standard' ? [] : [looks[look]])].join('，')
          return (
            <li key={story}>
              <StoryLink story={story} className="block">
                <Picture isWhole story={isFromTest(look) ? walkOf(story, device) : story} screen={look} alt={`${title}：${name}`} />
                <span className="document-label document-gap-tight block">{name}</span>
              </StoryLink>
            </li>
          )
        })}
      </ul>
      <Facts
        facts={[
          ['iOS 的寫法', <Inline about="iOS">{native}</Inline>],
          ['我們改用', <Inline>{instead}</Inline>],
          ...(apple ? [['Apple 怎麼寫', <Inline>{apple}</Inline>] as Fact] : []),
          ...(decision ? [['使用者的決定', <Decision of={decision} />] as Fact] : []),
          ['看到的版本', `iOS ${seen}`],
          ['用在', usedBy.map((name, index) => (
            <span key={name}>{index > 0 && '、'}<StoryLink story={aboutStoryId(name)}>{name}</StoryLink></span>
          ))],
        ]}
      />
    </section>
  )
}

const set = components.find(({ component }) => component === faultSet)
const examples: Example[] = set?.examples.filter((one) => !isProof(set, one)) ?? []
const faults = examples.filter((one) => !isRepair(one)) as Fault[]

/** Every place where the library leaves the way of iOS because it is broken there. */
export const faultsPage: StoryObj = {
  parameters: { layout: 'padded' },
  render: () => (
    <Page title="iOS 壞掉的地方">
      <p className="document-text">
        iOS 有的就直接用，只有這 {faults.length} 個地方不行：照 iOS 的寫法做，畫面會壞掉。「iOS 本來的樣子」都是模擬器裡錄的，只用 iOS 的程式，沒有用到這個元件庫。每一個要不要這樣改，由使用者決定；iOS 修好了，就改回它的寫法。
      </p>
      <ul className="document-list">
        {faults.map(({ id, title }) => <li key={id}><JumpLink to={id}>{title}</JumpLink></li>)}
      </ul>
      {faults.map((fault) => <FaultSection key={fault.id} fault={fault} />)}
    </Page>
  ),
}
