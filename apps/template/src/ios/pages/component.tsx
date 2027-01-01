import type { StoryObj } from '@storybook/react-vite'
import {
  aboutStoryId, devices, devicesOf, exampleGraph, exampleStoryId, faultSet, isProof, isRepair, isSet, layoutSet, repairOf, usersOf,
  type Component, type Example, type Fault,
} from '../graph.ts'
import { Drawings } from './Drawings.tsx'
import { components, find, isShown, specOf } from './library.ts'
import { Heading, Page, Picture, StoryLink } from './parts.tsx'
import { Inline, Prose } from './Prose.tsx'

/** An example: the screens of the iPhone, and the first screen of every other device it was recorded on. */
function ExampleSection({ component, id }: { component: Component; id: string }) {
  const example = component.examples.find((one) => one.id === id)!
  const pictures = devicesOf(example).flatMap((device) => {
    const story = exampleStoryId(component.component, id, device)
    const screens = Object.entries(exampleGraph(component, id, device).nodes).filter(([screen]) => isShown(story, screen)).map(([screen, { title }]) => ({ screen, title }))
    return device === 'iphone'
      ? screens.map((one) => ({ story, ...one }))
      : screens.slice(0, 1).map(({ screen }) => ({ story, screen, title: devices[device].title }))
  })
  return (
    <section data-document-level={3} className="document-flow">
      <h3 className="document-h3"><ExampleLink of={component} example={example} /></h3>
      <p className="document-text">{example.detail}</p>
      <ul className="grid grid-cols-2 md:grid-cols-4 lg:grid-cols-6 gap-[var(--layout-space-tight)]">
        {pictures.map(({ story, screen, title }) => (
          <li key={story + screen}>
            <StoryLink story={story} className="block">
              <Picture story={story} screen={screen} alt={`${example.title}：${title}`} />
              <span className="document-label document-gap-tight block">{title}</span>
            </StoryLink>
          </li>
        ))}
      </ul>
    </section>
  )
}

const ExampleLink = ({ of: { component }, example, children = example.title }: { of: Component; example: Example; children?: string }) =>
  <StoryLink story={exampleStoryId(component, example.id, devicesOf(example)[0])}>{children}</StoryLink>

/** Where iOS is broken for this component. The page of the faults shows both pictures beside each other. */
const Faults = ({ set, faults }: { set: Component; faults: Fault[] }) => (
  <>
    <Heading>iOS 壞掉的地方</Heading>
    <ul className="document-list">
      {faults.map((fault) => {
        const repair = set.examples.find(({ id }) => id === repairOf(fault.id))
        return (
          <li key={fault.id}>
            <ExampleLink of={set} example={fault} />：<Inline>{fault.instead}</Inline>
            {repair && <ExampleLink of={set} example={repair}>看改過的樣子</ExampleLink>}
          </li>
        )
      })}
    </ul>
    <p className="document-text"><StoryLink story={aboutStoryId(set.component)}>兩張圖放在一起看</StoryLink>。</p>
  </>
)

function ComponentPage({ name }: { name: string }) {
  const component = find(name)
  const spec = specOf(name)
  const isOfIOS = name === layoutSet
  const examples = isOfIOS ? component.examples : component.examples.filter((one) => !isProof(component, one))
  const ofSets = components.filter((one) => isSet(one.component))
    .flatMap((set) => set.examples.filter((one) => usersOf(set, one).includes(name)).map((example) => ({ set, example })))
  const faults = ofSets.filter(({ set, example }) => set.component === faultSet && !isProof(set, example) && !isRepair(example))
  const proofs = [
    ...component.examples.filter((one) => !examples.includes(one)).map((example) => ({ set: component, example })),
    ...ofSets.filter(({ set, example }) => isProof(set, example)),
  ]
  return (
    <Page title={isOfIOS ? 'iOS 自己怎麼排' : name}>
      <Prose about={name}>{spec?.intro ?? component.summary}</Prose>
      {examples.length > 0 && <Heading>{isOfIOS ? '畫面' : '範例'}</Heading>}
      {examples.map(({ id }) => <ExampleSection key={id} component={component} id={id} />)}
      <Drawings of={name} />
      {!isOfIOS && <Prose about={name}>{spec?.rest ?? '規格還沒寫。'}</Prose>}
      {faults.length > 0 && <Faults set={faults[0].set} faults={faults.map(({ example }) => example as Fault)} />}
      {proofs.length > 0 && (
        <details data-document-level={2} className="document-flow">
          <summary className="document-h3 cursor-pointer">其他錄過的畫面</summary>
          <ul className="document-list">
            {proofs.map(({ set, example }) => <li key={set.component + example.id}><ExampleLink of={set} example={example} /></li>)}
            {ofSets.some(({ set }) => set.component === layoutSet) && <li><StoryLink story={aboutStoryId(layoutSet)}>iOS 自己怎麼排</StoryLink></li>}
          </ul>
        </details>
      )}
    </Page>
  )
}

/** The page of a component: what it is, its examples and its specification. */
export const componentPage = (name: string): StoryObj => ({
  parameters: { layout: 'padded' },
  render: () => <ComponentPage name={name} />,
})
