import type { Meta, StoryObj } from '@storybook/react-vite'
import { aboutStoryId, devices, devicesOf, exampleStoryId, productStoryId } from '../../graph.ts'
import { groups, levelOf, productNames, products } from '../library.ts'
import { Card, Cards, Heading, Page, StoryLink } from '../parts.tsx'
import { Prose } from '../Prose.tsx'

const intro = `
用 SwiftUI 做 iPhone、iPad 和 iPhone Duo app 的元件庫。原則是先用 iOS 內建的，缺的才做，所以每個元件都寫明是哪一種：

- **原生**：iOS 已經有，直接用。頁面說明什麼時候用、怎麼用才會跟整套一致。
- **原生加固定組法**：把 iOS 的零件用固定的方式組起來。
- **自製**：iOS 沒有，才自己做。

這裡的畫面都是真的 app 在模擬器裡錄下來的，不是另外畫的圖。
`

const reading = `
每個範例是一張畫布，並排同一個畫面的標準、深色和最大字級。產品的畫布是操作流程：線從按下的地方連到下一個畫面，上面的分頁一次看一段流程。

- 滾動或拖曳可以移動。縮放用右上角的 + 和 −，或兩指開合。
- 手機上看全圖太小：先選上面的分頁，再兩指放大。
- 畫面右上角的圖示打開可以點的原型，按同樣的按鈕就會走到下一個畫面。
- 畫布上面可以換裝置，下次打開還是同一個。沒有得選的，在每個裝置上都一樣。
`

const devMode = `
點畫布上任何一個元件，右邊就會出現它的規格，手機上在下面：

- **名字、寬高和內距**：從模擬器量到的，單位是 pt（面板上寫 px，數字相同）。
- **跟旁邊的距離**：選好就看得到。用滑鼠滑到另一個上面，看兩個之間隔多少。
- **顏色、字級、圓角的名字**：寫程式就用這個名字。
- **SwiftUI**：這個元件在程式裡怎麼寫。

再點一次同一個地方，會選到裡面的文字或圖示。
`

function Start() {
  return (
    <Page title="iOS 元件庫">
      <Prose>{intro}</Prose>
      <ul className="document-list">
        <li>不知道要用哪個元件：<StoryLink story="ios-needs--all">找元件</StoryLink></li>
        <li>哪些不是 iOS 給的、憑什麼：<StoryLink story="ios-own--all">我們自己做的地方</StoryLink></li>
        <li>放進自己的 app：<StoryLink story="ios-use--all">安裝與使用</StoryLink></li>
      </ul>
      <Heading>怎麼看畫布</Heading>
      <Prose>{reading}</Prose>
      <Heading>怎麼看設計規格（Dev Mode）</Heading>
      <Prose>{devMode}</Prose>
      <Heading>用它做的產品</Heading>
      {productNames.map((product) => (
        <section key={product} data-document-level={3} className="document-flow">
          <h3 className="document-h3">{product}</h3>
          <Cards>
            {products.filter(({ flow }) => flow.product === product).map(({ name, flow }) => {
              const story = productStoryId(name, devicesOf(flow)[0])
              return (
                <Card key={name} story={story} picture={{ story, screen: flow.start }} title={flow.title}>
                  <span className="document-label block">
                    {devicesOf(flow).map((one) => devices[one].title).join('、')}
                  </span>
                </Card>
              )
            })}
          </Cards>
        </section>
      ))}
      <Heading>所有元件</Heading>
      {groups.filter((group) => group.components.length > 0).map((group) => (
        <section key={group.name} data-document-level={3} className="document-flow">
          <h3 className="document-h3">{group.name}</h3>
          <Cards>
            {group.components.map(({ component, summary, examples }) => (
              <Card
                key={component}
                story={aboutStoryId(component)}
                picture={examples[0] && { story: exampleStoryId(component, examples[0].id), screen: 'standard' }}
                title={component}
              >
                <span className="block text-body text-fg-secondary">{summary}</span>
                <span className="document-label document-gap-tight block">{levelOf(component)}</span>
              </Card>
            ))}
          </Cards>
        </section>
      ))}
    </Page>
  )
}

export default { id: 'ios-start' } satisfies Meta

export const Overview: StoryObj = { name: '總覽', parameters: { layout: 'padded' }, render: () => <Start /> }
