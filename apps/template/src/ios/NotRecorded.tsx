import type { Flow } from '@qijenchen/storybook-config/ui-flow'
import type { Shot } from './graph.ts'
import { Cards, LinkedCard, ShotPicture } from './shared.tsx'

/**
 * The components that a flow uses, as its plan and its code say. scripts/ios/generate-stories.mjs writes it for a product
 * that has the pictures of the library.
 */
export type Parts = {
  /** The components that plan.md names for each screen. */
  screens: Record<string, string[]>
  /** What stands in the code of the flow besides. */
  others: string[]
  about: Record<string, { story: string; summary: string; shot?: Shot }>
}

const PartCards = ({ names, about }: { names: string[]; about: Parts['about'] }) => (
  <Cards>
    {names.map((name) => {
      const { story, summary, shot } = about[name]
      return (
        <LinkedCard key={name} story={story} title={name} picture={shot && <ShotPicture shot={shot} alt={`${name}，元件庫的範例`} />}>
          <span className="document-label block">{summary}</span>
        </LinkedCard>
      )
    })}
  </Cards>
)

const Command = ({ children }: { children: string }) => <code className="document-code">{children}</code>

/** Every screen in words with the parts it is made of. No drawing of the screen: only iOS says how it looks. */
function PartsOfFlow({ graph, parts: { screens, others, about } }: { graph: Flow; parts: Parts }) {
  const isPlanned = Object.keys(screens).length > 0
  return (
    <>
      <p className="document-text">
        下面不是這個 app 的畫面，是每個畫面要用的元件。圖是元件庫的範例，在 iOS 上錄的；點進去看說明和規格。
      </p>
      {Object.entries(graph.nodes).map(([id, { title, detail, from, action }]) => (
        <section key={id} data-document-level={2} className="document-flow">
          <h2 data-document-level={2} className="document-h2">{title}</h2>
          <p className="document-text">
            {from && action && `從「${graph.nodes[from]?.title}」${action}。`}{detail}
          </p>
          {screens[id]?.length > 0 && <PartCards names={screens[id]} about={about} />}
        </section>
      ))}
      {others.length > 0 && (
        <section data-document-level={2} className="document-flow">
          <h2 data-document-level={2} className="document-h2">{isPlanned ? '程式裡還用到' : '這條流程用到'}</h2>
          <PartCards names={others} about={about} />
        </section>
      )}
    </>
  )
}

/** A new flow or example, or a copy of the repository on a computer that got no recording yet. Nothing is wrong. */
export const NotRecorded = ({ graph, parts, isExample = false }: { graph: Flow; parts?: Parts; isExample?: boolean }) => (
  <main className="document-flow p-[var(--layout-space-loose)]">
    <h1 className="document-h1">{graph.title}：還沒有錄影</h1>
    <p className="document-text">
      iOS 還沒有畫過這{isExample ? '個範例' : '條流程'}，所以沒有畫面可以看。錄好以後，這一頁就換成{isExample ? '畫面' : '流程圖'}。
    </p>
    <ul className="document-list">
      <li>程式就在有 Xcode 27 的 Mac 上：<Command>npm run ios:record -- --changed</Command></li>
      <li>程式在別的電腦上：<Command>npm run ios:handoff</Command> 裝成一個檔案，帶去這樣的 Mac 錄，再帶一個檔案回來。那台 Mac 不需要網路</li>
    </ul>
    {parts && <PartsOfFlow graph={graph} parts={parts} />}
  </main>
)
