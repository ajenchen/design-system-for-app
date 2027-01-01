# Avatar

幫人認出「這是誰」或「這是哪一件」的圖。層級：**自製**。iOS 的「聯絡人」和「訊息」裡有頭像，但沒有公開成元件；這裡照它們做（`people-contacts`）。

## 何時用

- 清單列的開頭、詳情頁的開頭，跟「聯絡人」（實測：avatar-row-size）和 App Store 一樣。

## 怎麼用

```swift
Avatar(.image(person.picture, name: person.name))              // 人：有照片就放照片，沒有就寫縮寫
Avatar(.name("林以澄"))                                        // 人，一定沒有照片時
Avatar(.name("東館文具行"), shape: .thing)                      // 公司、店家：建築物
Avatar(.symbol("fan", hue: .turquoise), shape: .thing)          // 一件東西，顏色是它的分類
Avatar(.symbol("ladybug", hue: .red), shape: .thing, size: .inline)  // 只說它是哪一種：小圖示
Avatar(.url(person.pictureURL, name: person.name))              // 下載好以前、下載不到時，寫縮寫，跟 .name 一樣
Avatar(.url(thing.pictureURL, name: thing.name), shape: .thing) // 東西的照片：下載好以前、下載不到時，是照片的符號
```

- 大小有五種，各照 iOS 的一個地方：`.row`（預設）、`.inline`（圖只說它是哪一種，見 ItemRow 規格的「開頭的圖」；列尾的人）、`.activity`（修改紀錄）、`.header`（詳情頁的開頭）、`.bar`（標題列上自己的照片，44，見 Settings 規格的「入口」）。
- 要登入才拿得到的圖，自己下載後用 `.image`。
- 旁邊已經有名字時，旁白略過頭像；單獨出現時要給 `label`：[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)「describe only the information the image itself conveys」。

