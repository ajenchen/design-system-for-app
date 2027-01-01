# Tag

短的唯讀標籤，用來分類或顯示狀態。層級：**自製**。iOS 的 [`.badge`](https://developer.apple.com/documentation/swiftui/view/badge(_:)) 不能上色，也只能放在列尾、分頁、工具列的按鈕和選單。

## 什麼時候不用

- 可以按的東西 → [`Button`](https://developer.apple.com/design/human-interface-guidelines/buttons)。
- 數量 → [`.badge`](https://developer.apple.com/documentation/swiftui/view/badge(_:))。
- 一件東西的主題，可以有好幾個 → `ItemRow` 的 `details`，只寫字。「提醒事項」的 #標籤 也只有字，沒有底（[圖](https://support.apple.com/zh-tw/guide/iphone/iph474a6685c/ios)）。`Tag` 一列最多一個，寫的是狀態。狀態和優先順序都要看得到時，兩樣都寫進 `ItemRow` 的 `details`，不放標籤：狀態照 [App Store Connect](https://apps.apple.com/tw/app/id1234793120)，有顏色的小符號加灰字，後面接優先順序的驚嘆號（使用者：一列的排法，原話在 ItemRow 規格；`list-reports`）。
- 搜尋欄裡可以拿掉的條件 → [`.searchable(text:tokens:)`](https://developer.apple.com/documentation/swiftui/view/searchable(text:tokens:ispresented:placement:prompt:token:))。

## 怎麼用

```swift
Tag("借出中", hue: .blue)
Tag("急件", systemImage: "exclamationmark", hue: .red)
Tag("草稿")                                              // 沒有分類色
Tag("中", systemImage: "exclamationmark", hue: .green, label: "優先順序中")  // 旁白讀 label
```

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `status`、`hues`、`longest` | 在清單裡看每一件現在怎麼樣 | [App Store Connect 的版本清單](https://apps.apple.com/tw/app/id1234793120) | 標籤的樣子和位置；整個元件；留白；圓角；字；圖示 | Apple Invites、Schoolwork、搜尋欄裡的條件（用來搜尋） |
| `neutral` | 看出哪一件還沒開始、已經結束 | TestFlight 的「Previously Tested」那一組，「[Tester Removed](https://apps.apple.com/tw/app/id899247664)」、[Schoolwork 的「Not Started」](https://apps.apple.com/tw/app/id1355112526) | 標籤的樣子和位置；沒有分類色時的底 | — |

## 從 iOS 拿的

| 東西 | iOS 的來源 | 值 |
|---|---|---|
| 留白 | 搜尋欄裡的條件；使用者：標籤的樣子和位置；實測：tag-width、tag-height、tag-left、tag-top | 字放大時不變 |
| 圓角 | 搜尋欄裡的條件；使用者：標籤的樣子和位置；實測：tag-corner | 4，字放大時不變 |
| 字 | 搜尋欄裡的條件；使用者：標籤的樣子和位置；實測：tag-width、tag-height | `body`，不指定就是它 |
| 圖示 | 搜尋欄裡的條件；[`UISearchToken`](https://developer.apple.com/documentation/uikit/uisearchtoken)「A search token should always have text and may also have an icon」；實測：tag-symbol-width、tag-symbol-height | 可以有，在字的前面，`imageScale(.small)`，中間是一個空格，不跟著字級放大 |
| 沒有分類色時的底 | 系統的底色照大小選，標籤跟開關差不多大：[`secondarySystemFill`](https://developer.apple.com/documentation/uikit/uicolor/secondarysystemfill)「Use this color to fill medium-size shapes, such as the background of a switch」 | `secondarySystemFill`，字是 `label` |
| 字太長、字很大 | Apple 的規則：[字放大時盡量不截斷](https://developer.apple.com/design/human-interface-guidelines/typography) | 換行，不截斷 |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 整個元件 | 圓角方形的底加文字 | 沒有 | `.badge` 不能上色，也不能放在標題下面 | 從 iOS 推導：樣子是搜尋欄裡的條件，`.searchable(text:tokens:)`；實測：tag-width、tag-height、tag-corner；位置：跟 `.badge` 一樣，在列尾（`badge-rows`） |
| 標籤的樣子和位置 | 有底色的字，在名稱那一行的最後 | 有：App Store Connect 在名稱下面放一個有顏色的圓形符號和灰色的字，沒有底 | 使用者 2026-12-31 看過 App Store Connect 的做法以後決定的，元件和產品都是。1 是我們的樣子，問：「標籤維持 1，可以嗎？」，答：「照你建議」 | 使用者：標籤的樣子和位置 |
| 分類的顏色 | `Hue` 的淡底和深字 | 有：系統的十二個顏色 | 同一類在每個地方都同一個顏色 | 使用者：分類色 |

## 無障礙

- 一定要有文字，[不能只靠顏色](https://developer.apple.com/design/human-interface-guidelines/color)。
- 只聽到「中」不知道在說什麼時，給 `label`：[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)「Provide alternative labels for all key interface elements」。
