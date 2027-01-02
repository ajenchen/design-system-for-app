import { Fragment } from 'react'
import type { Proof } from '../not-native.ts'
import { storyOfRecording, useMeasured, type Measured } from './library.ts'
import { StoryLink } from './parts.tsx'
import { Inline } from './Prose.tsx'

/** Both numbers of every device, and where each of the two can be seen. */
function Numbers({ measured: { pair, ios, ours, results } }: { measured: Measured }) {
  const stories = [['iOS 的畫面', ios], ['我們的畫面', ours]].map(([title, name]) => [title, storyOfRecording(name)])
  return (
    <>
      {pair}。
      {results.length === 0 && '還沒有錄影'}
      {results.map(({ place, ios, ours, isSame }, index) => (
        <Fragment key={place}>
          {index > 0 && '；'}
          {place}：iOS {ios}，我們 {ours}
          {!isSame && <strong>（不一樣）</strong>}
        </Fragment>
      ))}
      。
      {stories.map(([title, story]) => story && <Fragment key={title}><StoryLink story={story}>{title}</StoryLink> </Fragment>)}
    </>
  )
}

/** How a basis was checked in the simulator. Nobody types the numbers: they come from the recordings. */
export function Proofs({ of }: { of: Proof[] }) {
  const measured = useMeasured()
  return of.map(({ kind, what }) => (
    <span key={kind + what} className="document-label block">
      {kind === '實測' && (measured?.[what] ? <Numbers measured={measured[what]} /> : measured && `還沒有量：${what}`)}
      {kind === '測試' && <>UI 測試 <code>{what}</code></>}
      {kind === '畫面' && <>模擬器的畫面 <code>{what}</code></>}
      {kind === '模擬器量不到' && `模擬器量不到：${what}`}
      {kind === '位置' && <>位置：<Inline>{what}</Inline></>}
    </span>
  ))
}
