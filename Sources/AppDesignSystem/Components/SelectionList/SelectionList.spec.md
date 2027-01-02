# SelectionList

可以搜尋的選擇清單，單選或多選。多選照「行事曆」選要顯示哪些行事曆的那一頁做（Apple 規範：[圖](https://support.apple.com/zh-tw/guide/iphone/iph3d1110d4/ios)，`calendar-calendars`）：都是從一份清單裡挑出要的那幾個。層級：**原生加固定組法**：系統的 `List`、`.searchable`、`DisclosureGroup` 和 `ContentUnavailableView`。不直接用原生，是因為搜尋、載入中、失敗後再試一次和選滿了，每個選擇畫面都要做一次，而且要一樣。

## 何時用

| 情況 | 用 | 依據 |
|---|---|---|
| 選項很多，要捲、要搜尋 | SelectionList | [Pickers](https://developer.apple.com/design/human-interface-guidelines/pickers)「if you need to present a very large set of items, consider using a list or table」 |
| 只選一個，不用搜尋也不用分層 | 見 `Picker.spec.md` | — |
| 在表單裡從少數幾個選好幾個 | 見 `Toggle.spec.md` | — |
| 對清單裡的好幾筆做同一件事 | 見 `List.spec.md` | — |

## 怎麼用

```swift
// 已經有的一份清單。selection 是 Set 就是多選，是 Optional 就是單選。不給 matches 就沒有搜尋欄。
SelectionList(places, selection: $chosen) { ItemRow($0.name) }

// 分區、一層包一層、只拿一次、邊打邊問伺服器。
SelectionList(from: .sections([SelectionSection("最近借過", recent), SelectionSection("其他", others)], matches: …), …)
SelectionList(from: .tree(folders, children: \.folders, title: \.name), …)
SelectionList(from: .load { .tree(try await api.rooms(), children: \.rooms, title: \.name) }, …)
SelectionList(from: .search { text in
    let found = try await api.find(text)
    guard text.isEmpty else { return [SelectionSection(found)] }
    // chosen：選好的那些項目。排在最前面，而且不列兩次。
    return [SelectionSection("建議", chosen + found.filter { one in !chosen.contains { $0.id == one.id } })]
}, …)
```

- 放在推進去的下一頁或面板裡。面板的取消和完成由外層放，先改一份草稿，按完成才寫回去：[Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets)「The Cancel (or Close) button dismisses a sheet without saving any changes」。
- 單選推進下一頁時加 `.dismissesAfterChoice()`，選了就回上一頁，跟系統的 [`.navigationLink`](https://developer.apple.com/documentation/swiftui/pickerstyle/navigationlink) 一樣；測試：testChoosingGoesBack。
- 單選而且可以不選時給 `none: "無"`：排在最前面的一個選項，選了就是 `nil`。
- `isEnabled` 決定哪些不能選；有上限用 `limit`。
- 還沒打字時，伺服器會先收到空的文字，回「建議」的那些，選好的排在最前面。少了它們，字一清掉，選好的就看不到也拿不掉；打開之前選的是哪些項目，清單自己不知道，要由外面給（測試：testWhatWasFoundCanStillBeTakenOut）。清單沒列完就在 `footer` 說。

## 規則

| 情況 | 做法 | 依據 |
|---|---|---|
| 不能選 | 這一列的字都變淡，圓圈留著，所以每一列還是對齊，點了不會打勾；為什麼，寫在那一列的值或第二行。選了以後才變成不能選的，字不變淡，還拿得掉 | 圓圈和名字照 iOS 選聯絡人的畫面：`peoplepicker-ios-chosen`；第二行跟著變淡，照 iOS 停用的按鈕：`selectionlist-unavailable-ios`；[Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback)「Show people when a command can’t be carried out and help them understand why」；測試：testWhatCannotBeChosenKeepsItsMark、testAllWordsOfWhatCannotBeChosenArePale、testWhatIsChosenCanAlwaysBeTakenOut |
| 標題 | 一直是在選的東西的名字，自己寫：`.navigationTitle("地點")`。小標題，`SelectionList` 設好了。選了幾個不寫。搜尋的時候標題列也留著，看得到最多幾個 | 「行事曆」：`calendar-calendars`；系統的 `Picker` 推進去的一頁也是小標題，實測：selectionlist-title-middle；[`avoidHidingContent`](https://developer.apple.com/documentation/swiftui/searchpresentationtoolbarbehavior/avoidhidingcontent)；測試：testNothingMoreCanBeChosenAtTheLimit |
| 一打開 | 從第一個開始列，離標題列35；選好的那個在很後面也不會自己捲過去 | 系統的 `Picker` 推進去的一頁也一樣，40個選項選好第35個，打開還是第1個在最上面。實測：selectionlist-opens-at-first |
| 分區 | 猜得到的先列：猜的寫「建議」，用過的寫最近做過什麼，例如「最近借過」；其他的在下面。標題和列的距離由 `Section` 排 | 「設定」：加入語言的第一區是系統的語言（`long-lists-languages`），搜尋一打開先列「建議」（`recent-search-settings`）；「最近…」從它推導 |
| 打字問伺服器 | 每打一個字就問，前一次的取消 | [Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields)「If possible, start search immediately when a person types」 |
| 一層包一層 | 原地展開，箭頭在列尾，有選到的那幾層一開始就開著。只有箭頭會收起一層，選了別的不會；從搜尋選的，那一層跟著打開 | 「行事曆」的每一組也是點了標題尾端的箭頭，原地打開：`calendar-calendars`。SwiftUI 的 [`List`](https://developer.apple.com/documentation/swiftui/list) 給一層包一層的資料時也是：「uses collapsing cells to allow the user to navigate the tree structure」。先開好選到的那幾層，跟 Safari 書籤的「位置」一樣，選到的一打開就看得到：`bookmark-folder-places-春季`；測試：testAChoiceClosesNoLevel |
| 在一層包一層裡搜尋 | 列出每一層的結果，照它在哪裡分區：「本館 › 三樓」。找到的那一層自己不能選時，列出它裡面的：找「屋頂」，在「屋頂」下面列「菜園」 | [Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields)「consider categorizing them to help people find what they want」；測試：testSearchShowsWhatIsInsideALevel |
| 載入中、失敗、找不到 | ContentState，失敗可以再試一次。沒有網路時才說網路，網路回來就自己再試。用 iOS 的字：「正在載入項目」「無法載入」「沒有項目」（測試：testWordsOfSelectionList） | [Loading](https://developer.apple.com/design/human-interface-guidelines/loading)「Clearly communicate that content is loading」 |

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `several`、`longest`、`unavailable` | 從一份清單裡挑出要的那幾個 | [「行事曆」的行事曆清單](https://support.apple.com/zh-tw/guide/iphone/iph3d1110d4/27/ios/27)（`calendar-calendars`）、[「郵件」編輯信箱](https://support.apple.com/zh-tw/guide/iphone/iph376ef8aa3/27/ios/27) | 選好幾個時的圓圈 | 「檔案」的「選取」（選了要對檔案做一件事） |
| `one`、`none` | 從一份清單裡選一個，或不選 | iOS 的 [`Picker`](https://developer.apple.com/documentation/swiftui/picker) | 只選一個時的勾號 | — |
| `loading` | 等清單從伺服器來 | News 第一次打開（`loading-news-start-3`）：一個轉圈和一行字 | `ContentState` 的載入中 | 「地圖」 |
| `failed` | 清單沒載到，再試一次 | 「捷徑」沒有網路時的「捷徑資料庫」（`offline-shortcuts-gallery`），有一顆按鈕；News 沒有網路的頁（`offline-news-tab-2-after`），只有字 | `ContentState` 的「再試一次」 | — |
| `limit` | 知道最多能選幾個 | iOS 選照片的畫面（`peoplepicker-ios-photos`） | 選滿了 | — |
| `levels` | 從一層包一層的檔案夾裡選一個放進去 | Safari 書籤的[「位置」](https://support.apple.com/zh-tw/guide/iphone/iph42ab2f3a7/ios)：「點選一個檔案夾，然後點一下「儲存」」（`bookmark-folder-places-春季`） | `List`；前面的圖示；縮排和線 | 「檔案」的「搬移」（`files-move-inside`，要走進檔案夾，再按「搬移」） |
| `levels`、`near-end` | 只打開要看的那一層 | [「行事曆」的行事曆清單](https://support.apple.com/zh-tw/guide/iphone/iph3d1110d4/27/ios/27)，每一組都能收起來（`calendar-calendars`） | `DisclosureGroup` | 「檔案」的「搬移」、「螢幕使用時間」選類別 |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 只選一個時的勾號 | 照系統的 `Picker` 畫。沒選到的也留著勾號的位置，字才不會動 | 有：`Picker` 的 `.inline`，但不能搜尋、分層，也不能問伺服器 | 這種清單要能搜尋 | 從 iOS 推導：跟 `Picker` 的勾號一樣大、一樣遠；實測：checkmark-width、checkmark-width-accessibility2、checkmark-width-accessibility3、checkmark-width-accessibility5、checkmark-to-edge、checkmark-to-edge-accessibility1、checkmark-to-edge-accessibility3、checkmark-to-edge-accessibility5 |
| 前面的圖示 | 只選一個時，`Label` 的圖示沒選到是 `systemGray`，`#8E8E93`，選到的是主色 | 有：Safari 自己上的色，灰是 `#9E9E9E`，沒有名字 | 不用看到列尾，就知道選了哪一個 | 從 iOS 推導：Safari 書籤的「位置」（`bookmark-folder-places-春季`）；[Color](https://developer.apple.com/design/human-interface-guidelines/color)「Avoid hard-coding system color values in your app.」；實測：selectionlist-symbol-grey；畫面：`bookmark-folder-places-春季`；位置：跟 Safari 一樣，在名稱的前面（`bookmark-folder-places-春季`），由 `Label` 排 |
| 縮排和線 | 照系統的 `List` 和 `DisclosureGroup` 排 | 有：Safari 自己排的，圖示離卡片邊15.7，裡面一層30.7，線離右邊16。系統的是20、39.7和20 | 跟其他清單對齊 | 從 iOS 推導：「行事曆」的清單（`calendar-calendars`）；實測：selectionlist-level-left；畫面：`calendar-calendars`；位置：跟它一樣，線離卡片的右邊20，由 `List` 排；只量了第一層離卡片的20，線是看圖的，裡面一層的39.7由 `DisclosureGroup` 排，「行事曆」沒有裡面一層 |
| 選好幾個時的圓圈 | `circle` 和 `checkmark.circle.fill`，跟 iOS 的一樣大、一樣遠 | 有：`List` 的編輯模式，但選到的列有底色：一打開就選好的，有時整列是主色、圓圈是白的，有時是灰底、圓圈是主色（`selectionlist-unavailable-ios`，每次打開不一定）；點過以後都是灰底（`selectionlist-unavailable-ios-touched`）。換成白底，圓圈就不是主色 | 「行事曆」和選聯絡人的畫面，選到的列都不變色 | 從 iOS 推導：「行事曆」的清單（`calendar-calendars`）；實測：selectionlist-circle-width、selectionlist-row-to-circle、selectionlist-row-to-name、selectionlist-chosen-ground |
| 選滿了 | 其他列不能選，標題上面一直寫著「選取最多2個。」，字高15.7，中間比「完成」的中間高38.5 | 沒有：選照片的畫面（`photosPicker`）有上限，但只能選照片 | 看得出為什麼不能再選 | 從 iOS 推導：選照片的畫面寫「選取最多5張照片。」，還沒選就看得到（`peoplepicker-ios-photos`）；實測：peoplepicker-limit-size、peoplepicker-limit-colour、peoplepicker-limit-place；測試：testPhotoPickerStopsAtTheLimit、testNothingMoreCanBeChosenAtTheLimit、testLimitStandsAboveTheTitle；位置：跟選照片的畫面一樣，在標題的上面（`peoplepicker-ios-photos`），是標題列的 [`prompt`](https://developer.apple.com/documentation/uikit/uinavigationitem/prompt)「A single line of text that displays at the top of the navigation bar.」，往下捲也看得到 |

## 無障礙

- 選到的列讀「已選取」（測試：testNothingIsAChoiceToo）。
- 不能選的列是停用的按鈕（測試：testWhatCannotBeChosenKeepsItsMark）。
