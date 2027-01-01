# NavigationBar

畫面上方的標題、返回和動作。層級：**原生**。用 `NavigationStack`、`NavigationSplitView` 和 `.toolbar`，不自己畫一條。

## 標題

| 畫面 | 寫法 |
|---|---|
| 分頁的第一層 | `.navigationTitle("器材")`，大標題，往下捲會自己縮小（[Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars)「Use a large title to help people stay oriented as they navigate and scroll」） |
| 打開的一份清單 | 一樣只寫名稱：iOS 照上一層用大標題（[automatic](https://developer.apple.com/documentation/swiftui/navigationbaritem/titledisplaymode/automatic)「Inherit the display mode from the previous navigation item」），跟「提醒事項」打開一個列表一樣（模擬器的畫面：`reminders-empty`） |
| iPad 三欄時，第二欄的清單 | `.navigationBarTitleDisplayMode(width == .regular && UIDevice.current.userInterfaceIdiom == .pad ? .inline : .automatic)`，一直是小標題，跟「聯絡人」一樣（模擬器的畫面：`wide-contacts-root`）。不寫的話 iOS 用大標題：剛打開時看不到，點過一筆就出現。第一欄 iOS 自己就用小的，不用寫；打開的 iPhone Duo 不改，「郵件」用大標題（[iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo)的圖） |
| 一層一層往下的資料夾和設定 | 再加 `.navigationBarTitleDisplayMode(.inline)`，跟「檔案」和「設定」一樣（模擬器的畫面：`files-folders`、`settings-about`） |
| 一件東西的頁面 | 也是 `.inline`，名字在內容的最前面，跟 App Store 裡一個 app 的頁面（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)）和「設定」的「一般」一樣（模擬器的畫面：`settings-general`；測試：testNameStandsOnce；模擬器量不到：模擬器沒有 App Store），見 `ItemHeader.spec.md` |
| 彈出的面板 | 也是 `.inline`，跟「行事曆」新增行程一樣（模擬器的畫面：`calendar-new`） |
| 挑東西的那一頁 | 也是 `.inline`，跟系統的 `Picker` 推進去的一頁一樣，標題跟返回鈕的中間差0（實測：selectionlist-title-middle）。`SelectionList`、`PeoplePicker` 自己設好，不用再加 |

