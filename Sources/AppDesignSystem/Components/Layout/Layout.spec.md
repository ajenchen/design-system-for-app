# Layout

邊距、間距、圓角，以及畫面變寬時怎麼變。層級：**原生加固定組法**：都用系統給的，數字向 iOS 問，不自己寫。

## 左右邊距

邊距照系統給這個畫面的，不自己定：先放進 `List`，它自己就對；放在清單外面的只有兩種，捲動時要留在畫面上的，和整頁都不是一列一列的，例如圖表、卡片、名稱寫在照片上的格子；只有照片的格子沒有邊距，見 Gallery 規格的「格子」（[Layout](https://developer.apple.com/design/human-interface-guidelines/layout)「respecting system-defined safe areas, margins, and guides」）。

| 內容 | 做法 |
|---|---|
| 一列一列的 | `List`、`Form`，邊距不設定 |
| 加了 `.safeAreaBar` 的清單，例如底部有留言輸入列；跟別的東西並排的清單，例如左邊是圖、右邊是步驟 | `List { … }.columnMargins()`，直接接在 `List` 後面，`Form` 不能用。`.segmentedBar` 和 `.filterBar` 自己會做，不用寫（模擬器的畫面：`iosfaults-list-beside-sidebar`、`iosfaults-list-beside-picture`、`layout-arrangement`） |
| 清單外面的那兩種 | `.pageMargins()`，面板、分割畫面的每一欄、由右到左都對；整頁的上下另外加 `.scenePadding(.vertical)` |
| 浮在底部的：留言輸入列 | 元件已經包含，不用寫。離多遠見下面「不是 iOS 給的」的「浮在底部的東西離邊多遠」。不疊在分頁列上面（實測：floating-bottom-in-tabs），見 TabBar 規格 |
| 標題下面的一排，固定在清單上面 | `.segmentedBar`、`.filterBar`，接在清單後面。距離見下面的「卡片上面留多少」 |
| 圖片、大標題、一組卡片，要跟清單一起捲走 | 放進 `List` 當一列，加 `.listRowInsets(.horizontal, 0)` 和 `.listRowBackground(Color.clear)`，上下留 iOS 的距離。沒有卡片的列，iOS 也照圓角切：貼著最上面或最下面的字會少一角，改放在沒有列的 `Section` 的 `header:`，iOS 不切它，寫法見 `ItemHeader`。要寫字的欄位不放在那裡，寫到第三行鍵盤會收掉（`iosfaults-writing-in-title`） |
| 橫向捲動的一排 | `ScrollView(.horizontal)` 加 `.pageMargins(for: .scrollContent)`：從邊距開始，捲動時滑到螢幕邊；iPhone Duo 的時間和按鈕在旁邊那一欄時，停在那一欄前面，見下面「不是 iOS 給的」 |
| 圖片、地圖鋪滿整頁 | `.ignoresSafeArea()`，上面的字和按鈕仍然留在安全範圍 |

左右不寫 `.padding(.horizontal, 16)`，也不用 `.scenePadding()`：它們一律是 16，`List` 和大標題看畫面，有 16，有 20。iPhone Duo 摺起來或打開橫拿時，時間和工具列直排在旁邊，靠它們的那一邊離螢幕 84，讓開那一欄，這是對的（實測：page-margin-left、page-margin-right、sidebar-margin-left、sidebar-margin-right）。

`.columnMargins()` 補的是 iOS 的一個錯，iOS 修好就拿掉：靠側欄或另一塊內容的那一邊太近，差多少見「不是 iOS 給的」（測試：testABarDoesNotMoveTheCards）。`.safeAreaInset` 沒有這個錯，但是內容捲到按鈕底下時不會變淡，所以不用它代替。

從有橫條的頁面打開的面板，寫在橫條後面：`List { … }.segmentedBar { … }.sheet(…)`。寫在前面，SwiftUI 會把頁面的邊距帶進面板，裡面的卡片就離邊太遠。只能寫在前面時，面板的內容加 `.contentMargins(.all, nil, for: .scrollContent)`（測試：testABarDoesNotMoveTheCards）。

## 卡片上面留多少

卡片離上一張卡片 35，最大字級也是。上面不是卡片時，離多遠、誰留的（實測：cards-apart、card-below-small-title、card-below-large-title）：

| 卡片上面是 | 距離 | 誰留的 |
|---|---|---|
| 小標題 | 35。iPhone Duo 的按鈕排在旁邊那一欄時 0，標題列高58，卡片直接接在下面；排在標題列裡時也是 35，例如打開時的面板（`sheet-form-duo`） | `List`（`ioslayout-groups-inline`） |
| 大標題 | 0，它跟著清單一起捲 | `List` |
| 沒有標題 | 35，下面有留言欄時也是；iPhone Duo 上頁面有工具列時，按鈕排在旁邊那一欄，卡片從最上面開始，0 | `List`（`layout-bottom-ios`、`layout-bottom-library`） |
| 標題下面 iOS 的搜尋欄 | 搜尋欄下面 10，清單照上面兩列再留 35 或 0 | iOS（`ioslayout-search-under-title-inline`） |
| 固定的一排：`.segmentedBar`、`.filterBar` | 35，大標題、小標題都一樣（使用者：固定的一排離卡片的距離） | 我們（`BarMetrics`）：那一排下面留 10，跟 iOS 的搜尋欄一樣，往下捲時才不貼著邊，剩下的清單留（實測：segmentedcontrol-to-list、segmentedcontrol-to-list-inline、filterbar-to-list、filterbar-to-list-inline、segmentedcontrol-to-edge、filterbar-to-edge） |
| 固定的一排，下面不是卡片：組標題、ItemHeader（名字可以改的也一樣）、寬螢幕第一欄的列 | 10 | 我們：只有那一排下面的 10，清單不再留。自己分得出來，不用寫；第一組換了也跟著換（實測：segmentedcontrol-to-title、filterbar-to-list；測試：testAboveCards、testSegmentsAboveATitle、testFiltersBelowALargeTitle）。「設定」和「聯絡人」的搜尋欄到第一列也是 10（`signin-settings`、`wide-contacts-root`） |
| 組標題、說明 | iOS 自己排，貼著自己的卡片 | `Section` 的 `header`、`footer` |

- 大標題下面固定的一排也留 35，是使用者 2026-12-31 看圖決定的。問：「大標題的頁面，固定的那一排（分段按鈕、過濾條件）離第一張卡片多遠？A 是 0：iOS 自己的搜尋範圍就貼在一起。B 是 35：跟小標題的頁面一樣，這是我推導的」，建議 B。答：「1，照你建議」（使用者：固定的一排離卡片的距離）。
- Apple 自己的 app 各不相同，例如「關於本機」18（`settings-about`）、「行事曆」10（`calendar-event`）。那是那個 app 自己寫的，所以我們用 iOS 給所有 app 的。照著一個 app 做同一件事時才照它，現在只有一個：「加入照片」那一列到照片 30，跟 TestFlight 一樣（[App Store 的第三張圖](https://apps.apple.com/tw/app/id899247664)），見 Attachment 規格的「頁面上的照片」。

## 元件裡的間距

`List`、`Form` 的列高、組距、分隔線不改。自己排的內容，`VStack`、`HStack`、`Grid` 不寫 `spacing`，iOS 會看是哪兩樣東西決定隔多遠（[spacing](https://developer.apple.com/documentation/swiftui/vstack/init(alignment:spacing:content:))「choose a default distance for each pair of subviews」）。

只有下面三對，iOS 的列有自己的距離（[`UIListContentConfiguration.cell()`](https://developer.apple.com/documentation/uikit/uilistcontentconfiguration-swift.struct)），而 `HStack`、`VStack` 給的不一樣。每一對一個名字，只能用在這兩樣東西之間，不能借給別的。它們不跟著字放大，iOS 的列在最大字級也還是一樣（`layout-gaps`）。

| 誰到誰 | 距離 | 從哪裡來 | 程式裡 |
|---|---|---|---|
| 圖或符號，到旁邊的字 | 16 | [`imageToTextPadding`](https://developer.apple.com/documentation/uikit/uilistcontentconfiguration-swift.struct/imagetotextpadding) | `RowMetrics.pictureToText` |
| 名稱，到下面小一號的一行 | 4 | [`textToSecondaryTextVerticalPadding`](https://developer.apple.com/documentation/uikit/uilistcontentconfiguration-swift.struct/texttosecondarytextverticalpadding) | `RowMetrics.titleToNote` |
| 名稱，到旁邊的值 | 8 | [`textToSecondaryTextHorizontalPadding`](https://developer.apple.com/documentation/uikit/uilistcontentconfiguration-swift.struct/texttosecondarytexthorizontalpadding) | `RowMetrics.nameToValue` |

數字是程式執行時向 iOS 問來的，表上寫的是錄影那一版的值。`npm run ios:basis` 列出程式裡沒有名字的距離。

## 看不見的東西

- 元件在 iOS 的東西外面、後面或上面加的，例如加大按得到的範圍、向 iOS 問位置：它自己和旁邊的東西都留在原來的地方，十二種字級都一樣。本來就要改樣子的，只比不該變的。每一樣都放進「看不見的東西」三個範例裡的一個：後面的、外面的，或按得到的範圍。上面是 iOS 自己的，下面是加上去之後（測試：testNothingMovesForWhatIsBehind、testNothingMovesForWhatIsAround、testNothingMovesForATouch）。
- 只用來量位置、看不見的，都加 `.accessibilityHidden(true)`，不然旁白會停在空的框上。[accessibilityHidden(_:)](https://developer.apple.com/documentation/swiftui/view/accessibilityhidden(_:))：「Specifies whether to hide this view from system accessibility features.」

## 一列的排法

我們定的只有每樣東西站在哪裡，其他都是 iOS 的，在這一節最後指到的規格（使用者：一列的排法。他 2026-12-31 看過圖以後的原話：「我覺得 item anatomy是我們可以基於原生設計語言合理客製化的部分」、「一列的排法目前整理出來的成果就是我要的」。2027-01-01：「task type 的圖示只需要小圖示即可否則很佔空間」。測試：testCentredRowsAreThoseOfIOS、testShortRowsOfIOSStay、testTextBeginsAtTheTop、testPictureBeginsWhereTheTextDoes、testSymbolStandsOnTheFirstLine、testWhatIsReadStandsOnTheFirstLine、testRowFurtherInKeepsItsWords、testWhatIsTouchedStandsBesideThePicture、testEditing、testLargestText、testRightToLeft、testNothingJumps）：

1. **能置中就置中；置中會歪，整組才靠上。** 會歪只有兩種：字超過兩行又比圖高；有補充、字又不只一行。
2. **置中：全部對著整列的正中間。** 這就是 iOS 原本的列。
3. **靠上：字從頂端往下排；只給人看的，對著名字的第一行；自己按得到的，對著圖的正中間。** 下面叫「讀的站名字線，碰的站圖線」。要按整列才有用的，例如箭頭，算讀的。

![置中的列，和靠上的列](Layout.rows.spec.svg)

沒有圖、或圖自己站在名字線上，圖線就是名字線（使用者：一列的排法）：

| | 置中 | 靠上 |
|---|---|---|
| 字 | 整塊在正中間 | 從頂端往下排，說明走到讀的東西下面 |
| 圖，和貼著它的記號 | 正中間 | 頂端跟字切齊；不到一行半高的小圖示站名字線 |
| 讀的：補充、值、勾號、箭頭 | 正中間 | 名字線 |
| 碰的：按鈕、開關、選取圓圈、減號、把手 | 正中間 | 圖線 |

選取圓圈、減號、把手是 iOS 畫的，iOS 只放在整列的正中間，不給改（[UICellAccessory](https://developer.apple.com/documentation/uikit/uicellaccessory-swift.struct)「You can’t customize the placement of system accessories.」），所以靠上的列由元件自己搬。有哪幾樣，iOS 有說（[accessories](https://developer.apple.com/documentation/uikit/uicollectionviewlistcell/accessories-8nui4)「An array of the accessories that decorate the cell.」），在哪裡沒有說，所以得翻那一格裡面有什麼。Apple 說那裡面隨時會變（[subviews](https://developer.apple.com/documentation/uikit/uiview/subviews)「any subviews of the view are generally considered private and subject to change at any time. Therefore, you should not attempt to retrieve or modify subviews for these types of system-supplied views.」），所以翻得越少越好：iOS 說編輯中、而且這一格有東西的時候才搬，只搬疊在內容前面的；底色在內容後面（[contentView](https://developer.apple.com/documentation/uikit/uicollectionviewcell/contentview)「The cell object places the content in this view in front of any background views.」），不碰。哪天找不到，它們就留在整列的正中間，其他都不變。

誰決定（使用者：一列的排法）：

| 哪一種列 | 誰決定 |
|---|---|
| 一組列 | 做清單的人，看這一組會放哪種東西，不看現在有幾個字：`List { … }.rows(.fromTop)`，也可以寫在 `Section`。不寫就是置中。一列不能自己選 |
| 寫了補充又寫了說明的 `ItemRow` | 自己就靠上 |
| 單獨一列：沒載到的一區、文字旁的按鈕 | 元件量自己這一次的字。好幾個排在一起的（留言、附件）就是一組 |
| 選人的清單 `PeoplePicker` | 每一列量自己的字，見 PeoplePicker 規格的「名字很長」 |
| 最大的五種字級 | 每一組都靠上。沒寫 `.rows(.fromTop)` 的 `Toggle`，開關照 iOS，在整列中間 |

選了站法就要有的答案，和唯一的例外（使用者：一列的排法）：

- 置中的字截在哪裡：名字一行加說明一行；下面沒有東西，名字可以兩行；圖比較高，就到圖的高度。別處看得到全文才能這樣用，例如點進去那一頁；看不到，這一組就選 `.rows(.fromTop)`，字一律折行。`Label`、`Toggle`、`LabeledContent` 是 iOS 自己的列，我們不截，字要寫短。
- 名字那一行放不下：名字讓，置中的截字，靠上的折行。值不一樣，它自己到名稱下面，見 `LabeledContent` 規格；標籤讓名字剩不到一半寬時，也一樣。
- 有的列沒有圖或記號：位置留著，放一個一樣大的，加 `.hidden()`。
- 例外：跟一行字一樣矮的小按鈕（•••、×），名字線上已經有讀的東西時，跟它們排成一行。

補充的字、箭頭、最大的五種字級 → `ItemRow`。值 → `LabeledContent`。編輯、分隔線 → `List`。截字 → `Typography`。

## 圓角

裡外兩層圓角要同圓心，裡面的不自己算：外層加 `.containerShape`，裡層用 [ConcentricRectangle](https://developer.apple.com/documentation/swiftui/concentricrectangle) 或 `.rect(corners: .concentric)`。只在自己加了 `.containerShape` 的東西裡面用；直接放在頁面上時，外層就是螢幕（「A containing shape could be a view that extends to the device’s rounded corners, or any view that sets containerShape(_:)」），靠近螢幕角落的會比別的圓。

## 寬螢幕

照容器有多寬來排，不看是哪一種裝置、怎麼拿（[Layout](https://developer.apple.com/design/human-interface-guidelines/layout)「Determine layout based on size classes, not device type or orientation」）。只有三處例外，因為 iOS 自己也照裝置分：NavigationBar 規格的「iPad 三欄時，第二欄的清單」、Search 規格的「底部還有別的按鈕」，和下面的「浮在底部的東西離邊多遠」。

| 內容 | 做法 |
|---|---|
| 清單和它的內容 | `NavigationSplitView`，寬度窄時自己變成一頁一頁（[Split views](https://developer.apple.com/design/human-interface-guidelines/split-views)） |
| app 的主要區域 | `TabView`（[Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars)） |
| 兩塊要同時看的（圖和步驟、影片和筆記） | iOS 27.1 用 [`ArrangementView`](https://developer.apple.com/documentation/swiftui/arrangementview)；之前的版本寬大於高就左右排，不然上下排。手機橫放時 iOS 只留第一塊，第二塊加 `.layoutPriority(1)` 兩塊就都在（模擬器的畫面：`layout-arrangement-ios-turned`；測試：testBothPartsStayWhenThePhoneTurns） |
| 兩份各自獨立的東西要對著看，例如兩個案子 | 在 iPad 開第二個視窗：長按選單放一項，用 [`openWindow`](https://developer.apple.com/documentation/swiftui/openwindowaction)；`supportsMultipleWindows` 是 false 就不放。不自己畫（[Windows](https://developer.apple.com/design/human-interface-guidelines/windows)「Avoid making custom window frames or controls」） |
| 好幾塊並排的內容 | `LazyVGrid` 加 `GridItem(.adaptive(minimum: …))`。欄數固定的話，iPhone Duo 打開時用偶數（[iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo)「In a grid-style layout, prefer an even number of columns so content divides cleanly」） |

- iPhone Duo 摺起來，或打開橫拿時，時間、工具列、分頁列都在旁邊的一欄，內容左右不對稱（iPhone Duo：「Because controls sit along one edge, the space for content is asymmetrical」）。多半在右邊，但是不一定：摺起來橫拿時跟著相機（[Adjusting bar behavior on iPhone Duo](https://developer.apple.com/documentation/technologyoverviews/adjusting-bar-behavior-on-iphone-duo)「The vertical controls follow the camera」），分割畫面時各在外側（iPhone Duo：「each one places controls along its outer edge, so the left app has controls on the left」）。
- iPhone Duo 半摺時，系統的容器會自己避開摺線，所以用它們（iPhone Duo：「Many system components automatically adapt to reserved regions」）。攤平時不用避（iPhone Duo：「When the device is partially open, the folding region divides the inner display into multiple usable regions」）。整條橫的東西，像清單的列（`layout-bottom-ios`）和留言的輸入列，半摺時不動，因為字的開頭和按鈕都不會碰到摺線（iPhone Duo：「Move only what’s necessary to keep elements visible and easy to tap」）。
- 摺的角度（`onHingeChange`）不拿來決定版面（[onHingeChange](https://developer.apple.com/documentation/swiftui/view/onhingechange(isenabled:_:))）。
- 攤開或摺起來時，正在看的東西和填到一半的內容要留著（iPhone Duo：「Keep functionality and the state of elements the same between displays」）。

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `margins`、`columns`、`gaps` | 自己排的東西跟 iOS 的清單對在同一條線上 | iOS 的 [`List`](https://developer.apple.com/documentation/swiftui/list)，數字向 `UIListContentConfiguration` 問 | 自己排的列，裡面的距離 | — |
| `arrangement` | 照著步驟做的時候，一直看得到圖 | iOS 的 [`ArrangementView`](https://developer.apple.com/documentation/swiftui/arrangementview) | 兩塊並排，iOS 26.0 到 27.0 | — |
| `rows-top` | 從上往下掃一份清單，每一列都在同樣的地方找到同樣的東西 | 「訊息」的清單（`messages-list`）、「設定」（`settings-root`） | 字比圖高，或名字旁有補充、下面又有字的一組列 | 「郵件」 |
| `field-in-tabs` | 一邊看上面的內容，一邊在最下面寫字 | 「訊息」的輸入欄（`conversation-rest`） | 浮在底部的東西離邊多遠 | 「照片」共享相簿的「留言」（有分頁的 app） |
| `field-in-tabs` | 從分頁往下一層，在最下面做那一頁自己的事 | 「照片」打開一張照片（[圖](https://support.apple.com/zh-tw/guide/iphone/iph3d267610/ios)）、「檔案」選取時（`files-selected`） | 底部有自己的東西的那一頁，收起下面的分頁列 | 「健康」的「步行」：那一頁最下面沒有自己的東西，分頁列留著（`segments-health-steps`） |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 清單外面的左右邊距 | `.pageMargins()`：跟同一個畫面的 `List` 和大標題一樣，數字向系統問 | 有：但是只有 UIKit 讀得到，[`systemMinimumLayoutMargins`](https://developer.apple.com/documentation/uikit/uiviewcontroller/systemminimumlayoutmargins)。SwiftUI 的 [`scenePadding`](https://developer.apple.com/documentation/swiftui/view/scenepadding(_:))、`padding`、`safeAreaPadding` 在 iPad 上都是 16，`contentMargins` 是 0（`layout-margins-ios`） | iPad 的清單和大標題是 20，用 16 就差 4 | Apple 規範：[Layout](https://developer.apple.com/design/human-interface-guidelines/layout)「respecting system-defined safe areas, margins, and guides」。實測：page-margin-left、page-margin-right、sidebar-margin-left、sidebar-margin-right |
| 橫向捲動的一排，在 iPhone Duo 的哪裡停 | `.pageMargins(for: .scrollContent)`：停在時間和按鈕那一欄前面，跟卡片的邊一樣；那一欄換邊，也跟著換（[`toolbarVerticalEdge`](https://developer.apple.com/documentation/swiftui/environmentvalues/toolbarverticaledge)）。iPhone、iPad 沒有那一欄，照舊滑到螢幕邊；27.1 以前也沒有 | 有：`ScrollView` 一直捲到螢幕邊，字就排到時間底下 | 字被時間蓋住，看不到也點不到 | Apple 規範：[Designing for iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo)「Use safe areas to make sure controls don’t cover your content, including controls on the opposite edge」；測試：testFiltersEndBeforeTheClock、testPicturesEndBeforeTheClock、testPicturesScrollToTheEdge |
| 側欄旁邊、橫放 iPhone 的清單，左右的距離 | 跟沒有橫條時一樣，iPad 20，iPhone 16；有沒有卡片都一樣 | 有：`List` 自己留，但是會留錯 | 清單一加 `.safeAreaBar`，iPad 和打開的 iPhone Duo 那一邊就變成 0（27.2 的 iPad 是 8），橫放的 iPhone 變成 8；沒有卡片的清單，字就跟標題和那一排對不齊。做法靠 `List` 裡面是 `UICollectionView`，從那裡讀 iOS 給了多少，因為 SwiftUI 不說。Apple 說裡面的 view 不保證不變：[subviews](https://developer.apple.com/documentation/uikit/uiview/subviews)「any subviews of the view are generally considered private and subject to change at any time」，所以只讀不改；哪天找不到了，就是 iOS 自己留的距離 | iOS 壞掉：iosfaults-list-beside-sidebar；測試：testABarDoesNotMoveTheCards |
| 跟別的東西並排的清單，靠著那個東西的那一邊 | 跟清單自己佔整頁時一樣：iPad 和 iPhone Duo 20，iPhone 16；有沒有卡片都一樣。摺起的 iPhone Duo 橫拿時，靠著時間那一欄的是旁邊的東西，不是清單，所以也是20。沒有卡片的清單，補的是整張清單的邊，所以鋪滿一整列的圖也停在這裡，碰不到旁邊的東西；清單外面寫 `listRowInsets` 沒有用，還沒有別的做法 | 有：`List` 自己留，但是會留錯：iOS 27.1 的模擬器，iPad 橫放只留 8，打開的 iPhone Duo 是 0（`layout-arrangement-ios-duo`）；27.3 的 iPad 也是 0 | 卡片貼著旁邊的圖，左右也不一樣寬。Apple 沒有寫這裡該多遠，是推導的：清單靠著頁面的邊時 iOS 給多少，這裡就給多少 | iOS 壞掉：iosfaults-list-beside-picture；實測：page-margin-left、page-margin-right；測試：testABarDoesNotMoveTheCards、testEachListHasItsOwnMargins |
| 比螢幕長一點的清單，最後一列下面 | `.segmentedBar` 和 `.filterBar` 多留一點，剛好讓清單停得住。清單夠長、放得下、或標題是小的時候，都不多留；橫放的 iPhone、按鈕排在旁邊那一欄的 iPhone Duo，iOS 把大標題也寫成小的 | 有：大標題收起不到一半，放開手就再打開，清單跟著退回去。標題下面固定的那一排，iOS 沒有算進去。iPhone Duo 往下捲時整條標題列都會收起來，小標題也一樣，但是清單不會跟著退回去 | 清單退回去，最後一列就留在搜尋欄後面，沒有辦法看 | iOS 壞掉：iosfaults-list-comes-back；測試：testLastRowCanBeSeen、testLargeTitleIsSmallOnAPhoneHeldSideways |
| 字比圖高，或名字旁有補充、下面又有字的一組列 | `.rows(.fromTop)`：從頂端排，見「一列的排法」 | 有：整列的中間 | 圖和列尾不會忽高忽低 | 使用者：一列的排法；實測：row-top-time；位置：跟「訊息」一樣，時間和箭頭在名字那一行（`messages-list`）。兩樣不同：「訊息」的圖在整列中間，我們的跟字的頂端切齊；「訊息」的箭頭對時間的中間，我們的對名字的中間，高1，因為有的列沒有時間，同一個清單的箭頭要一樣高 |
| 置中的列，字太長 | 用「…」截，截在哪裡、哪種清單才能截，見「一列的排法」 | 有：`Label`、`Toggle`、`LabeledContent` 一律折行，列跟著變高 | 折行以後字比圖高，圖和字就對不齊，也不再是置中的列。Apple 也只准在別處看得到全文時截（[Typography](https://developer.apple.com/design/human-interface-guidelines/typography)「Avoid truncating text in scrollable regions unless people can open a separate view to read the rest of the content」） | 使用者：一列的排法；測試：testCentredRowsCutTheirWords；位置：不放東西 |
| 自己排的列，裡面的距離 | 上面「誰到誰」的幾對；其他的不寫數字 | 沒有 | 跟 iOS 的列放在一起才對得齊 | 從 iOS 推導：[`UIListContentConfiguration.cell()`](https://developer.apple.com/documentation/uikit/uilistcontentconfiguration-swift.struct)。實測：row-name-note、sidebar-row-note、row-height-two-lines、row-height-one-line、row-picture-middle、row-picture-middle-one-line、row-text-to-switch、row-text-to-switch-lines、row-switch-to-edge |
| 浮在底部的東西離邊多遠 | 離兩邊和下緣一樣遠，時間和工具列在旁邊那一欄時，那一邊從那一欄算起：iPhone 和摺起的 iPhone Duo 28，橫放也是；iPad 和打開的 iPhone Duo 22，鍵盤打開時也是。iPhone 和摺起的 iPhone Duo 打字時，離鍵盤 16，兩邊跟頁面的卡片一樣寬：iPhone 16；摺起的 iPhone Duo 左邊 20，右邊到那一欄為止 | 沒有：「訊息」自己排的。系統給的都不是這個距離：`safeAreaBar` 不留，頁面的邊距是 16 或 20，iPad 的底部工具列離兩邊 10、離下緣 20，iPhone Duo 的離下緣 24 | 跟「訊息」一樣；iPhone 上也跟系統的橫條在同一條線上 | 從 iOS 推導：照「訊息」的輸入列，它做的是同一件事。iPad 的視窗很窄時也照 iPad，因為 iOS 的分頁列在那裡也比 iPhone 靠邊（模擬器的畫面：`tabbar-sidebar`）；窄視窗裡的「訊息」還沒有量過。實測：composer-rest-side、composer-rest-bottom、composer-sideways-bottom、composer-typing-side、composer-typing-start、composer-above-keyboard、floating-bottom、floating-side、floating-bottom-in-tabs |
| 底部有自己的東西的那一頁，收起下面的分頁列 | `.hidesTabBarAtBottom()`：只收那一頁的，回上一頁就回來。別的頁都不收 | 有：分頁列一直在，頁面自己的東西疊在它上面 | Apple 的規範只准面板蓋住分頁列，怕人忘了在哪一區。它自己的 app 在這種頁還是收起來：底部只有一排，都是這一頁的 | 從 iOS 推導：「照片」打開一張照片、「檔案」選取時，分頁列都換成那一頁的按鈕。寫字的一頁沒有圖可以比：有分頁的 app 只有「照片」的[共享相簿](https://support.apple.com/zh-tw/guide/iphone/iph10caf6f49/ios)有留言，是從打開的照片進去的，那一頁已經沒有分頁列；畫面：files-selected；實測：floating-bottom-in-tabs；測試：testFieldTakesThePlaceOfTheTabs；位置：跟「照片」一樣，在分頁列原來的地方（[圖](https://support.apple.com/zh-tw/guide/iphone/iph3d267610/ios)） |
| 鍵盤有沒有打開 | 這個東西下面的安全區比整個視窗的大，就算打開 | 沒有：SwiftUI 只給安全區，不說是誰佔的 | iPhone 上鍵盤打開時離邊的距離不一樣 | 從 iOS 推導：鍵盤會讓安全區變大（[`safeAreaInsets`](https://developer.apple.com/documentation/uikit/uiview/safeareainsets)）。實測：floating-bottom、composer-above-keyboard |
| 小按鈕按得到的範圍 | `.touchTarget()`：補到 44×44，看起來不變，旁邊的東西不會被推開 | 有：`.borderless` 只有字或符號本身那麼大；「訊息」的傳送鈕是 38×28，點在旁邊什麼都沒送出 | 手指按得到 | Apple 規範：[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)「a button needs a hit region of at least 44x44 pt」；實測：button-touch-height；測試：testTargetOfTextButton、testRetryOfLastRow、testFirstTouchSends、testButtonIsEasyToTouch、testStarsAreButtonsWithNames |
| 畫面自己變了 | 旁白主動說一次。留言沒送到、檔案上傳失敗、`.fieldError`、`.contentState` 自己會說。其他的都不會，後來才加上去的 `Notice` 也不會：在加它的那一行程式後面寫 `AccessibilityNotification.Announcement("無法同步借用紀錄").post()` | 沒有 | 看不到的人也要知道 | Apple 規範：[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)「Inform VoiceOver when visible content or layout changes occur」；模擬器量不到：測試聽不到旁白說的話；位置：不放東西 |
| 兩塊並排，iOS 26.0 到 27.0 | 寬大於高就左右排，不然上下排 | 沒有。27.1 才有 `ArrangementView` | 舊版也要能看 | Apple 規範：[`ArrangementView`](https://developer.apple.com/documentation/swiftui/arrangementview)「next to each other horizontally when someone is holding a device in landscape orientation or above and below each other when someone is holding a device in portrait orientation」；實測：arrangement-width、arrangement-height |

## 無障礙

- 看起來不到 44×44 的按鈕加 `.touchTarget()`（[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)）。列尾的按鈕自己就有。
- 用 `leading`、`trailing`，不用 left、right，從右到左的語言才會自動翻過來（[Right to left](https://developer.apple.com/design/human-interface-guidelines/right-to-left)）。
- 一段 `Text` 裡有符號，又可能只有數字時（「4.3」和星），加 [`.writingDirection(strategy: .layoutBased)`](https://developer.apple.com/documentation/swiftui/text/writingdirectionstrategy/layoutbased)。iOS 看字決定從哪一邊開始，數字和符號看不出來，就不會翻。

## 參考

- Apple：[iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo)
