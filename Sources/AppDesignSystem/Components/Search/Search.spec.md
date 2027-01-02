# Search

在清單裡找東西。層級：**原生**：`.searchable`。欄位、取消、清除、鍵盤和動畫都由系統處理，不自己畫搜尋欄。

## 放在哪裡

| 情況 | 寫法 | 依據 |
|---|---|---|
| 找這份清單 | `.searchable` 加在清單上。iPhone 在底部，iPad 在右上角，由系統決定 | Search fields：「Place search at the bottom if there’s room」；Search fields：「Put a search field at the trailing side of the toolbar for many common uses」 |
| 底部還有別的按鈕，或三欄、清單在中間 | iPhone 先寫 `DefaultToolbarItem(kind: .search, placement: .bottomBar)`，再寫別的按鈕，iPad 不寫，寫法在「怎麼用」。iPhone 不寫的話，搜尋會離開底部，app 剛打開時看不到，要往下拉才出現（`search-beside-ios`）。打開的 iPhone Duo 跟 iPad 差不多寬，還是算 iPhone：iOS 自己看的也是哪一種裝置，不是有多寬 | [DefaultToolbarItem](https://developer.apple.com/documentation/swiftui/defaulttoolbaritem)：「Place this item in your toolbar to control where the system-provided item, like search, will be positioned」；跟「聯絡人」一樣：iPhone 在底部，iPad 在清單上面（`contacts-list`、`wide-contacts-root`）；「設定」在打開的 iPhone Duo 上在清單的底部，在 iPad 上才在清單上面（`signin-settings`）；例子是 `search-beside`、`list-reports` |
| 多欄 | 加在清單那一欄，三欄時就是中間那一欄 | Adding a search interface to your app：「To add a search field to a specific column in iOS and iPadOS, add the searchable modifier to a view in that column」 |
| 找整個 app | 見 `TabBar.spec.md` 的「怎麼用」 | — |
| 面板裡的選擇清單 | 見 `SelectionList.spec.md` | — |

- 要找的東西盡量都在同一個地方找，Searching：「Aim to make your app’s content searchable through a single location」。
- 放不下一整個欄位時，iOS 只放一顆放大鏡，點了才出現欄位，例如 iPhone Duo。Search fields：「either as an expanded field or as a toolbar button, depending on how much space is available」。

## 怎麼用

```swift
List(found) { … }
    .contentState(found.isEmpty ? .noSearchResults(query) : .ready)
    .searchable(text: $query, isPresented: $isSearching, prompt: "搜尋器材")
    .searchScopes($scope, activation: .onSearchPresentation) { … }
    .onChange(of: isSearching) { if !isSearching { scope = .all } }
    .searchSuggestions { … }
```

底部還有按鈕時：

```swift
.toolbar {
    // https://developer.apple.com/documentation/swiftui/defaulttoolbaritem：iPad 的搜尋在清單上面
    if UIDevice.current.userInterfaceIdiom == .phone {
        DefaultToolbarItem(kind: .search, placement: .bottomBar)
    }
    ToolbarSpacer(.flexible, placement: .bottomBar)
    ToolbarItem(placement: .bottomBar) { Button("登記器材", systemImage: "plus") { … } }
}
```

清單旁邊還有一頁，又有範圍時（為什麼，見「不是 iOS 給的」；範例：`search-scopes-beside`）：

```swift
// 在放 NavigationSplitView 的那一頁讀。兩個都是 .regular 的 iPhone，只有打開的 iPhone Duo：橫放的大 iPhone 高是 .compact
@Environment(\.horizontalSizeClass) private var width
@Environment(\.verticalSizeClass) private var height

List(found) { … }
    .searchable(text: $query, isPresented: $isSearching, prompt: "搜尋器材")
    .searchScopes($scope, activation: .onSearchPresentation) {
        if width != .regular || height != .regular || UIDevice.current.userInterfaceIdiom != .phone {
            ForEach(Scope.allCases) { Text($0.rawValue).tag($0) }
        }
    }
    .segmentedBar(
        isPresented: isSearching && width == .regular && height == .regular && UIDevice.current.userInterfaceIdiom == .phone
    ) {
        Picker("範圍", selection: $scope) { ForEach(Scope.allCases) { Text($0.rawValue).tag($0) } }
    }
    .onChange(of: isSearching) { if !isSearching { scope = .all } }
```

- 提示寫找什麼：「搜尋器材」，不只寫「搜尋」。Search fields：「Use placeholder text to help people know what they can search for」。
- 邊打邊找，Search fields：「If possible, start search immediately when a person types」。要連網路找時用 [`.task(id: query)`](https://developer.apple.com/documentation/swiftui/view/task(id:name:priority:file:line:_:))：再打一個字，前一次就自動取消。
- 先去掉前後的空白：鍵盤選好一個字，會在後面留一個空白。比對用 `localizedStandardContains`，大小寫和重音不影響。localizedStandardContains：「The search is locale-aware, case and diacritic insensitive」。

## 可以加的

| 加上 | 規則 | 依據 |
|---|---|---|
| 建議 | 用 `.searchCompletion("…")`，點了直接填進去 | Suggesting search terms：「When someone chooses a suggestion, SwiftUI replaces the text in the search field with the search completion string」 |
| 範圍 | 分類清楚時用，預設最大的範圍。清單旁邊還有一頁時，寫法在「怎麼用」。關掉搜尋就回到最大的：iOS 把範圍一起收走，清單還少幾件就沒有人說為什麼 | Search fields：「Use a scope bar to filter among clearly defined search categories」；Searching：「Clearly display the current scope of a search」；Search fields：「Default to a broader scope and let people refine it as they need」 |
| 條件（`tokens`） | 條件是一筆資料，例如地點、人；跟建議一起用，不然沒人知道有這個條件 | Search fields：「Tokens can clarify a search term, like filtering by a specific contact in Mail」；Search fields：「People may not know which tokens are available, so pairing them with search suggestions can help people learn how to use them」 |

## 找不到

用 `.noSearchResults(query)`，寫在 `.searchable` 前面；圖示和字是 iOS 的 `ContentUnavailableView.search`。search：「A ContentUnavailableView initialized with this static member is expected to be contained within a searchable view hierarchy」。

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 打開的 iPhone Duo，分割畫面裡縮小範圍 | SegmentedControl 固定在清單上面，開始搜尋才出現；iPhone 和 iPad 照用 `.searchScopes` | 有：`.searchScopes` | iOS 把它排得比清單寬，左右兩邊被切掉 | iOS 壞掉：iosfaults-search-scopes |

## 無障礙

- 打字以後找到幾件，旁白說一次「找到3件」（[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)），怎麼寫見 Layout 規格的「畫面自己變了」。

## 參考

- Apple：[Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields)、[Searching](https://developer.apple.com/design/human-interface-guidelines/searching)、[Adding a search interface to your app](https://developer.apple.com/documentation/swiftui/adding-a-search-interface-to-your-app)、[Suggesting search terms](https://developer.apple.com/documentation/swiftui/suggesting-search-terms)、[search](https://developer.apple.com/documentation/swiftui/contentunavailableview/search)、[localizedStandardContains](https://developer.apple.com/documentation/swift/stringprotocol/localizedstandardcontains(_:))
