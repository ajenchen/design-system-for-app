import type { Device } from './graph.ts'
export { componentPage } from './pages/component.ts'
export declare const exampleOf: (name: string, id: string, device?: Device) => ReturnType<typeof import('./RecordedApp.ts').recordedStory>
