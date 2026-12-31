import { useEffect, useState } from 'react'
import { createUiFlow, type Flow } from '@qijenchen/storybook-config/ui-flow'

type Step = { from: string; to: string; action: string; x: number; y: number; width: number; height: number }
type Recording = { width: number; height: number; edges: Step[]; images: Record<string, string> }

/**
 * The recorded screens as something to click through: a control that leads somewhere in the flow can be pressed, at the
 * place where it is in the real app. It is a set of pictures, so everything else on the screen does nothing.
 */
function RecordedApp({ story, graph }: { story: string; graph: Flow }) {
  const folder = `./ui-flow/${story}/`
  const [recording, setRecording] = useState<Recording | null>()
  const [screen, setScreen] = useState(graph.start)

  useEffect(() => {
    const abort = new AbortController()
    fetch(folder + 'anchors.json', { signal: abort.signal })
      .then((response) => (response.ok ? response.json() : null))
      .then(setRecording, () => abort.signal.aborted || setRecording(null))
    return () => abort.abort()
  }, [folder])

  if (recording === undefined) return null
  if (recording === null) return <p role="alert">還沒有錄影。</p>
  const share = (part: number, whole: number) => `${(part / whole) * 100}%`
  return (
    <main style={{ width: 'fit-content', height: '100vh', marginInline: 'auto' }}>
      <div style={{ position: 'relative', height: '100%', aspectRatio: `${recording.width} / ${recording.height}` }}>
        <img
          key={screen}
          data-recorded-screen={screen}
          style={{ display: 'block', width: '100%', height: '100%' }}
          src={`${folder}${screen}.png?v=${recording.images[screen]}`}
          alt={graph.nodes[screen]?.title}
        />
        {recording.edges
          .filter((step) => step.from === screen)
          .map((step) => (
            <button
              key={step.to}
              type="button"
              aria-label={step.action}
              data-recorded-step={step.to}
              style={{
                position: 'absolute',
                padding: 0,
                border: 0,
                background: 'none',
                cursor: 'pointer',
                left: share(step.x, recording.width),
                top: share(step.y, recording.height),
                width: share(step.width, recording.width),
                height: share(step.height, recording.height),
              }}
              onClick={() => setScreen(step.to)}
            />
          ))}
      </div>
    </main>
  )
}

/** The story of a recording: all screens on one canvas, each with Dev Mode, and the click-through as its prototype. */
export function recordedStory(story: string, graph: Flow) {
  return createUiFlow({
    graph,
    prototype: () => <RecordedApp story={story} graph={graph} />,
    steps: (doc) =>
      Object.fromEntries(
        Object.entries(graph.nodes).map(([id, node]) => [
          id,
          async () => {
            if (node.from) (await present(doc, `[data-recorded-step="${id}"]`)).click()
            const picture = (await present(doc, `[data-recorded-screen="${id}"]`)) as HTMLImageElement
            await picture.decode()
            return picture
          },
        ]),
      ),
  })
}

async function present(doc: Document, selector: string) {
  for (let wait = 0; wait < 200; wait += 1) {
    const element = doc.querySelector<HTMLElement>(selector)
    if (element) return element
    await new Promise((resolve) => setTimeout(resolve, 50))
  }
  throw Error('找不到 ' + selector)
}
