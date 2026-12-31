# SegmentedControl

在同一個畫面裡，切換二到五個關係很近的內容。層級：**原生**：`Picker` 加 `.pickerStyle(.segmented)`。

## 何時用

- 關係很近的幾頁：同一件器材的資料、預約、紀錄（[Segmented controls](https://developer.apple.com/design/human-interface-guidelines/segmented-controls)「switch between closely related subviews」）。
- 幾個短選項，選了下面就跟著變：一次只看一種狀態、怎麼取件（同上，「closely related choices that affect an object, state, or view」）。

## 何時不用

| 情況 | 改用 |
|---|---|
| 換到 app 的另一個區域 | TabBar（同上，iOS 那一段） |
| 超過五個 | `Picker("地點", selection: $place)`，系統的選單，會顯示目前選擇（[segmented](https://developer.apple.com/documentation/swiftui/pickerstyle/segmented)） |

## 怎麼用

放在哪裡，看它換掉什麼：

| 換掉 | 放在哪裡 | 樣子 | Apple 這樣做的地方 |
|---|---|---|---|
| 整頁，這一頁有標題 | 標題下面，往下捲也留著：`.segmentedBar` | 灰底，選到的是白的 | 「照片」的搜尋：標題下面是照片、選集，那裡是玻璃的（模擬器的畫面：`recent-search-photos-found`）；「提醒事項」的搜尋：灰底的一排，下面才是清單（模擬器的畫面：`recent-search-reminders-found`）。實測：segmentedcontrol-to-edge、segmentedcontrol-to-list、segmentedcontrol-to-side |
| 整頁，兩三個短名稱已經說明這是哪一頁，不用標題 | 標題的位置：`ToolbarItem(placement: .principal)` | 玻璃，iOS 自己換 | 「行事曆」的新增行程和收件匣（模擬器的畫面：`calendar-new-largest`、`segments-calendar-inbox`） |
| 只有下面那一塊，例如圖表看幾天 | 那一塊的上面，跟著內容捲走：`.pickerStyle(.segmented)`，由 `Section` 排 | 灰底，選到的是白的 | 「健康」的步數（模擬器的畫面：`segments-health-steps`、`segments-health-steps-scrolled`）。實測：segmentedcontrol-in-row-side |

```swift
// 有標題
List { … }
    .segmentedBar {
        Picker("內容", selection: $page) {
            ForEach(Page.allCases) { Text($0.title).tag($0) }
        }
    }

// 沒有標題
Form { … }
    .toolbar {
        ToolbarItem(placement: .principal) {
            Picker("要做什麼", selection: $kind) { … }.pickerStyle(.segmented)
        }
    }
```

`segmentedBar` 裡是 `.pickerStyle(.segmented)`，iOS 27 起是 `.pickerStyle(.tabs)`：樣子一樣，旁白會讀成分頁（[tabs](https://developer.apple.com/documentation/swiftui/pickerstyle/tabs)）。左右跟清單對齊，並處理到下面內容的距離。表單裡的一列直接用 `.pickerStyle(.segmented)`。

標題下面的不加玻璃，後面的底色和那條線是 iOS 自己畫的：字不在玻璃上時，iOS 墊得比較不透明（[Scroll views](https://developer.apple.com/design/human-interface-guidelines/scroll-views)「This style provides a more opaque visual separation for top toolbars that contain a large number of controls, text that appears outside of Liquid Glass controls, and pinned table headers.」）。

- 換了一頁或一種狀態，從最上面看起，不停在上一頁捲到的地方：幾頁寫在同一個 `List` 裡時加 `.id(page)`，放在 `.segmentedBar` 前面（測試：testAnotherPageBeginsAtItsTop）。
- 名稱只寫名詞，長短接近。全部用文字或全部用圖示，不混用（[Segmented controls](https://developer.apple.com/design/human-interface-guidelines/segmented-controls)）。

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 到清單的距離 | 見 Layout 規格的「卡片上面留多少」；左右跟清單對齊 | 有：大標題時是 0，那一排會貼住卡片 | 跟卡片到卡片一樣遠，標題變小時清單也不會跳 | 使用者：固定的一排離卡片的距離；實測：segmentedcontrol-to-list、segmentedcontrol-to-list-inline、segmentedcontrol-to-edge、segmentedcontrol-scrolled-to-edge、segmentedcontrol-to-side |

## 無障礙

- `Picker` 的名稱看不到，還是要寫；別的樣子會寫出來時，用 `.labelsHidden()` 藏起來（[labelsHidden](https://developer.apple.com/documentation/swiftui/view/labelshidden())「Always provide a label for controls, even when you hide the label, because SwiftUI uses labels for other purposes, including accessibility」）。

## 參考

- Apple：[Segmented controls](https://developer.apple.com/design/human-interface-guidelines/segmented-controls)（iPhone 最多大約五格）、[segmented](https://developer.apple.com/documentation/swiftui/pickerstyle/segmented)（超過五個改用選單）
