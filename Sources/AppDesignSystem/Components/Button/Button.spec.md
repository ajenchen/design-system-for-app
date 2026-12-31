# Button

按下去做一件事。層級：**原生**。樣式、大小、間距和按下的樣子都用系統的 `Button`；元件庫只多一個「處理中」的寫法，因為 SwiftUI 沒有。

## 用哪一種

| 位置 | 主要動作 | 其他動作 | 依據 |
|---|---|---|---|
| 內容裡 | `.borderedProminent` | `.bordered`，再次要的只有文字：`.touchTarget()`，就是 `.borderless` 加上夠大的範圍，見 Layout 規格的「無障礙」 | Buttons：「use a button that has a prominent visual style for the most likely action in a view」 |
| 一件東西那一頁，例如報名 | `.borderedProminent`，在圖的旁邊，跟圖的下緣切齊：`ItemHeader` 的 `actions:` | 工具列 | App Store 裡一個 app 的頁面（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)）；測試：testStandsAsInTheAppStore |
| 清單自己一列 | 不用樣式，文字是主色 | 同左 | 模擬器的畫面：`contacts-delete`、`contacts-card` |
| 浮在內容上 | `.glassProminent` | `.glass` | Materials：「Don’t use Liquid Glass in the content layer」 |

標題列和底部工具列的按鈕，見 `NavigationBar.spec.md`。

| 情況 | 寫法 | 依據 |
|---|---|---|
| 一個畫面幾顆實心的 | 一到兩顆 | Buttons：「Keep the number of prominent buttons to one or two per view」 |
| 並排的按鈕 | 一樣大，用樣式分輕重 | Buttons：「Use style — not size — to visually distinguish the preferred choice among multiple options」 |
| 不需要一直看得到的動作 | 收進「更多」，見 `Menu.spec.md` | Pull-down buttons：「Consider using a More pull-down button to present items that don’t need prominent positions in the main interface.」 |
| 刪除 | `role: .destructive`，自己一列，紅色由系統給 | Buttons：「a destructive button uses the system red color」；模擬器的畫面：`contacts-delete`、`calendar-event` |
| 只有圖示 | `.labelStyle(.iconOnly)`、`.buttonBorderShape(.circle)`、`.controlSize(.large)`，圓形才有 44。名稱照寫，旁白會讀 | Buttons：「a button needs a hit region of at least 44x44 pt」；VoiceOver：「Provide alternative labels for all key interface elements」 |
| 不在清單裡的開和關 | `Toggle` 加 `.toggleStyle(.button)`；清單的列用開關，見 `Toggle.spec.md` | Toggles：「Outside of a list, use a button that behaves like a toggle, not a switch.」 |
| 不能按：還不行，或這個人沒有權限 | 留在原來的地方變灰：`.disabled(true)`，下面寫原因；只有長按選單不列。沒有權限的人該不該知道有這件事，Apple 沒有寫，先問決定權限的人 | Feedback：「Show people when a command can’t be carried out and help them understand why」；Menus：「Show people when a menu item is unavailable」；Context menus：「Hide unavailable menu items, don’t dim them」 |
| 同一頁有好幾顆「借用」 | `.accessibilityLabel("借用三腳架")` | VoiceOver：「you should provide more descriptive labels that convey your app’s functionality」 |

## 處理中

```swift
Button(isSending ? "送出中⋯" : "送出", isWorking: isSending) { send() }
    .buttonStyle(.borderedProminent)
    .disabled(isSending)   // 不加的話，再按會再送一次
```

文字也換成「動詞中⋯」，Buttons：「the label “Checkout” could change to “Checking out…” while the activity indicator is visible」。

標題列和工具列裡，整顆按鈕換成 iOS 的 `ProgressView()`：Progress indicators：「Prefer an activity indicator (spinner) to communicate the status of a background operation or when space is constrained.」

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 處理中的按鈕 | 轉圈加文字 | 沒有：UIKit 的按鈕有 `showsActivityIndicator`，SwiftUI 的沒有 | 照 UIKit 那一個做：轉圈放在文字旁，蓋掉圖示 | Apple 規範：[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)「the system displays the activity indicator next to the original or alternative label, hiding the button image」；實測：button-working-small、button-working-regular、button-working-large |
| 轉圈的顏色 | 跟文字一樣 | 有：`ProgressView` 是灰色 | 灰色在主色的底上看不見 | iOS 壞掉：iosfaults-spinner-in-button |
| 清單裡有底色、有圖示的按鈕 | 加 `.labelStyle(.titleAndIcon)` | 有：清單的 `Label`，圖示是主色，佔一整欄 | 實心的看不見圖示；最大字級時，轉圈旁邊的字被切掉 | iOS 壞掉：iosfaults-filled-button、iosfaults-small-button |
| 清單裡有圖示、會停用的按鈕和選單 | 加 `.labelStyle(.fadesWhenDisabled)`，圖示和字都變淡 | 有：停用時字變黑，圖示還是主色；`.titleAndIcon` 會變淡，但是不留圖示那一欄 | 看起來還能按；上下兩列的字要對齊 | iOS 壞掉：iosfaults-menu-disabled；實測：disabled-words |

## 參考

- Apple：[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)、[Materials](https://developer.apple.com/design/human-interface-guidelines/materials)、[Pull-down buttons](https://developer.apple.com/design/human-interface-guidelines/pull-down-buttons)、[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)、[Toggles](https://developer.apple.com/design/human-interface-guidelines/toggles)、[Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback)、[Progress indicators](https://developer.apple.com/design/human-interface-guidelines/progress-indicators)、[`showsActivityIndicator`](https://developer.apple.com/documentation/uikit/uibutton/configuration-swift.struct/showsactivityindicator)
