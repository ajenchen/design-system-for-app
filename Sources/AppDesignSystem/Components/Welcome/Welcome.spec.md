# Welcome

第一次打開 app 時說清楚它能做什麼，更新後說多了什麼。層級：**原生加固定組法**：系統的面板、文字、符號和大按鈕。iOS 自己的 app 第一次打開都是同一頁，但是沒有給 app 用的元件，所以照著量、固定下來。

## 什麼時候

| 情況 | 做法 | 依據 |
|---|---|---|
| 第一個畫面自己就看得懂 | 不要歡迎畫面，直接開始用 | Onboarding：「Ideally, people can understand your app or game simply by experiencing it」 |
| 第一次打開，光看第一個畫面還不懂 | 一個 `WelcomePage` | Onboarding：「design a brief, enjoyable experience that doesn’t require people to memorize a lot of information」 |
| 更新後多了使用者用得到的事 | 同一個 `WelcomePage` | 模擬器的畫面：`welcome-calendar` |
| 教某一顆按鈕怎麼用 | 見 `Tip.spec.md` | Onboarding：「Consider providing a collection of context-specific tips instead of a single onboarding flow」 |
| 開機畫面 | 不放標誌和廣告 | Launching：「don’t include logos or other branding elements unless they’re a fixed part of your app’s first screen」 |
| 請人評分 | 不在這裡 | Ratings and reviews：「Avoid asking for a rating on first launch or during onboarding」 |

## 怎麼用

```swift
.sheet(isPresented: $isFirstStart) {
    WelcomePage("歡迎使用「社區中心」") {
        WelcomePoint("先看哪裡借得到", systemImage: "shippingbox.fill", message: "七個櫃台的器材都在這裡，預約好再出門。")
        WelcomePoint("快到期會提醒你", systemImage: "bell.fill", message: "不用自己記日期，忙不過來也可以延長。")
    } action: {
        Button("繼續") { isFirstStart = false }
    }
}
```

| 要決定的事 | 規則 | 依據 |
|---|---|---|
| 登入、權限、偏好 | 等用到再問 | Onboarding：「Postpone nonessential setup flows or customization steps」 |
| 條款全文 | 不放 | Onboarding：「Avoid displaying licensing details within your onboarding flow」 |
| 標題 | 第一次：「歡迎使用「社區中心」」。更新後：「「社區中心」的新功能」。還要一句話才說得清楚時加 `message` | 模擬器的畫面：`welcome-reminders`、`welcome-calendar` |
| 重點 | 說這個 app 能做什麼，不教 iOS 怎麼用。一到三個 | Onboarding：「they don’t need to learn how to use the system or the device」；模擬器的畫面：`welcome-reminders`、`welcome-shortcuts` |
| 圖示 | 用填滿的那一個（`.fill`），沒有填滿的才用線條的。五個 app 的十一個符號裡八個是填滿的 | 模擬器的畫面：`welcome-reminders`、`welcome-news`、`welcome-fitness` |
| 圖示的顏色 | 預設是主色；重點各自屬於一個分類時，用 `.tint` 給那個分類的顏色 | 使用者：主色、分類色 |
| 按鈕 | 只有一顆「繼續」，不用寫樣式和大小 | 模擬器的畫面：`welcome-reminders` |
| 請人登入 | 同一頁，登入的方式在說明下面，最下面沒有按鈕：`WelcomePage(_:message:ways:)`，見 SignIn 規格的「登入方式放在哪裡」 | 模擬器的畫面：`signin-account`；實測：signin-message-way、signin-way-way、signin-ways-width |
| 跟人要權限之前 | 上面一張圖，標題和一句話放中間：`WelcomePage(_:message:picture:action:)`，見 `PermissionRequest.spec.md` | 模擬器的畫面：`permission-notifications`；實測：permission-title-top、permission-title-sentence、permission-title-middle |
| 出現幾次 | 一次。之後在「設定」的「關於」找得到：「使用說明」和「新功能」，見 `Settings.spec.md` | Onboarding：「If you let people skip the tutorial when they first launch your app or game, don’t present it again on subsequent launches, but make sure it’s easy for people to find if they want to view it later. For example, you could make the tutorial available in a help, account, or settings area within your app or game」 |

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `first-start`、`longest` | 第一次打開，知道這個 app 能做什麼 | 「提醒事項」、News 和「健身」歡迎人的那一頁（`welcome-reminders`、`welcome-news`、`welcome-fitness`） | 整個元件；標題；重點的名字和說明；左右；按鈕到面板的下緣；看得到內容的地方到按鈕；面板上緣到標題；標題到第一個重點；重點到重點；重點的符號；重點的字；按鈕；最大字級的按鈕 | — |
| `whats-new` | 更新後，知道多了什麼 | 「行事曆」和「捷徑」的「新功能」那一頁（`welcome-calendar`、`welcome-shortcuts`） | 標題下面那一句 | — |

## 從 iOS 拿的

「提醒事項」、「行事曆」、「捷徑」、「健身」和 News 第一次打開的那一頁是同一頁：

