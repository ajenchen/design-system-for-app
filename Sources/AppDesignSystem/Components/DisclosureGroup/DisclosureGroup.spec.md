# DisclosureGroup

按一下就把一組內容打開或收起來。層級：**原生**，系統的 [`DisclosureGroup`](https://developer.apple.com/documentation/swiftui/disclosuregroup)；側欄裡用 `Section(isExpanded:)`。

## 何時用

- 一個裝著另一個的東西：資料夾和檔案、地點和裡面的器材（[Disclosure controls](https://developer.apple.com/design/human-interface-guidelines/disclosure-controls)「progressively reveal hierarchy when navigating a folder structure in list view」）。

## 怎麼用

```swift
List(places) { place in
    DisclosureGroup {
        ForEach(place.equipment) { ItemRow($0.name) }
    } label: {
        LabeledContent(place.name, value: place.equipment.count, format: .number)
    }
}
```

| 在哪裡 | 用什麼 | iOS 的來源 |
|---|---|---|
| 清單，不知道有幾層 | `List(folders, children: \.folders)` | [List](https://developer.apple.com/documentation/swiftui/list)「create a hierarchical list of arbitrary depth by providing tree-structured data」 |
| 寬螢幕的第一欄，也就是側欄 | `Section("取件地點", isExpanded: $showsPlaces) { … }`。別的地方沒有箭頭，收起來就打不開 | [Section](https://developer.apple.com/documentation/swiftui/section)「A collapsible section in a List that uses the sidebar style shows a disclosure indicator」 |

- 標題說得出裡面是什麼，不寫「更多」「其他」（[Disclosure controls](https://developer.apple.com/design/human-interface-guidelines/disclosure-controls)「Make sure your labels indicate what is disclosed or hidden」）。
- 先收著；常用的放在外面，一直看得到（[Disclosure controls](https://developer.apple.com/design/human-interface-guidelines/disclosure-controls)「Use a disclosure control to hide details until they’re relevant」）。
- 下次打開同一頁時維持原樣：一組的用 `@AppStorage`；好幾組的是 `Set`，它放不進去，由 app 自己存（[Launching](https://developer.apple.com/design/human-interface-guidelines/launching)「Restore the previous state when your app restarts」）。

## 不是 iOS 給的

全部是 iOS 給的。
