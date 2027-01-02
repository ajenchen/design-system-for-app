# FilterBar

每天用的過濾條件，點一下就生效。照 iPhone 的 App Store Connect 看評論時，標題下面的那一排做（[App Store 的第5張圖](https://apps.apple.com/us/app/id1234793120)）：它做的是同一件事，好幾個條件各自開關，過濾下面的清單，底色也跟我們的頁面一樣。層級：**原生加固定組法**：系統的 `Toggle` 和 `Menu`，放進系統的 `safeAreaBar`。

## 何時用

- 同一份清單每天都用同樣幾個條件找東西：「可借用」「地點」。[Searching](https://developer.apple.com/design/human-interface-guidelines/searching)「people appreciate the ability to scope a search or filter the results」

## 何時不用

| 情況 | 用 | 依據 |
|---|---|---|
| 只有一個條件 | 標題列一顆會維持按下的 `Toggle` | [Toggles](https://developer.apple.com/design/human-interface-guidelines/toggles)「the Phone app uses a toggle on the filter button to let users filter their recent calls」 |
| 偶爾才過濾 | 標題列的 `FilterButton` 打開 FilterEditor | 「照片」把條件收在標題列的一顆按鈕裡：`photos-menu` |
| 換一種看法，一次只能一個 | SegmentedControl | Apple 規範：[Segmented controls](https://developer.apple.com/design/human-interface-guidelines/segmented-controls) |

## 怎麼用

```swift
List(found) { … }
    .contentState(found.isEmpty ? .empty("沒有符合的器材", systemImage: "line.3.horizontal.decrease") : .ready) {
        Button("移除過濾條件") { … }
    }
    .filterBar {
        FilterButton(isOn: filter.activeCount(in: others) > 0) { showsOthers = true }
        Toggle("可借用", isOn: $isAvailable)
        FilterMenu("地點", value: place?.name) {
            Picker("地點", selection: $place) {
                Text("任何").tag(Place?.none)
                ForEach(places) { Text($0.name).tag(Optional($0)) }
            }
        }
    }
```


## 規則

| 項目 | 規則 | 依據 |
|---|---|---|
| 每一個 | 只寫字，不放圖示 | App Store Connect 的「Territories」（[App Store 的第5張圖](https://apps.apple.com/us/app/id1234793120)）；[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)「Consider using text when a short label communicates more clearly than an icon.」 |
| 關著 | 灰底黑字：`.borderedProminent` 換底和字的顏色，見下面「關著的底」和「關著的字」 | 同一張圖；測試：testFilterMenuSaysWhatIsChosen |
| 開著 | 填滿主色，字是白的，iOS 的 `.borderedProminent` | App Store Connect 的圖上沒有開著的，所以照「提醒事項」的[標籤](https://support.apple.com/zh-tw/guide/iphone/iph474a6685c/ios)：也是清單上面的一排，點一下就過濾，能選好幾個，沒選的一樣是灰底黑字；圓角是現在的 iOS 的：實測：filterbar-corner |
| 點了開選單的 | 字的後面有小一點的向下箭頭，跟字寫在同一個 `Text` 裡。選了以後，欄位名換成選到的值。能選好幾個的，裡面的 `Toggle` 加 `.menuActionDismissBehavior(.disabled)`，選完才關 | App Store Connect 的「Territories」（[App Store 的第5張圖](https://apps.apple.com/us/app/id1234793120)），由 `Text` 排；測試：testFilterMenuSaysWhatIsChosen、testFilterMenuStaysOpenForSeveralChoices |
| 打開其他條件的按鈕 | 第一顆，圓的，只有三條線，跟旁邊的一樣高（測試：testFiltersAreAsHighAsEachOther） | App Store Connect 的第一顆（[App Store 的第5張圖](https://apps.apple.com/us/app/id1234793120)）；[Toggles](https://developer.apple.com/design/human-interface-guidelines/toggles)「use an interface icon that communicates its purpose」 |
| 開著好幾個 | 每一個都要符合 | 「照片」：[You can apply multiple filters at the same time](https://support.apple.com/guide/iphone/sort-and-filter-the-photo-library-iph2e66e2f2c/ios) |
| 放不下 | 往旁邊捲。iPhone Duo 摺起來時，停在時間和按鈕那一欄前面，不排到它底下（測試：testFiltersEndBeforeTheClock），最後一個也捲得出來（測試：testLastFilterCanBeReached） | [Scroll views](https://developer.apple.com/design/human-interface-guidelines/scroll-views)「displaying partial content at the edge of a view indicates that there’s more content in that direction」；測試：testFiltersStayWhileTheListScrolls |

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `scrolled`、`editor` | 在同一份清單上，看得到能用哪幾個條件過濾，要更多就點第一顆 | [App Store Connect 的評論](https://apps.apple.com/us/app/id1234793120) | 整排；關著的字 | 「郵件」的類別（一次只有一種）、Numbers 搜尋圖片的那一排、「地圖」的轉乘 |
| `on`、`longest` | 點一下就用一個條件過濾，可以好幾個一起，看得到哪幾個開著 | 提醒事項的[標籤](https://support.apple.com/zh-tw/guide/iphone/iph474a6685c/ios) | `.borderedProminent` | App Store Connect 的評論（圖上沒有開著的） |
| `menu` | 從幾個值裡選一個來過濾 | 「照片」的過濾選單（`photos-filters`） | `Menu`；`Picker` | App Store Connect 的評論（箭頭從那裡來，但圖上沒有打開） |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 整排 | 固定在標題下面，內容從底下捲過。每一個34高，之間8，由 `HStack` 排 | 沒有：App Store Connect 有這一排，沒有公開 | 一直看得到現在過濾了什麼，點一下就能改 | 從 iOS 推導：App Store Connect 的那一排（[App Store 的第5張圖](https://apps.apple.com/us/app/id1234793120)），圖上量到高34、相隔8、離螢幕邊15到16；[`safeAreaBar`](https://developer.apple.com/documentation/swiftui/view/safeareabar(edge:alignment:spacing:content:)) 是系統放這種橫列的地方；測試：testFiltersStayWhileTheListScrolls；模擬器量不到：沒有 App Store Connect，量自 Apple 的圖，誤差1；位置：跟 App Store Connect 一樣，在標題下面、清單上面自己一排（[App Store 的第5張圖](https://apps.apple.com/us/app/id1234793120)） |
| 關著的底 | `.borderedProminent` 染成 iOS 的填色 `secondarySystemFill`，在一般的頁面上跟 `.bordered` 的灰一樣 | 有：`.bordered`。在 iPhone Duo 打開時的第一欄，它淺色時是白的，跟那一欄一樣，深色時比那一欄暗，我們的比較亮；換成它也等於換一顆選單，開著的選了第一個就關掉（測試：testFilterMenuStaysOpenForSeveralChoices） | 沒有底就看不出能點 | 從 iOS 推導：App Store Connect 的那一排（[App Store 的第5張圖](https://apps.apple.com/us/app/id1234793120)）關著的有灰底；實測：filterbar-off-ground、filterbar-off-ground-dark；測試：testFilterThatIsOffHasAGround；位置：不放東西 |
| 關著的字 | 黑的 | 有：`.bordered` 的字是主色 | 一排裡只有開著的是主色，一眼看得出現在用哪幾個 | 從 iOS 推導：App Store Connect 的那一排（[App Store 的第5張圖](https://apps.apple.com/us/app/id1234793120)）是灰底黑字，「提醒事項」沒選的[標籤](https://support.apple.com/zh-tw/guide/iphone/iph474a6685c/ios)也是；測試：testFilterMenuSaysWhatIsChosen；模擬器量不到：沒有 App Store Connect，顏色在 Apple 的圖上比；位置：不放東西 |
| 到清單的距離 | 見 Layout 規格的「卡片上面留多少」 | 有：大標題時是 0，那一排會貼住卡片 | 見 SegmentedControl 規格的「不是 iOS 給的」 | 使用者：固定的一排離卡片的距離；實測：filterbar-to-list、filterbar-to-list-inline、filterbar-to-edge、filterbar-scrolled-to-edge |
