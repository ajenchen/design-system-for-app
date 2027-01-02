// The components that iOS does not have. The page 「我們自己做的地方」 (pages/own) lists them, and the page of each shows what
// scripts/ios/own-specs.mjs measured of it in the recordings.

/** Which recorded thing is drawn with its measures, and in which examples it is looked for. */
type Drawn = { shows: string; in: string[]; most?: number }
type Own = { component: string; title: string; drawn: Drawn[] }

/** The folder of the drawn pictures and the measures. */
export const ownFolder = 'own'

export const own: { group: string; components: Own[] }[] = [
  {
    group: '人',
    components: [
      { component: 'Avatar', title: '頭像', drawn: [{ shows: 'Avatar', in: ['sizes'], most: 6 }] },
    ],
  },
  {
    group: '標示',
    components: [
      { component: 'Tag', title: '標籤', drawn: [{ shows: 'Tag', in: ['status'] }, { shows: 'Tag', in: ['neutral'] }] },
      { component: 'Rating', title: '評分', drawn: [{ shows: 'Rating', in: ['rows', 'give'], most: 4 }] },
    ],
  },
  {
    group: '內容',
    components: [
      {
        component: 'Attachment',
        title: '附件',
        drawn: [{ shows: 'AttachmentRow', in: ['files', 'uploading'] }, { shows: 'AttachmentThumbnail', in: ['photos', 'uploading'], most: 2 }],
      },
      {
        component: 'Comment',
        title: '留言',
        drawn: [{ shows: 'Comment', in: ['thread', 'states', 'menu'], most: 4 }, { shows: 'CommentComposer', in: ['answering', 'composer'], most: 2 }],
      },
      { component: 'ChangeHistory', title: '修改紀錄', drawn: [{ shows: 'ChangeRow', in: ['days', 'fields', 'members'] }] },
    ],
  },
]

/** A distance, or the size of something, along one edge of a component. All numbers are points from its corner. */
type Measure = {
  from: number
  to: number
  /** What it is called in the design: the number in the code where the measured one is less than a point away. */
  length: number
  /** Of a picture or a button. The others are distances. */
  isSize?: true
  /** Where the first thing begins on the way in from the edge with the numbers. */
  reach: number
  /** What the distance spans on the other axis. */
  span: [number, number]
}
export type Figure = {
  story: string
  title: string
  picture: string
  width: number
  height: number
  /** How much of the surroundings the picture shows: left, top, right, bottom. */
  around: [number, number, number, number]
  radius?: number
  top: Measure[]
  bottom: Measure[]
  left: Measure[]
}
/** A font, colour or number that the component said it uses. */
export type Used = { what: string; name: string; value: string; light?: string; dark?: string; isNative: boolean }
export type OwnSpec = { figures: Figure[]; used: Used[] }
