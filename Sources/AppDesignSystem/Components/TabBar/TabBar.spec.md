# TabBar

app 最上層的主要區域。層級：**原生**。用 `TabView` 加 `Tab`，不自己畫一條。元件庫只補一件：`.hidesTabBarAtBottom()`，見「往下一層」。

## 何時用

- app 有幾個常常來回切換的主要區域，[Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars)：「A tab bar lets people navigate between top-level sections of your app」。

## 何時不用

| 情況 | 改用 |
|---|---|
| 在同一區裡切換關係很近的幾頁 | `Picker` 的分段樣式，見 SegmentedControl 規格（[Segmented controls](https://developer.apple.com/design/human-interface-guidelines/segmented-controls)） |
| 做一件事（新增、掃描） | 按鈕。分頁只負責去別的地方，不負責做事（[Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars)） |
| 多到一排放不下 | 合併，或讓 iPad 的側欄露出分類；不要讓系統生出「更多」分頁，Tab bars：「The More tab makes it harder for people to reach and notice content on tabs that are hidden」 |

## 規則

| 要決定的事 | 規則 | 依據 |
|---|---|---|
| 名稱 | 圖一定配字，字盡量只有一個詞 | Tab bars：「Include tab labels to help with navigation」；Tab bars：「Use single words whenever possible」 |
| 符號 | 給沒有填滿的那一種，系統會換成填滿的 | Enhancing your app’s content with tab navigation：「use the outline variant. The system automatically selects the filled variant when it appears in a tab bar」 |
| 沒有內容或沒有權限 | 分頁不停用也不藏起來，在那一區裡說明 | Tab bars：「Don’t disable or hide tab bar buttons, even when their content is unavailable」；Tab bars：「If a section is empty, explain why its content is unavailable」 |
| 徽章 | 只給重要、需要人注意的事；看過就更新數字，剩零就不見 | Tab bars：「Reserve badges for critical information so you don’t dilute their impact and meaning」；Notifications：「Keep badges up to date」 |
| 切走再回來 | 還在原來的地方：每個分頁裡面各有一個 `NavigationStack` | Tab bars：「preserving the current navigation state within each section」 |
| 往下一層 | 分頁列留著，只有面板和全螢幕可以蓋住它。底部要放自己的東西的那一頁，例如留言輸入列、選取時的動作，不把東西疊在分頁列上面：分頁列在下面時，那一頁把它收起來，寫 `.hidesTabBarAtBottom()`。iPad 的在上面，iPhone Duo 摺起來或打開橫拿時在旁邊（`layout-field-in-tabs`），都留著。寬不代表不在下面：iPhone Duo 打開直拿時跟 iPad 一樣寬，分頁列還是在下面（測試：testFieldTakesThePlaceOfTheTabs）。Apple 的哪些 app 這樣做，見 Layout 規格的「不是 iOS 給的」 | Tab bars：「Make sure the tab bar is visible when people navigate to different sections of your app. If you hide the tab bar, people can forget which area of the app they’re in. The exception is when a modal view covers the tab bar, because a modal is temporary and self-contained」；Tab bars：「If you need to provide controls that act on elements in the current view, use a toolbar instead」；實測：floating-bottom-in-tabs |

## 怎麼用

```swift
TabView {
    Tab("器材", systemImage: "shippingbox") { EquipmentScreen() }
    Tab("我的借用", systemImage: "clock") { LoansScreen() }
        .badge(overdue.count)
    Tab(role: .search) { SearchScreen() }          // 搜尋橫跨整個 app 時才加
}
.tabViewStyle(.sidebarAdaptable)                   // 每一區底下有分類時加
.tabBarMinimizeBehavior(.onScrollDown)             // 內容很長、以閱讀為主時加，只有 iPhone 有作用
```

| 加上 | 什麼時候 | 依據 |
|---|---|---|
| `Tab(role: .search)` | 搜尋整個 app。只找目前這份清單就在那個畫面用 `.searchable`，不加分頁 | Search fields：「keeps search visible and always available as people switch between the sections of your app」 |
| `TabSection` | 一區底下的分類。側欄把它們放在同一個標題下；沒有側欄時 iOS 把它們一個一個排進分頁列，所以全部加起來要放得下 | TabView：「On iOS and the horizontally compact size class on iPadOS, secondary tabs appear in the tab bar」；TabView：「Consider limiting the number of tabs on iOS and the iPadOS horizontal compact size class so all tabs fit in the tab bar」 |
| `.tabViewCustomization` | 分頁很多，使用者會想自己排 | Tab bars：「In apps with a lot of sections that people might want to access, it can be useful to let people select items that they use frequently」 |
| `.tabViewBottomAccessory` | 正在播的東西，或一件事的現況；Apple 只舉這兩個例子 | Tab bars：「For tab bars with an attached accessory, like the MiniPlayer in Music」；[tabViewBottomAccessory(isEnabled:content:)](https://developer.apple.com/documentation/swiftui/view/tabviewbottomaccessory(isenabled:content:))：「The following example shows a status view in the TabView bottom accessory when there’s a status update」 |

- 搜尋分頁先給建議和常找的東西，欄位在最上面，點了才出現鍵盤，Search fields：「Choose the standard tab style to provide suggestions, promote discovery, and encourage exploration」。`.searchable` 寫在那一頁上，位置要寫明，見「不是 iOS 給的」。
- 使用者多半已經知道要找什麼時，`.searchable` 改寫在 `TabView` 上，再加 `.tabViewSearchActivation(.searchTabSelection)`：一點就能打字，關掉就回到原來的分頁。Search fields：「Choose the button appearance to help people quickly find what they need」；[searchTabSelection](https://developer.apple.com/documentation/swiftui/tabsearchactivation/searchtabselection)：「When the user dismisses search, the search tab will be deselected and the previously selected tab will be reselected」。
- 分頁列縮小時附屬列跟它併成一排，位置變小。只放一行名稱和一顆按鈕的不用改；放得更多的，用 `tabViewBottomAccessoryPlacement` 判斷要少放什麼，[tabViewBottomAccessory(isEnabled:content:)](https://developer.apple.com/documentation/swiftui/view/tabviewbottomaccessory(isenabled:content:))：「adjust the accessory’s content based on its placement」。

## 寬螢幕

- iPad 的分頁列在上面，加了 `.sidebarAdaptable` 可以展開成側欄。Tab bars：「The system displays a tab bar near the top of the screen. You can choose to have the tab bar appear as a fixed element, or with a button that converts it to a sidebar」。
- 側欄只有 iPad 的寬畫面有；iPhone 沒有，iPhone Duo 打開也沒有（模擬器看到的，範例「分頁變側欄」）。沒有側欄又放不下全部的分類時，那一區換成一個分頁，裡面把分類列成清單，照 [hidden(_:)](https://developer.apple.com/documentation/swiftui/tabcontent/hidden(_:)) 的範例：「In compact, one of the tabs is a ‘Browse’ tab that displays a custom list view」。
- iPhone Duo 摺起來和打開橫拿時，分頁列直排在旁邊，只剩符號；打開直拿時在下面（[iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo)）。由系統決定，不用另外處理。

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 搜尋分頁的欄位放哪裡 | 寫明在最上面：`placement: .navigationBarDrawer(displayMode: .always)` | 有：不寫就由 iOS 決定 | iPhone 上不寫就沒有欄位，寫在 `TabView` 上也一樣（iOS 27.1 模擬器看到的） | Apple 規範：[Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields)「Tapping the search tab navigates people to a search landing page with a search field at the top」；實測：search-tab-field-width、search-tab-field-height |
| 附屬列的字最大到哪裡 | 特大（`xLarge`），長按再看放大的 | 有：一直放大到最大字級 | 附屬列的高度不會跟著變，字和符號的上下都被切掉 | iOS 壞掉：iosfaults-tab-accessory |

## 無障礙

- 分頁列的字不會跟著內文一起放大，不用另外處理，Typography：「when people increase text size to read the content in a tabbed window, they don’t expect the tab titles to increase in size」。
- 附屬列的字加 `.dynamicTypeSize(...DynamicTypeSize.xLarge)` 和 `.accessibilityShowsLargeContentViewer()`，長按就看得到大字，[accessibilityShowsLargeContentViewer()](https://developer.apple.com/documentation/swiftui/view/accessibilityshowslargecontentviewer())：「Rely on the large content viewer only in situations where items must remain small due to unavoidable design constraints」。
- 附屬列裡的小按鈕見 Layout 規格的「無障礙」。

## 參考

- Apple：[Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars)、[Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields)、[Notifications](https://developer.apple.com/design/human-interface-guidelines/notifications)、[Typography](https://developer.apple.com/design/human-interface-guidelines/typography)、[TabView](https://developer.apple.com/documentation/swiftui/tabview)、[Enhancing your app’s content with tab navigation](https://developer.apple.com/documentation/swiftui/enhancing-your-app-content-with-tab-navigation)
