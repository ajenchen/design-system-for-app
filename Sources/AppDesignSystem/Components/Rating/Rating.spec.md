# Rating

一到五顆星：給評分，或顯示給了幾顆。層級：**自製**。App Store 和 Podcast 的頁面上有可以點的星，iOS 27 的「照片」用選單給星，但 iOS 沒有給 app 用的；Apple 的[評分元件](https://developer.apple.com/design/human-interface-guidelines/rating-indicators)只有 macOS 有。

## 什麼時候不用

- 請人給這個 app 評分 → 系統的 [`requestReview`](https://developer.apple.com/documentation/storekit/requestreviewaction)。

## 怎麼用

```swift
Rating("整體滿意度", value: $stars)      // 給評分，stars 是 Int?
Rating(4.3)                            // 顯示平均分：「4.3」和四顆星
Rating(4)                              // 顯示一個人給的：四顆星，沒有數字
ItemRow(item.name) { … } details: { Rating(4.3) }   // 清單裡，在名稱下面
```

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `give`、`longest`、`sheet`、`ios` | 給一件東西一到五顆星 | iOS 請人評 app 的視窗（`rating-ios`） | 給評分的星；星最大到多大；旁白 | — |
| `give`、`longest` | 知道正在給哪一件東西評分 | iOS 請人評 app 的視窗（`rating-ios`），名稱在星的上面 | 整個元件；名稱和星 | Podcast 的「[評分與評論](https://support.apple.com/zh-tw/guide/iphone/iphf4ff5843c/ios)」（星的旁邊沒有名稱）、App Store |
| `rows` | 看這件東西大家給幾分、一個人給幾分 | [App Store 裡一個 app 的頁面](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios) | 平均分的數字；平均分的數字放哪裡；顯示的星 | App Store Connect 的評論（沒給的是淡灰色的實心星） |
| `taking-back` | 收回給過的評分 | [「照片」的星級評分](https://support.apple.com/zh-tw/guide/iphone/c64zplz6wcgr/ios) | 移除評分 | Podcast 的「移除」 |

## 從 iOS 拿的

| 東西 | iOS 的來源 | 值 |
|---|---|---|
| 給評分的星 | iOS 請人給 app 評分的視窗（`rating-ios`）：主色，沒給的是空心；實測：rating-star-width、rating-star-gap | `title` 的 `star` 和 `star.fill`，`.imageScale(.small)`：寬24，相隔20 |
| 星最大到多大 | 同一個視窗：字放到最大，星只到 `accessibility4`，五顆還在同一行；實測：rating-star-width | 寬46。給和顯示都一樣 |
| 只有整顆 | Apple 的規則：[不顯示半顆，四捨五入成整顆](https://developer.apple.com/design/human-interface-guidelines/rating-indicators) | 照寫出來的那個數字：4.3 顯示四顆；4.46 寫「4.5」，所以五顆 |
| 平均分的數字 | App Store 的 app 頁面：一定寫數字，「4.2」（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)）；模擬器量不到：模擬器裡沒有 App Store | 一位小數，剛好整數也寫「4.0」；旁白讀「4.3顆星」。一個人給的本來就是整顆，不寫 |
| 名稱和星 | iOS 的[步進器](https://developer.apple.com/documentation/swiftui/stepper)：名稱在前，按得到的東西在列尾；測試：testStarsAreButtonsWithNames | 照「一列的排法」。名稱長就換行，不截斷；字很大時星在名稱下面 |
| 顯示的星 | App Store 的 app 頁面（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)）：灰色，沒給的是空心。放在 [`Text`](https://developer.apple.com/documentation/swiftui/text) 裡的符號，大小和顏色跟著字 | 跟著那一列的字：`ItemRow` 名稱下面的是灰字。App Store Connect 不一樣，沒給的是淡灰色的實心星；兩種都是 Apple 的，我們跟大家看得到的 App Store |
| 從右到左 | [Right to left](https://developer.apple.com/design/human-interface-guidelines/right-to-left)「Flip controls that show progress from one value to another.」 | 數字和星都從右邊開始，給和顯示都一樣 |
| 換星時的震動 | [`.sensoryFeedback(.selection)`](https://developer.apple.com/documentation/swiftui/sensoryfeedback/selection)「Indicates that a UI element’s values are changing」；模擬器量不到：模擬器不會震 | 系統的選取震動 |
| 移除評分 | 「照片」：[按住影像來更改、移除星級評分](https://support.apple.com/zh-tw/guide/iphone/c64zplz6wcgr/ios)；測試：testRatingCanBeTakenBack | 按住那一列，選「移除評分」（`star.slash`）；系統的 [`contextMenu`](https://developer.apple.com/documentation/swiftui/view/contextmenu(menuitems:))。沒給過、停用時沒有選單 |
| 停用 | 系統的按鈕，[`.disabled`](https://developer.apple.com/documentation/swiftui/view/disabled(_:)) | 星變淡，名稱不變 |
| 旁白 | iOS 請人給 app 評分的視窗（`rating-ios`）：每顆星是一個按鈕，自己有名稱；測試：testStarsAreButtonsWithNames | 「4顆星」，給了的讀「已選取」；「移除評分」是每顆星的動作 |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 整個元件 | 清單的一列：名稱離卡片的邊20，後面是五顆星，可以給，也可以只顯示 | 沒有給 app 用的。[`requestReview`](https://developer.apple.com/documentation/storekit/requestreviewaction) 是一個視窗，字離視窗的邊31；那裡的星只能評整個 app，一年最多問3次 | 要評的是產品裡的東西，例如借回來的器材 | Apple 規範：[Podcast](https://support.apple.com/zh-tw/guide/iphone/iphf4ff5843c/ios)「點一下星星來從 1 到 5 評分」；實測：rating-star-gap；測試：testStarsAreButtonsWithNames；位置：跟 iOS 請人評分的視窗（`rating-ios`）不一樣，那裡只問一件事，字在上面，星在下面中間；我們一列問一件事，星在名稱後面，跟 iOS 放開關的地方一樣（`toggle-settings`） |
| 平均分的數字放哪裡 | 寫在星前面，大小和顏色跟名稱下面那一行的灰字一樣，也從那裡開始。字最大時一行放不下，星到下一行，數字跟星一樣停在 `accessibility4` | 有：App Store 的 app 頁面，沒有給別的 app 用 | 清單裡一列只有這一行可以放 | 從 iOS 推導：App Store 的 app 頁面先寫「4.2」，後面才是星（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)）；字高：那張圖的「4.2」高16.3、星高12.6，我們跟旁邊的灰字一樣大，數字高10.7、星高15.7；模擬器量不到：模擬器裡沒有 App Store；位置：跟 App Store 的 app 頁面不一樣，那裡是一欄一件事，數字在上，星在下 |
