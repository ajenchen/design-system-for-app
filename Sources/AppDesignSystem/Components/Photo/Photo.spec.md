# Photo

一張圖片。層級：**原生加固定組法**：系統的 [`AsyncImage`](https://developer.apple.com/documentation/swiftui/asyncimage)，加上不會變的外框。`AsyncImage` 載入前後大小會變，空的位置只有一塊灰，也沒有「沒有照片」和「再試一次」，沒載到以後也不會再載。

## 什麼時候不用

- 圖示 → [SF Symbols](https://developer.apple.com/design/human-interface-guidelines/image-views)。
- 好幾張，點開來看 → 見 Gallery，用[快速查看](https://developer.apple.com/documentation/quicklook)。

## 怎麼用

```swift
Photo("木工坊的工作桌", url: workshop.photoURL, aspectRatio: 4 / 3)
Photo(nil, url: workshop.photoURL, aspectRatio: 16 / 9)              // 旁邊的字已經說了是什麼
Photo("露營說明會的海報", url: posterURL, aspectRatio: nil, contentMode: .fit)  // 看整張，一點都不能少
ItemRow(workshop.name) { Photo(nil, url: url, aspectRatio: 1).frame(width: 64) }  // 標題旁邊，圓角小一點
NavigationLink(value: place) { Photo(nil, url: url, aspectRatio: 1, name: place.name).photoInButton() }  // 格子
ScrollView {                                                         // 鋪滿頁首，到螢幕的最上面，按鈕浮在照片上
    Photo("星空", url: url, aspectRatio: 4 / 3, isRounded: false).backgroundExtensionEffect()
}
.ignoresSafeArea(edges: .top)
```

## 狀態

| 狀態 | 樣子 |
|---|---|
| 載入中、沒有照片（`nil`） | 淡灰的底，灰色的照片符號由 `overlay` 排在正中間，跟「地圖」一樣（`unreachable-maps-place-3-below-1`）。兩種看起來一樣，旁白會說是哪一種。人沒有照片不用這個，用 Avatar |
| 圖片來了 | [`AsyncImage`](https://developer.apple.com/documentation/swiftui/asyncimage) 直接換成圖片。外框一樣大，下面的字不會跳 |
| 沒載到，自己一張 | 空的位置的底，上面是 [`ContentUnavailableView`](https://developer.apple.com/documentation/swiftui/contentunavailableview)：三角形、「無法載入照片」和「再試一次」。放不下三角形時，例如 iPhone 上兩張一排，就只有字和按鈕 |
| 沒載到，在 `ItemRow`、按鈕裡，或放不下字 | 就是空的位置，跟「地圖」一樣（`unreachable-maps-place-3-below-1`）。測試：testFailedPhotoStaysEmptyWhereItsWordsDoNotFit |

## 長寬比

寫圖片本來的比例，才裁得最少。iPhone 的相機拍 [1:1、4:3、16:9 三種](https://support.apple.com/guide/iphone/set-up-your-shot-iph3dc593597/ios)，直的是 `3 / 4` 和 `9 / 16`；別的比例也可以。[`.fill`](https://developer.apple.com/documentation/swiftui/contentmode) 裁滿外框，`.fit` 完整顯示。

## 規則

- 在 `ItemRow` 裡，圖片到標題跟「聯絡人」一樣遠；實測：photo-row-name、photo-row-lines。
- 鋪滿頁首的照片從螢幕的最上面開始，返回和別的按鈕浮在上面，跟 Apple Invites 的活動一樣（[第三張圖](https://apps.apple.com/app/id6472498645)）：整頁的 `ScrollView` 加 [`.ignoresSafeArea(edges: .top)`](https://developer.apple.com/documentation/swiftui/view/ignoressafearea(_:edges:))。依據是 [Layout](https://developer.apple.com/design/human-interface-guidelines/layout)「For full-screen background content, be sure to extend it underneath sidebars, toolbars, and tab bars to fit the entire screen or window.」。
- 在清單裡自己一組時加 [`.listRowInsets(EdgeInsets())`](https://developer.apple.com/documentation/swiftui/view/listrowinsets(_:))：iOS 會把它裁成那一組的圓角（`sharelink-toolbar`）。
- 要打開東西時，整張放進 `Button` 或 `NavigationLink`，[不加手勢](https://developer.apple.com/design/human-interface-guidelines/image-views)。裡面的圖片加 `.photoInButton()`，沒載到時才不會出現按鈕裡的按鈕。
- 靠圖片認的東西，用[一般的格子](https://developer.apple.com/design/human-interface-guidelines/collections)：`LazyVGrid` 裡放正方形的 `Photo`，給 `name:`，名稱就寫在圖片上，跟「照片」的「相簿」一樣。一排幾格只給最小的寬，`GridItem(.adaptive(minimum: 130), spacing: 8)`，寬的畫面（`horizontalSizeClass == .regular`）用 `GridItem(.adaptive(minimum: 165), spacing: 10)`。iPhone 上一排兩格，直拿的 iPad 和打開橫拿的 iPhone Duo 一排四格，跟「相簿」一樣，別的寬度放得下幾格就幾格，例如 Duo 直拿時三格；實測：photo-grid-width、photo-grid-width-ipad、photo-name-left。字很大時都用 `minimum: 288`：iPhone 上一排一格，打開橫拿的 iPhone Duo 一排兩格，也跟「照片」一樣；實測：photo-grid-width-largest。iPad 的「照片」字很大時是四格，我們的名稱比較長，跟 Duo 一樣排兩格。
- 要登入才看得到的圖片：在外層加 [`.asyncImageURLSession(session)`](https://developer.apple.com/documentation/swiftui/view/asyncimageurlsession(_:))，iOS 27 才有。iOS 26 沒有這個，`AsyncImage` 只用共用的 `URLSession`，所以要給不用登入就打得開的網址，不然就是「無法載入照片」。

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `states`、`ratios` | 看一張照片，還沒來時知道會有 | 「地圖」裡地點的照片（`unreachable-maps-place-3-below-1`、`maps-place`） | 外框；空的位置；圓角 | — |
| `states` | 自己一張的照片沒載到，再試一次 | 沒有找到 | 沒載到，自己一張 | 「地圖」（沒來的照片一直是空的位置，不說，`unreachable-maps-place-3-below-1`）、News（標題旁邊的圖一直是一塊灰，不說）、「郵件」（整封信的上面一句話和「[載入內容](https://support.apple.com/zh-tw/102289)」）、「照片」（還在 iCloud 的照片下載不了時，那個畫面沒有人看過） |
| `whole` | 看整張，一點都不能少 | 「照片」裡[打開的一張照片](https://support.apple.com/zh-tw/guide/iphone/iph3d267610/ios) | `.fit`；圓角 | — |
| `edges` | 一打開就看見這是什麼活動 | [Apple Invites 的活動](https://apps.apple.com/app/id6472498645) | 從螢幕的最上面開始；圓角 | 「地圖」（照片在名稱和按鈕下面，不碰到螢幕邊） |
| `grid` | 靠照片找一個地方、一本相簿 | [「照片」的「相簿」](https://support.apple.com/zh-tw/guide/iphone/iphc0fc668ab/ios)（`photos-collections-albums`） | 名稱在圖片上 | 「檔案」的檔案夾（打開檔案夾，不是照片） |
| `row` | 從標題旁邊的小圖認出是哪一件 | [「音樂」的播放列表](https://support.apple.com/zh-tw/guide/iphone/iph850be8527/ios) | 標題旁邊的圓角 | [Podcast 的「繼續播放」](https://apps.apple.com/tw/app/id525463029)（不是一列一列的，圖大一點）、提醒事項（照片在標題下面）、分享畫面（要送出去的東西） |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 外框 | 照寫好的比例先佔好位置，多的裁掉 | 有：沒寫 `.frame` 的 `AsyncImage`，圖來了就變成檔案的大小 | 圖片來的時候，下面的字不會跳 | 從 iOS 推導：[AsyncImage](https://developer.apple.com/documentation/swiftui/asyncimage) 的範例也先給外框；「地圖」的照片還沒來時，位置已經一樣大（`unreachable-maps-place-3-later`、`maps-place`）；測試：testWordsBelowAPhotoStayInPlace；位置：不放東西 |
| 空的位置 | `tertiarySystemFill` 的底，正中間是 `photo.fill.on.rectangle.fill`，`systemGray3`，寬是短邊的四分之一 | 有：`AsyncImage` 只有一塊灰 | 看得出這裡是放照片的，不是壞了 | 從 iOS 推導：「地圖」裡沒來的照片，底171、符號42×34（`unreachable-maps-place-3-below-1`）；模擬器量不到：位置的資料裡沒有那個符號，它的大小是從圖量的；位置：跟「地圖」一樣，在正中間（`unreachable-maps-place-3-below-1`） |
| 圓角 | 跟清單的一組一樣圓。碰到螢幕邊的（`isRounded: false`）、完整顯示的是直角 | 沒有：`Image` 是直角。Apple 的 app 自己加 | 跟旁邊的清單、別的 app 裡的照片一樣 | 從 iOS 推導：「地圖」裡地點的照片跟清單的一組一樣圓（`maps-place`）；「照片」裡打開的一張照片（[圖](https://support.apple.com/zh-tw/guide/iphone/iph3d267610/ios)）和 Apple Invites 的活動，照片碰到螢幕邊，沒有圓角（[第三張圖](https://apps.apple.com/app/id6472498645)）；實測：photo-corner |
| 標題旁邊的圓角 | 放在 `ItemRow` 裡是4，圖多大都一樣 | 沒有：`Image` 是直角。Apple 的 app 自己加 | 小圖用大照片的圓角，四個角會少掉很多 | 從 iOS 推導：「音樂」的播放列表，圖寬66，圓角4到5（[圖](https://support.apple.com/zh-tw/guide/iphone/iph850be8527/ios)，1點只有1.1個像素，看不出是哪一個）；Podcast 的「繼續播放」，圖寬90，圓角4（[第一張圖](https://apps.apple.com/tw/app/id525463029)，1點是2.49個像素），所以是4，不照大小變；模擬器量不到：模擬器裡沒有「音樂」和 Podcast；位置：不放東西 |
| 名稱在圖片上 | 白字，在左下角，要幾行就幾行；圖片從中間往下變暗，名稱有幾行都一樣；外面一圈很淡的陰影 | 沒有給 app 用的。「照片」的「相簿」自己畫 | 格子裡只看圖片就找得到，名稱不佔另一行 | 從 iOS 推導：「照片」的「相簿」，還沒有照片的也一樣（`photos-collections-albums`、`photos-collections-standard`）；[Image views](https://developer.apple.com/design/human-interface-guidelines/image-views)「consider ways to make the text object stand out, like adding a text shadow or background layer」；實測：photo-name-left、photo-name-bottom；模擬器量不到：「照片」的圖和陰影每一點顏色都不一樣，字高、圓角和陰影是看圖對的；位置：跟「照片」的「相簿」一樣，在圖片的左下角（`photos-collections-albums`） |
| 「增加對比」時，圖片上的名稱 | 後面多一層54%的黑，跟圖片一樣寬，上下各比名稱多11 | 沒有給 app 用的。「照片」這時候跟平常一樣，沒有多一層（打開橫拿的 iPhone Duo） | 平常照「照片」的樣子，淡的圖片上，白字不到4.5:1 | Apple 規範：[Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)「If your app doesn’t provide this minimum contrast by default, ensure it at least provides a higher contrast color scheme when the system setting Increase Contrast is turned on.」；54%是從那一頁的4.5:1算的：圖片全白時，黑到53.5%，白字就有4.5:1；測試：testNameOnAPhotoCanBeReadWithIncreasedContrast |
| 沒載到，自己一張 | 我們決定的：說出沒載到，放在照片的位置裡，後面是空的位置的灰底，三角形，「無法載入照片」和「再試一次」；放不下三角形就不放它，字和按鈕留著 | 有：圖示、標題和按鈕的大小、顏色、距離是 `ContentUnavailableView` 的。`AsyncImage` 和「地圖」不說沒載到，空的位置一直留著（`unreachable-maps-place-3-below-1`） | 看得出不會來了，也能再試一次 | Apple 規範：[ContentUnavailableView](https://developer.apple.com/documentation/swiftui/contentunavailableview)「It is recommended to use ContentUnavailableView in situations where a view’s content cannot be displayed. That could be caused by a network error, a list without items, a search that returns no results etc.」；[AsyncImage](https://developer.apple.com/documentation/swiftui/asyncimage/init(url:scale:content:placeholder:))「If the load operation fails, SwiftUI continues to display the placeholder. To be able to display a different view on a load error, use the init(url:scale:transaction:content:) initializer instead.」；大小、顏色和距離跟只有 iOS 的頁面一樣：實測：photo-failed-symbol、photo-failed-words、photo-failed-action、photo-failed-action-width、photo-failed-action-colour；字是「照片」的：測試：testWordsOfPhoto；測試：testWordsBelowAPhotoStayInPlace、testFailedPhotoStaysEmptyWhereItsWordsDoNotFit |
| 沒載到，再載一次 | 離開畫面再回來時，自己再載一次；沒有網路、或載到一半斷掉的，網路一回來就再載一次，用 ContentState 的 `onNetworkReturn` | 有：離開再回來時，iOS 27.3 的 `AsyncImage` 自己會再載，我們就不載第二次。網路回來時它不會載，一直空著 | 小的照片沒有「再試一次」，不這樣就沒有辦法了 | 從 iOS 推導：[AsyncImage](https://developer.apple.com/documentation/swiftui/asyncimage)「This view uses the shared URLSession instance to load an image from a URL that you specify, and then display it.」，所以從頭打開的一頁本來就會再載一次；測試：testFailedPhotoLoadsAgainWhenItComesBack、testFailedPhotoLoadsAgainWhenThePageComesBack；哪些錯誤要等網路：testWhatWaitsForTheNetwork；網路回來的那一次是 ContentState 的測試看的，不是用照片：testLoadsWhenNetworkIsBack；位置：不放東西 |

## 無障礙

- `description` [寫圖片裡有什麼](https://developer.apple.com/design/human-interface-guidelines/voiceover)。旁邊的字已經說了，或只是裝飾 → 給 `nil`，旁白跳過。沒載到時還是會說「無法載入照片」，因為空的位置看不出來；自己一張的，先說是哪一張（`description`），再說「無法載入照片」和「再試一次」。測試：testFailedPhotoStaysEmptyWhereItsWordsDoNotFit
- 打開「智慧型反相」時，照片、臉和縮圖維持原來的顏色，不變成負片；縮寫和符號跟介面一起反（[accessibilityIgnoresInvertColors](https://developer.apple.com/documentation/uikit/uiview/accessibilityignoresinvertcolors)「this behavior can have a destructive impact on images and videos」）
