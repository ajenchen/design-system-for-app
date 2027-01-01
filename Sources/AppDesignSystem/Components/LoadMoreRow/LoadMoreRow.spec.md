# LoadMoreRow

清單的最後一列：捲到就載入下一頁，失敗可以再試一次，載完就不見。層級：**原生加固定組法**：載入中是 `ContentStateRow` 的轉圈，沒載到是 News 清單最後那樣的字，下面是「捷徑」那樣的動作，加上什麼時候載入的規則。News 的清單也是往下捲才載入後面的，但是 SwiftUI 只有往下拉重新整理（`.refreshable`），沒有往後載入的零件。

## 何時不用

- 第一次載入整頁 → `ContentState`，或先畫出幾列假資料（`ItemRow` 的「載入中」；[Loading](https://developer.apple.com/design/human-interface-guidelines/loading)「consider showing placeholder text, graphics, or animations as content loads」）。
- 重新整理 → 見 Progress 規格的「選哪一種」。

## 怎麼用

```swift
List {
    ForEach(items) { ItemRow($0.name) }
    LoadMoreRow(hasMore: nextPage != nil) {
        let page = try await loadPage(nextPage)
        items += page.items
        nextPage = page.next
    }
}
```

放在清單最後一列，或最後一組的最後一列。有錯誤就往外丟，列自己會說沒載到，下面可以再試一次。

沒有網路時也往外丟，這裡一樣說「無法載入更多」。News 也不分原因：沒有網路時，清單最後說的是「server or network」有問題（`offline-news-start-end`）。捲走再捲回來，它自己會再載入一次。

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `loading`、`paging` | 往下看一份很長的清單，等後面的來 | News 的清單，最後說後面的沒來（`offline-news-start-end`）；正在載入後面的那個樣子沒有看過，所以轉圈看「健康」一區還沒好的時候（`health-profile`） | 載入下一頁；載完看得到就再載一頁；轉圈的那一列 | 「郵件」、Podcast、「訊息」、「地圖」 |
| `failed` | 後面的沒載到，再試一次 | News 沒有網路時，清單的最後（`offline-news-start-end`）；那裡沒有按鈕，所以按鈕看「捷徑」沒有網路時的「捷徑資料庫」（`offline-shortcuts-gallery`） | 沒載到的字；「再試一次」的位置 | [「照片」的「立即同步」](https://support.apple.com/zh-tw/101559)（說的是還沒同步，不是清單的後面）、「地圖」沒有網路時的搜尋（`offline-maps-search`） |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 載入下一頁 | 捲到最後一列就自動載入 | 有：News 的清單，沒有給 app 用的零件 | 筆數太多，伺服器一次只給一頁 | 從 iOS 推導：斷了網路再往下捲，News 前面的都在，最後寫後面的沒來，所以後面的是往下捲才載入的；那裡沒有「載入更多」這種按鈕（`offline-news-start-end`）；測試：testLoadsOnePageEachTime；位置：跟 News 一樣，在清單的最後（`offline-news-start-end`） |
| 載完看得到就再載一頁 | 先等新的列把這一列推走；一頁很短、推不走，就接著載，到推走或載完為止 | 沒有：News 什麼時候載入、一頁很短時怎麼做，從畫面上看不出來 | 不等會一頁接一頁載下去；推不走時人已經在清單的最後，也沒得捲，不接著載，後面的就永遠不來 | 從 iOS 推導：跟「載入下一頁」同一條，看得到最後一列就載。等的時間是 iOS 一次動畫的時間（`CATransaction.animationDuration()`）。每一頁有自己的一列，由它說自己在不在畫面上：[id](https://developer.apple.com/documentation/swiftui/view/id(_:))「When the proxy value specified by the `id` parameter changes, the identity of the view — for example, its state — is reset.」；測試：testLoadsOnePageEachTime、testShortPagesLoadUntilTheLast；位置：不放東西 |
| 捲走又捲回來，同一頁只載一次 | 捲走了繼續載；清單把那一列丟掉，還沒載好的就取消，由新的列再載 | 沒有：SwiftUI 沒有往後載入的零件，它的 `.task` 一捲走就取消 | 丟掉的列還在載，新的列又載，同一頁會出現兩次（`team-work-filter` 在 iPad 出現過） | 從 iOS 推導：跟 `.task` 一樣，畫面不在了就取消：[task](https://developer.apple.com/documentation/swiftui/view/task(name:priority:file:line:_:))「If the task doesn’t finish before SwiftUI removes the view or the view changes identity, SwiftUI cancels the task.」；測試：testLoadsPageOnceWhenRowComesBack；位置：不放東西 |
| 轉圈的那一列 | `ContentStateRow`：只有轉圈，旁白讀「正在載入項目」 | 沒有看過：News 的清單正在載入後面的時候，沒有錄到 | 跟別的地方載入中時同一種列 | 從 iOS 推導：見 `ContentState` 的「一區還沒好」；字是 iOS 自己的；測試：testWordsOfLoadMoreRow；位置：跟「健康」一樣，轉圈在列的正中間，旁邊沒有字（`health-profile`），由 `ContentStateRow` 排；News 和「地圖」整頁在等時，轉圈下面才有字（`loading-news-start-3`、`loading-maps-place-2`）。底色和高度是清單自己的：灰底是給整區都沒有內容的，這一區已經有了 |
| 沒載到的字 | 「無法載入更多」，在轉圈原來的地方：正中間（離畫面中間0），`headline`，一行高20.3，黑色，沒有圖示 | 有：News 自己排的，沒有給 app 用的零件；「捷徑」那裡是兩行的說明，高32.3 | 上面的內容都好好的，只有後面的沒來 | 從 iOS 推導：News 清單的最後是黑色的粗字「Feed Unavailable」，沒有圖示，下面一句一般粗細的字說晚點再試；我們有按鈕，不用那一句。它的字母跟下一句17的字一樣高（大寫12.0，`d` 13.0），只是比較粗，就是 `headline`；實測：loadmorerow-words-middle、loadmorerow-words-colour；字說出沒來的是後面的，照 [Writing](https://developer.apple.com/design/human-interface-guidelines/writing)「Something like “Unable to load content” is much clearer」；測試：testRetryOfLastRow；位置：跟 News 一樣，在正中間（`offline-news-start-end`） |
| 「再試一次」的位置 | 在字的下面，主色，一般粗細 | 有：「捷徑」沒有網路時，「打開設定」就在字的下面；News 沒有按鈕 | 這裡等人再試，要有得按，原因在 `ContentState` 的「失敗和離線的「再試一次」」 | 從 iOS 推導：「捷徑」的字和動作（`offline-shortcuts-gallery`）；實測：loadmorerow-action-gap；測試：testRetryOfLastRow；位置：跟「捷徑」一樣，在字的下面、正中間（`offline-shortcuts-gallery`） |
| 「再試一次」按得到的範圍 | 至少 44×44，樣子不變 | 有：只有文字那麼高 | Apple 規定按得到的範圍至少 44×44 | Apple 規範：[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)「a button needs a hit region of at least 44x44 pt」；測試：testRetryOfLastRow |

## 無障礙

- 載好時送出系統的「畫面有新東西」通知（[LayoutChanged](https://developer.apple.com/documentation/accessibility/accessibilitynotification/layoutchanged)），不另外說一句話。
