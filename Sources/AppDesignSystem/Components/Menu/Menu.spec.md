# Menu

把次要動作，或很快就選好的設定，收在一個按鈕或一列後面。層級：**原生**：`Menu`、`Picker`、`.contextMenu`、`.swipeActions`。

## 用哪一種

| 情況 | 用 | 依據 |
|---|---|---|
| 這個畫面的次要動作 | `MoreMenu`，右上角（`NavigationBar.spec.md` 的「更多」） | Pull-down buttons：「Consider using a More pull-down button to present items that don’t need prominent positions in the main interface」 |
| 這一頁怎麼排 | 在「更多」裡，見「排序」 | Pull-down buttons：「A Sort button could use a menu to let people select an attribute on which to sort」 |
| 選一個值留在表單裡 | `Picker`，不用 `Menu` | Pull-down buttons：「mutually exclusive choices that aren’t commands」 |
| 一列的動作 | `.contextMenu`，長按 | Context menus：「A context menu provides access to functionality that’s directly related to an item, without cluttering the interface」 |
| 一列最常用的動作 | `.swipeActions`，哪一邊放什麼見 `List.spec.md` | 模擬器的畫面：`messages-swipe-right` |
| 主要動作 | 直接放按鈕 | Pull-down buttons：「A view’s primary actions need to be easily discoverable, so you don’t want to hide them in a pull-down button」 |
| 只有一兩個動作 | 直接放按鈕，標題列也是，不為了它們放「更多」。每一列後面的「⋯」見 Comment 規格 | Pull-down buttons：「listing a minimum of three items can help the interaction feel worthwhile. If you need to list only one or two items, consider using alternative components to present them, such as buttons」；[Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars)「Try to include all actions in the toolbar if possible, and only add this menu if you really need it」 |
| 選項多到要捲 | 見 `SelectionList.spec.md` | Pull-down buttons：「listing too many items in a pull-down button’s menu can slow people down」 |

## 怎麼用

```swift
MoreMenu {
    Section {
        Button("編輯", systemImage: "pencil") { … }
        Menu("搬移到", systemImage: "folder") { … }
    }
    Section {
        Button("刪除", systemImage: "trash", role: .destructive) { asks = true }
    }
}
```

| 要決定的事 | 規則 | 依據 |
|---|---|---|
| 長按和滑動的動作 | 滑得到的，`.onDelete` 給的也算，長按那一列都要有；看得到的地方也要有：下一頁、「更多」或「編輯」 | Context menus：「Support context menus consistently throughout your app」「Always make context menu items available in the main interface, too」；字級最大時滑不出來，見「不是 iOS 給的」 |
| 有滑動又有長按 | 滑動的動作放在長按選單最前面，會刪除東西的除外，照下一列 | Adopting Liquid Glass：「make sure the actions you surface at the top of your contextual menu match the swipe actions you provide for the same item」 |
| 順序 | 最常用的在最上面；會刪除東西的自己一組，放最後 | Menus：「Prefer listing important or frequently used menu items first」；Context menus：「list them at the end of the menu and identify them as destructive」 |
| 分組 | 用 `Section`，最多三組左右 | Context menus：「In general, you don’t want more than about three groups in a context menu」 |
| 圖示 | 同一組要嘛都有，要嘛都沒有 | Menus：「provide icons for all menu items in a group, or none of them」 |
| 名稱 | 動詞；選好後還要再填資料的，後面加「⋯」 | Menus：「label a menu item that initiates an action using a verb or verb phrase」；Menus：「Append an ellipsis to a menu item’s label when the action requires more information before it can complete」 |
| 選單裡的選單 | 最多一層，五項左右 | Menus：「it’s generally best to restrict them to a single level. Also, if a submenu contains more than about five items, consider creating a new menu」 |

## 排序

放在「更多」裡，自己一組，跟「檔案」一樣（模擬器的畫面：`files-menu`）：每一種排法一項，選到的打勾，下面寫「升冪排序」或「降冪排序」；再點同一項就反過來。

```swift
MoreMenu {
    Section { … }
    Section {
        ForEach(Order.allCases) { one in
            Toggle(isOn: Binding { order == one } set: { _ in choose(one) }) {
                Text(one.name)
                if order == one { Text(isAscending ? "升冪排序" : "降冪排序") }
            }
        }
    }
}
```

## 刪除

見 `Alert.spec.md`。

```swift
// 從「更多」用 .alert。
List { … }
    .toolbar { MoreMenu { … Button("刪除", …, role: .destructive) { asks = true } } }
    .alert("要刪除投影機的預約嗎？", isPresented: $asks) { … }

// 從一列：記住是哪一筆，確認框加在那一列上，不加在整份清單。
ItemRow(item.name)
    .contextMenu { Button("刪除", systemImage: "trash", role: .destructive) { deleting = item } }
    .swipeActions { Button("刪除", systemImage: "trash") { deleting = item }.tint(.red) }   // 沒有 role，確認框才會出現
    .confirmationDialog("要刪除\(item.name)嗎？", isPresented: isDeleting(item), titleVisibility: .visible) { … }
```

能還原的直接刪；救不回來的也可以放在滑動裡，但是要先問，因為滑到底就是按下第一個動作。swipeActions：「actions to delete or flag messages on a trailing edge swipe」；swipeActions：「By default, the user can perform the first action for a given swipe direction with a full swipe.」

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 會先問的滑動刪除 | 一般的按鈕，加系統的紅色 `.tint(.red)` | 有：`role: .destructive`，紅色由它給 | 掛在那一列的確認框不出現；改掛整份清單，就指著清單最上面。使用者 2027-01-02：「保留我們的，但只有「刪了不能復原」的刪除才先問，能復原的直接刪」 | iOS 壞掉：iosfaults-swipe-question、iosfaults-swipe-question-list |
| 字級最大時往左滑 | 不改；同樣的動作別的地方都有，見「長按和滑動的動作」 | 有：`swipeActions` | 最後一顆按鈕不出現，只有一顆就一顆都沒有 | iOS 壞掉：iosfaults-swipe-largest |

## 參考

- Apple：[Pull-down buttons](https://developer.apple.com/design/human-interface-guidelines/pull-down-buttons)、[Context menus](https://developer.apple.com/design/human-interface-guidelines/context-menus)、[Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)、[Menus](https://developer.apple.com/design/human-interface-guidelines/menus)、[swipeActions](https://developer.apple.com/documentation/swiftui/view/swipeactions(edge:allowsfullswipe:content:))