- 標題說明「這裡是什麼」，不放 app 的名字，英文 15 個字母以內（[Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars)）。
- 副標題 `.navigationSubtitle(…)` 只放看內容時一直要知道的一件事，例如到期日（[navigationSubtitle](https://developer.apple.com/documentation/swiftui/view/navigationsubtitle(_:))「additional contextual information alongside the navigation title」）。
- 返回和關閉用系統的鈕，不改字、不換圖（[Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars)「Use the standard Back and Close buttons」）。

## 動作放哪裡

| 動作 | 寫法 |
|---|---|
| 取消：填過或選過的東西會不見 | `.cancellationAction` 裡放 `Button(role: .cancel) { … }`；表單面板用 `.sheetCancelButton(hasChanges:)`（[cancel](https://developer.apple.com/documentation/swiftui/buttonrole/cancel)） |
| 關閉：什麼都不會不見 | `.cancellationAction` 裡放 `Button(role: .close) { … }`（[close](https://developer.apple.com/documentation/swiftui/buttonrole/close)） |
| 確認、完成 | `ToolbarItem(placement: .confirmationAction)`，`role: .confirm`，符號 `checkmark`，填滿主色由系統給（模擬器的畫面：`calendar-new`）。標題列還有別的按鈕時，加 `.visibilityPriority(.high)`，最後才收進「更多」（[visibilityPriority](https://developer.apple.com/documentation/swiftui/toolbarcontent/visibilitypriority(_:))「items with a lower priority move into the overflow menu before items with a higher priority」；iPhone Duo 折起來打字時只有三顆的空間：`navigationbar-writing-actions-duo-folded`；鍵盤多一排「格式」時剩兩顆，它也在「更多」裡：`navigationbar-writing-format-duo-folded`） |
| 一件東西那一頁的主要動作（借用、報名） | 不放標題列。放在內容裡、圖的旁邊：`ItemHeader` 的 `actions`，用 `.buttonStyle(.borderedProminent)` 填滿主色，跟 App Store 的「取得」一樣（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)；測試：testStandsAsInTheAppStore） |
| 新增 | `Button("登記器材", systemImage: "plus")`，不填色，跟「行事曆」一樣（模擬器的畫面：`calendar-root`）。整頁最主要的事就是新增時，放底部工具列的最後面並填滿主色，跟「提醒事項」一樣（模擬器的畫面：`reminders-empty`）：前面放一個 `ToolbarSpacer(.flexible, placement: .bottomBar)`，單獨一顆 iOS 會排在正中間。兩種都由 `ToolbarItem` 排 |
| 相關的幾個（過濾條件和「更多」） | `MoreMenu` 寫在最後，過濾條件緊接在它前面，兩顆連成一塊玻璃；新增寫在它們前面，用 `ToolbarSpacer(.fixed)` 隔開。都是按鈕的用 `ToolbarItemGroup`（[Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars)「Group toolbar items logically by function and frequency of use」） |
| 按下去換成轉圈的按鈕 | 那個 `ToolbarItem` 加 `.staysWithSymbols()`，在 iPhone Duo 上才不會跳到別的地方。人的照片直接放 `Avatar(…, size: .bar)`，不加，也不包進 `Label`：iOS 只拿走裡面的圖，變成方的，還跑到中間（[Adjusting bar behavior on iPhone Duo](https://developer.apple.com/documentation/technologyoverviews/adjusting-bar-behavior-on-iphone-duo)「keep a sync item on the vertical axis while it shows a progress indicator」） |
| 其他，包括排序 | 收進「更多」，跟「檔案」一樣（模擬器的畫面：`files-menu`；[Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars)「Prioritize less important actions for inclusion in the More menu」） |

- 最多三組，中間用 `ToolbarSpacer(.fixed)` 分開；有字的自己一組（[Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars)「aim for a maximum of three」「Keep actions with text labels separate」）。
- 每一顆都同時給名稱和符號：`Button("過濾條件", systemImage: "line.3.horizontal.decrease")`；只有「編輯」這種沒有適合符號的只寫字。畫面只顯示符號，名稱給旁白、放大顯示和「更多」選單用。iPhone Duo 摺起來或打開橫拿時，動作直排在旁邊，只有字的那幾顆會留在上面（[Adjusting bar behavior on iPhone Duo](https://developer.apple.com/documentation/technologyoverviews/adjusting-bar-behavior-on-iphone-duo)）。
- 工具列也可以在底部，用 `.bottomBar`（[Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars)「A toolbar consists of one or more sets of controls arranged horizontally along the top or bottom edge of the view, grouped into logical sections」），跟「提醒事項」一樣（模擬器的畫面：`reminders-empty`）。

## 直接改，還是按「編輯」

一頁在講一件可以改的東西時，問一句：是不是常常改，一次只改一點？Apple 的 app 兩種都有（模擬器的畫面：`contacts-card-below`、`calendar-event`）。

| 這件東西 | 寫法 | Apple 的 app |
|---|---|---|
| 常常改，一次改一點：任務、筆記 | 沒有「編輯」。每一項在自己那一列改，字直接寫在原來的地方，邊寫邊存；鍵盤出現時，標題列有一顆 ✓ 把它收起來（`TextField.spec.md` 的「直接寫在頁面上」） | [「提醒事項」](https://support.apple.com/guide/iphone/add-details-iphec7a1de82/ios)「Tap Add Note, then add more information」；[File management](https://developer.apple.com/design/human-interface-guidelines/file-management)「In general, avoid making people take an explicit action to save their work」 |
| 多半只看，很少改、要改就整份一起改，或改錯很麻煩：一個人、約好的時間 | 標題列後面一顆 `Button("編輯")`，由 `ToolbarItem` 排，寫字、不用符號，打開跟新增同一張、已經填好的表單，有 × 和 ✓。文字下面不另外放「編輯說明」 | [Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars)「except for actions like edit that aren’t well-represented by symbols」；「聯絡人」和「行事曆」（模擬器的畫面：`contacts-card-below`、`contacts-edit`、`calendar-event`） |

有「編輯」的頁面，用選的那幾項還是可以直接在自己那一列換：「行事曆」的行程就可以換行事曆、提示和路程時間（模擬器的畫面：`calendar-event`）。不會有的是：常常要改的頁面，改一段字卻要先按「編輯」。

清單的「編輯」（排順序、刪除）：見 List 規格。

## 更多

```swift
.toolbar {
    ToolbarItem { ShareLink(item: url) }
    MoreMenu { MoreActions() }
}
```

- 一律用 `MoreMenu`，選取好幾筆時也是，不自己放一顆 `ellipsis` 的選單。iOS 27 起它就是系統的那一顆，放不下的按鈕也收在同一個選單裡（[iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo)「If your app has its own overflow menu, move those actions into the system menu so people find everything in one place. Reserve the ellipsis symbol for overflow, and give other menus a distinct symbol」）。

## 寬螢幕

- 清單加內容用 `NavigationSplitView`：寬的時候並排，窄的時候自動變成一層一層往下（[NavigationSplitView](https://developer.apple.com/documentation/swiftui/navigationsplitview)）。
- `List(selection:)` 讓選到的那一列一直標著（[Split views](https://developer.apple.com/design/human-interface-guidelines/split-views)「persistently highlight the current selection」）。
- 兩欄都看得到，又沒有打開任何一筆時，打開清單的第一筆，跟「聯絡人」一樣（模擬器的畫面：`wide-contacts-root`）。打開 app、把 iPhone Duo 展開都是。只有一欄時，先看清單（測試：testFirstRowIsOpenBesideTheList）：

```swift
@Environment(\.horizontalSizeClass) private var width

.onChange(of: width, initial: true) {
    if width == .regular, selection == nil { selection = items.first?.id }
}
```

- 換了一組，打開的那一筆不在裡面，或清單是空的，就沒有打開任何一筆。內容那一欄只有一句話，底色跟打開一筆時一樣：`NoSelection("未選取器材")`，跟「聯絡人」的「未選取聯絡人」一樣（模擬器的畫面：`wide-contacts-list-chosen`；測試：testAnotherGroupOpensNothing）。搜尋和過濾只換清單，打開的那一筆留著（模擬器的畫面：`wide-contacts-search`、`wide-contacts-search-nothing`）。
- 三欄的，一開始排清單和內容兩欄，第一欄由左上角的按鈕叫出來，選了以後收回去，跟「聯絡人」一樣（模擬器的畫面：`wide-contacts-root`、`wide-contacts-root-turned`、`wide-contacts-lists`、`wide-contacts-list-chosen`）。寫 `NavigationSplitView(columnVisibility: $visibility, …)`，`visibility` 一開始是 `.doubleColumn`，第一欄選了以後再設一次。不要寫 `.automatic`，它比 iOS 自己排的少一欄，打開的 iPhone Duo 看不到清單。
- 窄的時候先看哪一欄由 iOS 決定，不用寫（[NavigationSplitView](https://developer.apple.com/documentation/swiftui/navigationsplitview)「Typically SwiftUI automatically chooses the view to show on top of this single stack, based on the content of the split view’s columns」）。三欄時要先看中間那一欄，才給 `preferredCompactColumn`（同一頁「For custom navigation experiences, you can provide more information to help SwiftUI choose the right column」）。
- `List` 加了 `.safeAreaBar` 時左右留多遠：`Layout.spec.md` 的「左右邊距」

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `split` | 一邊看清單，一邊看其中一筆 | iPad 的「聯絡人」（`wide-contacts-root`、`wide-contacts-list-chosen`） | 沒有打開任何一筆的那一欄 | iPad 的「設定」（`signin-settings`）：一打開就有一頁 |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 沒有打開任何一筆的那一欄 | `NoSelection`：`ContentUnavailableView` 只有一句話，底色是 `Color(.systemGroupedBackground)` | 有：`ContentUnavailableView` 自己沒有底色，那一欄是白的 | 打開一筆時，整欄不會變色 | 從 iOS 推導：[`ContentUnavailableView`](https://developer.apple.com/documentation/swiftui/contentunavailableview)，底色照「聯絡人」的「未選取聯絡人」，是灰的，跟 iOS 有卡片的清單同一個；畫面：`wide-contacts-list-chosen`；測試：testAnotherGroupOpensNothing；位置：跟「聯絡人」一樣，在那一欄的中間，由 `ContentUnavailableView` 排（`wide-contacts-list-chosen`） |
| iOS 26 的「更多」 | `MoreMenu` 換成一顆 `Menu`，符號 `ellipsis` | 沒有。27 才有 `ToolbarOverflowMenu` | 舊版的動作也要收得起來 | Apple 規範：[Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars)「Create a More menu to include additional items」；實測：bar-more-width、bar-more-height |

不用錄「最長的字」：我們的字只有 `NoSelection` 的一句「未選取…」，是 app 自己寫的，不是人輸入的，跟「聯絡人」的「未選取聯絡人」一樣短（`wide-contacts-list-chosen`）。標題列的字是 iOS 排的。

## 無障礙

- 名稱寫它管什麼（「過濾條件」），不寫圖案（「三條線」）（[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)「provide more descriptive labels that convey your app’s functionality」）。
- 有開關狀態的用 `Toggle`，例如喜好項目，旁白才會讀出開或關（[Toggles](https://developer.apple.com/design/human-interface-guidelines/toggles)「Outside of a list, use a button that behaves like a toggle, not a switch」）。

## 參考

- Apple：[Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars)、[Split views](https://developer.apple.com/design/human-interface-guidelines/split-views)、[ToolbarOverflowMenu](https://developer.apple.com/documentation/swiftui/toolbaroverflowmenu)