不用錄「最長的字」：名字再長，也只寫 iOS 從名字取的縮寫。

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `names`、`people-list` | 在清單裡認出是哪個人、哪家公司 | 「聯絡人」的清單（`people-contacts`） | 整個元件；有人的列；形狀；人和公司的顏色；沒有照片時；圓裡的字；公司的符號；字級改變時，列裡的 | — |
| `people` | 看有幾個人參加，要知道是誰就打開名單 | 「聯絡人」的「列表」（`contacts-lists`）：名字、灰色的數字、箭頭，點了打開那一群人。數字後面不寫單位，旁白讀「6位聯絡人」 | `LabeledContent` | 「行事曆」裡一個行程的[「邀請對象」](https://support.apple.com/zh-tw/guide/iphone/iph82c5721ca/27/ios/27)（點了打開名單，那個畫面沒有看過） |
| `shapes` | 從圖案和顏色認出是哪一種東西 | 「設定」的清單（`settings-root`）和「聯絡人」的公司（`people-contacts`）：圓角方形裡一個符號 | 形狀；符號 | 提醒事項的「我的列表」（圓的。iOS 兩種都有；圓形我們留給人，跟「聯絡人」、「訊息」一樣）、App Store Connect、TestFlight（放的是那個 app 自己的圖） |
| `shapes` | 看得出這一件有照片，只是還沒來 | 「地圖」裡地點的照片（`loading-maps-place-4`） | 東西的照片還沒來、沒載到 | News（標題旁邊的圖一直是一塊灰，不說）、「聯絡人」（公司沒有照片時是建築物，說的是那是公司） |
| `sizes` | 打開一件東西的頁面，確定是這一件 | [App Store 裡一個 app 的頁面](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios) | 詳情頁開頭 | 「聯絡人」的卡片（人的照片） |
| `sizes` | 一件事有好幾個人，一眼看到有誰 | 「訊息」的[投票](https://support.apple.com/zh-tw/guide/iphone/iphde1787df4/ios)：選了那一項的人疊在列的最後 | 好幾個人 | 「聯絡人」的「列表」：寫幾個人，打開才看到是誰；「活動邀約」的主辦人：疊在一起，但不在列裡 |
| `sizes` | 看這一筆是誰改的 | [Pages 的「活動」](https://support.apple.com/zh-tw/guide/pages-iphone/tan985ba6c07/ios) | 修改紀錄的旁邊 | — |
| `sizes` | 從上往下掃，看每一列是哪一種 | 「檔案」的清單（`files-columns-standard`）：好幾列都是資料夾，前面就是同一個圖。那裡的圖比較大，用小的，是使用者：一列的排法 | 只說它是哪一種 | 「郵件」的信箱、「設定」（`settings-root`）、Safari 的書籤（`segments-safari-bookmarks`）：每一列的符號都不一樣，說的是打開哪一頁；「提醒事項」：不分種類 |

## 從 iOS 拿的

| 東西 | iOS 的來源 | 值 |
|---|---|---|
| 有人的列 | 「聯絡人」的清單，一行字和兩行字都一樣大；實測：avatar-row-size | 45 |
| 只說它是哪一種 | `List` 裡的 `Label`（使用者：一列的排法）；實測：avatar-inline-symbol、avatar-inline-left | 只有符號，沒有底色，不讓列變高，跟著字放大：寬21.7，離列的左邊21.3 |
| 列尾的人 | `List` 裡 `Label` 放符號的那一格：字離列的左邊 60，前面是列的邊 20，後面是圖到字的 16；實測：avatar-inline-text | 24，跟那一格一樣寬，字才會也離列的左邊60 |
| 好幾個人 | 「訊息」的投票，在 [App Store 的圖](https://apps.apple.com/tw/app/id1146560473)上量：頭像48點陣，下一個往右31，中間空4，第四個只露出9；模擬器量不到：模擬器不能傳 iMessage；測試：testFaceStandsOnTheFirstLine | 照比例：24 的頭像，下一個往右15.5，中間空2，第四個露出4.5。空的地方是挖掉的，看得到列的底色 |
| 修改紀錄的旁邊 | iPhone 上 [Pages 的「活動」](https://support.apple.com/zh-tw/guide/pages-iphone/tan985ba6c07/ios)的圖：螢幕寬628點陣是402，頭像56.3點陣；模擬器量不到：模擬器裡沒有 Pages | 36 |
| 詳情頁開頭 | App Store 裡一個 app 的頁面，在[使用手冊的圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)上量，誤差1；模擬器量不到：模擬器沒有 App Store | 118，圓角 32，不跟著字級放大 |
| 形狀 | 「聯絡人」：人是圓形，公司是圓角方形，東西跟著公司；實測：avatar-company-corner | 45 的圓角是 9，詳情頁開頭以外的大小照比例 |
| 人和公司的顏色 | 「聯絡人」和「訊息」：每個人都一樣，漸層上的白字，深色模式也一樣；實測：avatar-top、avatar-bottom | 從 `#A9C2E2` 到 `#747FB9`，系統沒有給名字 |
| 沒有照片時 | 縮寫交給系統（[`PersonNameComponents`](https://developer.apple.com/documentation/foundation/personnamecomponentsformatter) 的 `.abbreviated`），順序跟「聯絡人」一樣；超過兩個字時畫人的輪廓 | 「陳小明」是「陳」，Amy Chen 是「AC」，「小禾」整個寫出來 |
| 東西的照片還沒來、沒載到 | 「地圖」裡還沒來的照片：灰底，正中間是照片的符號（`loading-maps-place-4`）。建築物只給公司，跟「聯絡人」一樣 | 跟沒有分類的符號一樣：`tertiarySystemFill` 的底、`label` 的 `photo` |
| 圓裡的字 | 「聯絡人」：粗體，字角比一般的圓一點，那種字沒有公開，一般的比圓體接近；實測：avatar-letter、avatar-letters、avatar-short-name | 45 的圓裡，一個字用 24 的字（高 20.7），兩個字母用 21 的字（高 15.3），比 35 寬時縮小（「小禾」寬 32.7） |
| 符號 | 「聯絡人」的公司；實測：avatar-company-symbol | 實心：寫外框的名字，自己換；沒有實心的照原樣。45 裡最長的一邊是 27.7，其他大小照比例 |
| 沒有分類的符號、載入中的整列 | 系統的顏色：[`tertiarySystemFill`](https://developer.apple.com/documentation/uikit/uicolor/tertiarysystemfill) 的底、`label` 的符號；[`.placeholder`](https://developer.apple.com/documentation/swiftui/redactionreasons/placeholder) | 灰色，深淺照系統 |
| 字級改變時，列裡的 | 從 iOS 推導：`List` 裡 `Label` 的符號跟著字放大，但比字放大得少：字從 17 到 28、53，它從 22 到 28、42，實測：avatar-inline-symbol；「聯絡人」在最大的一級不放頭像，其他級沒有圖；畫面：`contacts-list-largest` | `@ScaledMetric`，照系統放大，最多放大到跟那個符號一樣的倍數：符號從21.7到42。東西的照片留著，還沒來時也留著，字才不會跳，跟「設定」裡列的照片一樣；測試：testLargestText。列裡的人在五級輔助使用字級都不畫：「聯絡人」另外四級沒有看過，跟字的排法一起換。只有 `PeoplePicker` 的列留著，而且每一級都是 45：iOS 選聯絡人的畫面在最大的一級也是（`peoplepicker-ios-chosen`） |
| 頭像到旁邊的字 | `Label` 放在 `List` 裡；實測：avatar-inline-text | 16，字離列的左邊 60 |
| 網路來的圖 | [`AsyncImage`](https://developer.apple.com/documentation/swiftui/asyncimage) | 出現時沒有動畫，照系統 |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 整個元件 | 圓形或圓角方形裡放照片、縮寫或符號，五種大小 | 沒有。只有 Apple 自己的 app 有 | 幫人認出是誰、是哪一件 | 從 iOS 推導：「聯絡人」的清單，形狀、大小、顏色、字都照它；實測：avatar-row-size、avatar-top、avatar-letter |
| 好幾個人 | 臉24，下一個往右15.5，中間空2，最後一個離列的右邊20，前一個35.5，底是清單的白色 | 沒有：「訊息」的投票有，臉20.4，下一個往右13.4，中間空1.7，離那一項的右邊12.3，前一個25.7，選了的那一項是橘色的底 | 臉跟列裡放符號的那一格一樣寬，站在列尾其他東西站的地方 | 從 iOS 推導：「訊息」的投票，照比例放進 iOS 的列；模擬器量不到：模擬器不能傳 iMessage；測試：testFaceStandsOnTheFirstLine；位置：跟「訊息」一樣，在那一項的最後面（[圖](https://apps.apple.com/tw/app/id1146560473)） |
| 公司的符號 | `building.2.fill`，45 裡高28.4、寬23.4，比正中間低2.5，離下緣6，左邊留11.5、右邊留10.1 | 沒有：「聯絡人」的那一個有10扇窗，公開的 SF Symbols 裡找不到，高28.7、寬24.3，左右各留10.3 | 看得出是公司，不是人 | 從 iOS 推導：「聯絡人」的公司，換成 SF Symbols 裡同樣是兩棟大樓的那一個；實測：avatar-company-symbol、avatar-company-low；位置：跟「聯絡人」一樣，離上緣10.7、離下緣6（`people-contacts`） |
| 東西的顏色 | 分類色的淡底，深色的實心符號 | 沒有。「聯絡人」只有人和公司，公司是藍底白色的實心符號 | 同一類東西到處都同一個顏色 | 使用者：分類色 |
