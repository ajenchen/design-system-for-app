# List

一列一列的內容都放在系統的 `List` 裡。層級：**原生**。邊距、分隔線、卡片、滑動動作、編輯模式都由 iOS 提供。

## 何時不用

- 要填資料 → `Form`（[Form](https://developer.apple.com/documentation/swiftui/form)「A container for grouping controls used for data entry」）。
- 每一筆以圖片為主 → `LazyVGrid` 加 `Photo`（[Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)「you need to display a large number of images — consider using a collection instead」）。

## 怎麼用

```swift
List {
    Section {
        ForEach(items) { item in
            NavigationLink(value: item) { ItemRow(…) }
                .swipeActions(edge: .leading) { Button("釘選", systemImage: "pin") { … } }   // 再按一次就還原
                .contextMenu { Button("釘選", systemImage: "pin") { … } }   // 下一頁也有
        }
    } header: {
        Text("可以借")
    } footer: {
        Text("一句補充說明。")
    }
}
.refreshable { await reload() }
```

| 要做的事 | 用什麼 | iOS 的來源 |
|---|---|---|
| 清單的樣子 | 不寫 `listStyle`，由 `List` 排：iOS 看清單在哪裡決定。寬螢幕有兩種樣子，都是 iOS 的，不要把一種改成另一種：第一欄的列直接放在底色上，沒有線；三欄的中間那一欄是白底，列和列之間有線 | [List](https://developer.apple.com/documentation/swiftui/list)「SwiftUI chooses a display style for a list based on the platform and the view type in which it appears」；第一欄：「設定」（`signin-settings`）；中間那一欄：[「郵件」](https://support.apple.com/guide/ipad/check-your-email-ipad99a3ef9e/ipados)的圖 |
| 很長、只有一種東西的清單 | `.listStyle(.plain)`，列一直到螢幕邊 | 「聯絡人」（`contacts-list`） |
| 分組 | `Section`，有標題和說明 | [Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)「the grouped style uses headers, footers, and additional space to separate groups of data」 |
| 重新整理 | `.refreshable`，不另外放按鈕 | [`refreshable`](https://developer.apple.com/documentation/swiftui/view/refreshable(action:))「the list enables a standard pull-to-refresh gesture」 |
| 滑動動作 | 刪除放右邊的最外面，寫法見 Menu 規格的「刪除」；切換的放左邊；同一個動作長按和看得到的地方也有，見 Menu 規格的「長按和滑動的動作」 | [`swipeActions`](https://developer.apple.com/documentation/swiftui/view/swipeactions(edge:allowsfullswipe:content:))「toggle a message as unread on a swipe from the leading edge, and actions to delete or flag messages on a trailing edge swipe」 |
| 選好幾列 | `List(selection:)` 加 `.toolbar { EditListButton() }`。選到的列的底色由 iOS 給，不指定 | [Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)「people must enter an edit mode before they can select table items」 |
| 選好的列不見了 | 不再算選好的：旁邊有一頁的由 `keepsRows` 拿掉，只有一欄的寫 `.onChange(of: items.map(\.id)) { chosen.formIntersection(items.map(\.id)) }`。搜尋、旁邊那一頁的刪除、還原和重做都會拿走列。不拿掉的話，標題會多算，底部的動作會改到看不到的東西 | `Set` 是 app 自己的，列不見了要自己拿掉：[`List`](https://developer.apple.com/documentation/swiftui/list)「To make members of a list selectable, provide a binding to a selection variable」；測試：testRowsThatGoAreNotChosen、testWhatIsRemovedAgainIsNotChosen |
| 旁邊開著一筆，又能選好幾筆 | 兩種用同一個 `List(selection: $rows.openOrChosenRows())`，寫法在下面。選完時 iOS 會把它清空，`RowSelection` 讓開著的那一筆留著，也再標出那一列。用鍵盤或觸控板一次選好幾列，就進入編輯，跟 Apple 用兩指滑過好幾列一樣（從 iOS 推導；測試：testSeveralRowsBeginChoosing。模擬器按著 ⌘ 點還是只打開一筆，接鍵盤的 iPad 還沒試過） | [兩指選取](https://developer.apple.com/documentation/uikit/selecting-multiple-items-with-a-two-finger-pan-gesture)「an app can automatically put the table view in edit mode, and the user doesn’t need to tap an Edit or Select button」；[`List`](https://developer.apple.com/documentation/swiftui/list)「creates a list that supports multiple selections」；留在開著的那一筆，測試：testOpenRowStaysWhenChoosingIsOver |
| 有的列不能選 | `.selectionDisabled(…)`，用 `Section` 的說明寫為什麼。iOS 不在那一列畫圓圈，也不留空位，照它的；選東西的 `SelectionList` 才留著圓圈 | 只有 iOS 的列，測試：testRowsThatIOSDoesNotChoose |
| 「編輯」和 ✓ | `EditListButton`：iOS 的 `EditButton`，按鈕排在旁邊的 iPhone Duo 上，兩個都留在上面 | [Adjusting bar behavior on iPhone Duo](https://developer.apple.com/documentation/technologyoverviews/adjusting-bar-behavior-on-iphone-duo)「keep both states in horizontal bars by setting the item’s axis behavior」 |
| 排序、刪除 | `ForEach` 加 `.onMove`、`.onDelete` | [EditMode](https://developer.apple.com/documentation/swiftui/editmode)「provides controls to delete or move list items while in edit mode」 |
| 編輯的時候，列尾的東西 | 不用寫：出現把手時，時間、標籤、按鈕全部讓位；箭頭由 iOS 畫，編輯時還留著 | [`showsReorderControl`](https://developer.apple.com/documentation/uikit/uitableviewcell/showsreordercontrol)「the reordering control temporarily replaces any accessory view」；箭頭，測試：testEditing |
| 列和列之間的線 | 不設定：`Label` 的列由 iOS 從字開始的地方畫起，不從圖；`ItemRow` 已經設成一樣 | 只有 iOS 的列（`layout-rows-ios`），測試：testLineBeginsAtTheText |
| 寬螢幕分成幾欄 | `NavigationSplitView` 加 `List(selection:)`，列用 `NavigationLink(value:)`。兩欄時一筆一筆的放第一欄，三欄時放中間，第一欄放它們的分類 | [NavigationSplitView](https://developer.apple.com/documentation/swiftui/navigationsplitview)「show a list of departments, the list of employees in the selected department, and the details」；[Split views](https://developer.apple.com/design/human-interface-guidelines/split-views)「persistently highlight the current selection in each pane that leads to the detail view」 |
| 旁邊那一頁換成另一筆 | 那一頁加 `.id(rows.open)`，它記著的東西才重新開始：上一筆的「還原歸還」不留在這一筆上 | [`id`](https://developer.apple.com/documentation/swiftui/view/id(_:))「When the proxy value specified by the `id` parameter changes, the identity of the view — for example, its state — is reset」；測試：testTakingBackStaysWithItsPage |
| 把打開的 iPhone Duo 摺起來 | 開著的那一頁留著，正在選取好幾筆時也是：有人在大螢幕點過一筆，iOS 摺起來一定停在那一頁，`preferredCompactColumn` 改成清單也沒用。選好的都在後面的清單：按返回時 iOS 會清空它，`RowSelection` 讓它留著。那一筆在選取時不見了，就自己回到清單，選好的也留著（從 iOS 推導；範例：`list-reports`） | [iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo)「Keep functionality and the state of elements the same between displays」；測試：testChosenPageStaysOnAFoldedPhone、testChoosingGoesOnOnAFoldedPhone、testEmptyPageLeavesWhatIsChosen |

`RowSelection` 記開著哪一筆、選了哪幾筆、窄的時候看哪一欄：

```swift
@State private var rows = RowSelection<Item.ID>()
@State private var group: Group? = .all                  // 三欄的，一開始就選好一組

NavigationSplitView(columnVisibility: $rows.visibility, preferredCompactColumn: $rows.column) {     // 兩欄的，括號裡不用寫
    List(groups, selection: $group) { … }
} content: {
    List(items, selection: $rows.openOrChosenRows()) { … }      // 不能選好幾筆的：$rows.openRow()
        .toolbar { EditListButton() }
        .environment(\.editMode, $rows.editMode)
} detail: {
    // 從全部找：搜尋和過濾只換清單
    if let item = allItems.first(where: { $0.id == rows.open }) { ItemPage(item).id(rows.open) } else { NoSelection("未選取器材") }
}
.keepsRows($rows, of: items.map(\.id), in: group)        // 清單現在的列；三欄的再給第一欄選的那一組，換組時列還沒到，先給空的
```

空的、載入中、失敗 → `ContentState`。一頁一頁載入 → `LoadMoreRow`。一個裝著另一個 → `DisclosureGroup`。

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 自己打開的那一筆算不算看過 | 還是未讀，點了才算：在 `$rows.openOrChosenRows(onTap:)` 裡改，不看開著的是哪一筆 | 沒有：「聯絡人」在寬螢幕也自己打開一筆，那裡沒有未讀 | 是 app 打開的，沒有人點過 | 從 iOS 推導：`wide-contacts-root`；測試：testOpenRowStaysWhenChoosingIsOver；位置：不放東西 |