| 東西 | iOS 的來源 | 值 |
|---|---|---|
| 標題 | 「提醒事項」、News 和「健身」的第一頁；實測：welcome-title-height | `title2` 粗體，靠左。News 把它寫成兩行，再大一級 |
| 標題下面那一句 | 「行事曆的新功能」；實測：welcome-title-message、welcome-message-point | `title2`，灰色，緊接著標題 |
| 重點的名字和說明 | 「提醒事項」、News 和「健身」的第一頁；實測：welcome-point-height | `headline`，和灰色的 `body`，行距跟同一段字一樣 |
| 左右 | 「提醒事項」、News 和「健身」的第一頁；登入 Apple 帳號的那一頁；實測：welcome-side | 38。寬的面板是88：iPhone 和 iPad 上寬402和580的面板是38，iPad 上寬624的（`welcome-reminders`）和 iPhone Duo 上寬653的（`signin-account`）是88。從多寬開始算寬，見下面「不是 iOS 給的」 |
| 按鈕到面板的下緣 | 「提醒事項」、News 和「健身」的第一頁；實測：welcome-button-below | 38 |
| 看得到內容的地方到按鈕 | 「提醒事項」、News 和「健身」的第一頁；實測：welcome-content-button | 24 |
| 面板上緣到標題 | 「提醒事項」、News 和「健身」的第一頁，iPhone 和 iPad 都是；實測：welcome-top | 面板高度的 9%：iPhone 上是 73 |
| 標題到第一個重點 | 「提醒事項」、News 和「健身」的第一頁；實測：welcome-title-point | 26 |
| 重點到重點 | 「提醒事項」、News 和「健身」的第一頁；實測：welcome-point-point | 22 |
| 重點的符號 | 「提醒事項」、News 和「健身」的第一頁；實測：welcome-symbol-size、welcome-symbol-left、welcome-symbol-top | 放進40的正方形，離重點的左邊4、上緣2，由 `UIImageView` 縮放：每個符號留著自己周圍的空白，看得到的部分是30到36，例如報紙寬33，離重點的左邊7.67、上緣6.33（最大字級寬92.67，都離14）。正方形對著前兩行，跟著字級放大 |
| 重點的字 | 「提醒事項」、News 和「健身」的第一頁；實測：welcome-text-left、welcome-text-left-largest | 在符號右邊，每一種字級都是。字的左邊都對齊 |
| 按鈕 | 系統的 `.glassProminent`；「提醒事項」、News 和「健身」的第一頁；實測：welcome-button-width、welcome-button-middle | 大的，離中線 0，字半粗。iPad 上寬 326。iPhone 上左右至少留 38，最寬 400：直拿是 326，打開的 iPhone Duo 是 400（「健身」在那裡不是面板，是 326）。橫拿的沒有量過，照這樣算是 400 |
| 最大字級的按鈕 | 「提醒事項」、News 和「健身」的第一頁；實測：welcome-points-button | 跟在最後一個重點後面 24，一起捲動 |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 整個元件 | 標題、重點和按鈕固定的位置和距離 | 沒有：它自己的 app 都有這一頁，但是不給別的 app 用 | 第一次打開時，跟 iOS 自己的 app 看起來一樣 | 從 iOS 推導：「提醒事項」第一次打開的那一頁；實測：welcome-side、welcome-top、welcome-title-height、welcome-title-message、welcome-title-point、welcome-message-point、welcome-point-height、welcome-point-point、welcome-symbol-size、welcome-symbol-left、welcome-symbol-top、welcome-text-left、welcome-content-button、welcome-points-button、welcome-button-width、welcome-button-middle、welcome-button-below；位置：跟「提醒事項」一樣，標題在上、重點在中、按鈕在下（`welcome-reminders`） |
| 打開時捲軸閃一下 | 內容比面板長的時候才有，問權限和登入的那一頁也是 | 沒有：`ScrollView` 打開時不閃，要自己加 `.scrollIndicatorsFlash(onAppear: true)`；「提醒事項」的那一頁有沒有閃，沒有量過 | 最大字級時，一行字可能剛好停在面板的下緣，看不出下面還有按鈕 | Apple 規範：[flashScrollIndicators()](https://developer.apple.com/documentation/uikit/uiscrollview/flashscrollindicators())「You should call this method whenever you bring the scroll view to front.」；模擬器量不到：捲軸只閃一瞬間，靜止的圖拍不到；位置：不放東西 |
| 從多寬開始是寬的面板 | 600：窄的左右38，寬的88 | 沒有：量到的面板寬402、580、624、653，前兩個左右是38，後兩個是88，中間的寬度沒有看到 | 要選一個寬度來換 | 從 iOS 推導：580和624的中間；實測：welcome-side；位置：左右由 iOS 量來的38和88決定，600只決定用哪一個 |
| 從多矮開始是矮的面板 | 720：有圖的那一頁，圖到標題在矮的面板是16，標題從 46.5% 開始；高的32，從 48% | 沒有：量到的面板高641、802、840，第一個是16，後兩個是32，中間的高度沒有看到 | 要選一個高度來換 | 從 iOS 推導：641和802的中間；實測：permission-title-top；位置：圖到標題由 iOS 量來的16和32決定，720只決定用哪一個 |

iOS 自己那一頁的按鈕比系統的大按鈕高一點點，是 app 拿不到的按鈕：iOS 的52，系統的大按鈕50，`.extraLarge` 也是50。我們用系統的大按鈕，不照著畫；「提醒事項」問通知之前的那一頁也是這一顆。

## 參考

- Apple：[Onboarding](https://developer.apple.com/design/human-interface-guidelines/onboarding)、[Launching](https://developer.apple.com/design/human-interface-guidelines/launching)、[Ratings and reviews](https://developer.apple.com/design/human-interface-guidelines/ratings-and-reviews)
