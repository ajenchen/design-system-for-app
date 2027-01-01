# Comment

看得到同一件東西的人，在它下面寫給大家看的一則留言，還有寫留言的輸入列。層級：**自製**。iOS 沒有給 app 用的留言元件；裡面的頭像、選單、輸入框、玻璃都是系統的或本庫的。

## 怎麼用

- `Comment`：清單裡的一則留言。
- `CommentThread`：一則留言和它的回覆，一條線把頭像連起來。
- `CommentComposer`：最下面的輸入列。
- `replyThread(item:thread:)`：正在回覆的那一則，和它的回覆。

```swift
List {
    ForEach(threads) { thread in
        CommentThread(thread.comments) { comment in
            Comment(comment.text, by: comment.author, at: comment.date, status: status(of: comment)) {
                Button("編輯", systemImage: "pencil") { edited = comment.id }
                Button("拷貝", systemImage: "document.on.document") { … }
                Divider()
                Button("刪除", systemImage: "trash", role: .destructive) { … }
            }
            .disabled(edited != nil && edited != comment.id)
        }
    }
}
.replyThread(item: $answered) { thread in
    CommentThread(thread.comments) { Comment($0.text, by: $0.author, at: $0.date) }
}
.safeAreaPadding(.bottom)
.scrollDismissesKeyboard(.interactively)
.safeAreaBar(edge: .bottom) {
    CommentComposer(text: $draft, isReply: answered != nil) { send() } buttons: { AddPhotosMenu(…) }
        .disabled(edited != nil)
}
```

| 狀態 | 畫面 |
|---|---|
| `.posted` | 名字後面是時間，每一種狀態都是。照片放在 `attachments:`，在字的上面 |
| `.sending` | 留言下面寫「傳送中」 |
| `.edited(earlier:)` | 留言下面寫「已編輯」。給了之前的版本，它就是藍色的按鈕：點了，之前的版本出現在上面，按鈕變成「隱藏編輯」；沒給就是灰色的字 |
| `.failed(retry:)` | 留言下面寫紅色的「尚未送達」，「⋯」換成紅色驚嘆號：點了有「再試一次」，下面是原來選單裡的那幾項 |
| `.editing(_:earlier:send:cancel:)` | 字放進輸入欄，前面是叉叉，後面是勾勾。之前就改過的，下面還是有「已編輯」 |

## 規則

| 規則 | 依據 |
|---|---|
| 每一則都可以回覆、拷貝；自己的還可以編輯、刪除。不能做的不放 | 回覆：[Pages](https://support.apple.com/zh-tw/guide/pages-iphone/tancde3b34f/ios)「點一下註解底部的「回覆」，輸入你的回覆，然後點一下「完成」。」，沒有分是誰的註解；不放：[Context menus](https://developer.apple.com/design/human-interface-guidelines/context-menus)「Hide unavailable menu items, don’t dim them.」 |
| 選單有兩個入口：「⋯」和長按整則 | 「⋯」：[Pages](https://support.apple.com/zh-tw/guide/pages-iphone/tancde3b34f/ios)「編輯你的回覆：點一下你想編輯的回覆旁邊的」「動作」按鈕；長按：[「照片」](https://support.apple.com/zh-tw/guide/iphone/iph10caf6f49/ios)「請按住留言，然後點一下「編輯」或「刪除」」 |
| 刪除：整則不見，不留一句話。有回覆的，回覆也一起刪除；回覆可以單獨刪除 | [Pages](https://support.apple.com/zh-tw/guide/pages-iphone/tancde3b34f/ios)「若有人回覆註解，此動作會刪除整個對話。」；[「照片」](https://support.apple.com/zh-tw/guide/iphone/iph10caf6f49/ios)「刪除的所有項目都會從你和所有成員裝置上的共享相簿中自動移除。」 |
| 還原得了就直接刪除，見 `Undo.spec.md`；還原不了才先問，會一起刪除幾則回覆也寫出來 | [Alerts](https://developer.apple.com/design/human-interface-guidelines/alerts)「In comparison, when people take an uncommon destructive action that they can’t undo, it’s important to display an alert in case they initiated the action accidentally.」；用哪一種見 Alert 規格的「選哪一種」（`contacts-delete`） |
| 按傳送以後，留言馬上出現在串裡，輸入列清空 | 「訊息」（`conversation-sent`） |
| 沒送到的留在原位，字不會不見 | [「訊息」沒有送達](https://support.apple.com/zh-tw/118433)「紅色驚嘆號，並出現「尚未送達」提示」 |
| 沒寫字也沒附件時，沒有傳送鈕；Return 是換行 | 「訊息」（`conversation-rest`、`conversation-lines-3`） |

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `thread`、`photos` | 看大家對這件東西說了什麼 | [「訊息」的群組對話](https://support.apple.com/zh-tw/guide/iphone/iph6c75e9c87/ios)和對話列表（`people-messages`）。使用者看留言時拿「訊息」來比（2026-12-31）：「我看訊息編輯時是直接出現一個輸入框前面是x後面是勾勾欸」「如果用原本的送出留言輸入框進行編輯呢？是否也有類似的設計？」 | 一則留言的排法；一串的線；一串的線穿過列和列中間；有幾則回覆；名字粗體，時間灰色；送出去的照片；好幾張照片；最大的五種字級 | [Pages 的「註解」](https://support.apple.com/zh-tw/guide/pages-iphone/tancde3b34f/ios)和[「照片」共享相簿的「留言」](https://support.apple.com/zh-tw/guide/iphone/iph10caf6f49/ios)（都是對一件東西說話；跟它們哪裡不一樣，見下面的「一則留言的每一樣」和「看過，沒有拿的」）、App Store Connect 的評論 |
| `menu` | 對一則留言做一件事：編輯、刪除、拷貝、回覆 | [Pages 的「註解」](https://support.apple.com/zh-tw/guide/pages-iphone/tancde3b34f/ios)每一則旁邊的「動作」按鈕：編輯，回覆的還有刪除（註解自己的「刪除」在註解底部）；「訊息」長按一則的選單（`conversation-menu`）：拷貝和回覆 | 每一則後面的「⋯」；從「⋯」打開的選單；選單裡的那幾項 | [「照片」共享相簿的「留言」](https://support.apple.com/zh-tw/guide/iphone/iph10caf6f49/ios)（長按，只有編輯和刪除） |
| `answering` | 回覆其中一則 | [「訊息」的內文回覆](https://support.apple.com/zh-tw/guide/iphone/iph82fb73ba3/ios) | 回覆；回覆的頁面；開始回覆或編輯 | Pages 的「註解」（整串共用一個「回覆」）、「照片」共享相簿的「留言」（沒有回覆一則的） |
| `thread` | 寫留言時叫某一個人來看 | [「訊息」裡提到一個人](https://support.apple.com/zh-tw/guide/iphone/iph82fb73ba3/ios) | 提到的人 | 備忘錄的「@」 |
| `states` | 我的話沒送到，再送一次 | [「訊息」的「尚未送達」](https://support.apple.com/zh-tw/118433)（`conversation-sent`） | 紅色驚嘆號和問的方式；狀態寫在留言的下面；沒送達時的「⋯」 | Pages、「照片」、App Store Connect |
| `editing`、`versions` | 改掉自己寫錯的話，也看得到原來寫什麼 | [「訊息」的「編輯」](https://support.apple.com/zh-tw/guide/iphone/iphe67195653/ios) | 編輯；之前的版本；正在編輯的留言；編輯時，其他的留言和輸入列；沒有字時的勾勾 | Pages |
| `composer`、`sending`、`empty`、`typing`、`long` | 寫一則新的留言 | 「訊息」的輸入欄（`conversation-rest`、`conversation-lines-3`） | 剛送的那一則一直看得到；打字時，輸入列的位置；沒在打字時，輸入列的位置；輸入列的高和圓角；輸入列長到多高；最新的一則到輸入列；正在寫的那一行一直看得到；輸入列的字；旁邊的圓鈕；傳送鈕；傳送鈕按得到的範圍；圓鈕和傳送鈕裡的符號；輸入列；輸入列裡的照片 | 「照片」共享相簿的「留言」、Pages 的「註解」（寫好按「完成」，沒有傳送鈕） |
| `composer` | 傳送前，拿掉加錯的照片 | 「訊息」的輸入欄（`conversation-photo`） | 輸入列裡照片上的叉叉 | [Pages 的「註解」](https://support.apple.com/zh-tw/guide/pages-iphone/tancde3b34f/ios)和「照片」共享相簿的「留言」（沒有寫可以加照片） |

## 從 iOS 拿的

| 東西 | iOS 的來源 | 值 |
|---|---|---|
| 回覆 | [「訊息」的內文回覆](https://support.apple.com/zh-tw/guide/iphone/iph82fb73ba3/ios)「若要回到主對話，請點一下模糊背景」；頁面上的圖：那一串在模糊的背景上，輸入欄寫「回覆」，右上角是叉叉 | 系統的模糊（`.regularMaterial`）和關閉鈕（`Button(role: .close)`） |
| 一串的線 | [「訊息」的群組對話](https://support.apple.com/zh-tw/guide/iphone/iph6c75e9c87/ios)「群組聊天」的圖，左邊把頭像連起來的灰線；模擬器量不到：模擬器的「訊息」沒有群組對話，數字從這張圖量（1點是1.107點陣） | 每一則都從同一個地方開始，頭像一樣大；線寬4，離頭像5，穿過每一個頭像，跟別人的泡泡一樣灰（`secondarySystemFill`） |
| 提到的人 | [「訊息」](https://support.apple.com/zh-tw/guide/iphone/iph82fb73ba3/ios)的圖，說明是「對話中的另一名成員被提及，所以其名稱顯示為粗體」 | 只有名字，粗體，沒有「@」：`inlinePresentationIntent = .stronglyEmphasized` |
| 之前的版本 | [「訊息」](https://support.apple.com/zh-tw/105083)「點一下目前訊息下方的「已編輯」字樣，顯示之前的訊息」和頁面上的圖；測試：testEditedShowsWhatWasThereBefore；模擬器量不到：模擬器的「訊息」選單沒有「編輯」（`conversation-menu`），數字從同一頁的圖量 | 在現在的字上面，最舊的最上面，剩一半深，兩個版本之間4；按鈕是藍色半粗的 `caption2` |
| 編輯 | [「訊息」編輯已傳送的訊息](https://support.apple.com/zh-tw/guide/iphone/iphe67195653/ios)「傳送編輯項目」「取消編輯」；圖的說明「除了編輯中的特定文字訊息，對話的其餘部分顏色較淡」；模擬器量不到：模擬器的「訊息」選單沒有「編輯」（`conversation-menu`），數字從同一頁的圖量 | 字放在輸入欄裡，跟寫新留言的是同一個：高、圓角、玻璃都一樣。叉叉在最前面，跟別則的頭像同一條中線（[群組對話](https://support.apple.com/zh-tw/guide/iphone/iph6c75e9c87/ios)的圖裡，大小不一樣的頭像也是），勾勾在最後面：直徑38，符號20，離輸入欄12；輸入欄有好幾行時，在它的正中間 |
| 紅色驚嘆號和問的方式 | [「訊息」沒有送達](https://support.apple.com/zh-tw/118433)「點一下 紅色驚嘆號，然後點一下「再試一次」」；頁面上的圖：驚嘆號是「尚未送達」四個字的一半寬；測試：testMarkAsksToTryAgain | `exclamationmark.circle`，`.imageScale(.large)`，寬21；`confirmationDialog` |
| 用詞 | iOS 自己的字；測試：testWordsOfComment | 「尚未送達」「再試一次」「傳送中」「已編輯」「隱藏編輯」「回覆」「傳送回覆」「取消編輯」「傳送編輯項目」 |
| 送出去的照片 | 「訊息」（`photo-messages-sent`）；實測：comment-photo-width、comment-photo-corner、comment-photo-gap | 在字的上面，離字4。只有一張：照自己的比例，最寬252.67，圓角20 |
| 狀態寫在留言的下面 | 「訊息」的「已送達」（`conversation-sent`）；實測：comment-state-height、comment-state-colour、comment-state-gap | `caption2`，高13.33，灰色，離上面的字或照片6 |
| 名字粗體，時間灰色 | 「訊息」的對話列表（`people-messages`）；實測：comment-name-height、comment-time-height、comment-time-colour | `headline`、`subheadline` |
| 每一則後面的「⋯」 | [Pages 的「註解」](https://support.apple.com/zh-tw/guide/pages-iphone/tancde3b34f/ios)，每一則註解和回覆的旁邊都有，頁面上的圖是灰色的三個點；模擬器量不到：模擬器裡沒有 Pages | 跟時間一樣灰（`secondaryLabel`）；放在哪裡見 Layout 規格的「一列的排法」 |
| 選單裡的那幾項 | 「訊息」長按一則的選單：「拷貝」（`conversation-menu`），[「回覆」](https://support.apple.com/zh-tw/guide/iphone/iph82fb73ba3/ios)「按住要回覆的訊息泡泡，然後點一下「回覆」」；[Pages 的「註解」](https://support.apple.com/zh-tw/guide/pages-iphone/tancde3b34f/ios)「點一下「編輯回覆」」「刪除回覆」 | 誰的留言有哪幾項，見「規則」 |
| 打字時，輸入列的位置 | 「訊息」；實測：composer-typing-side、composer-above-keyboard | 手機上離兩邊和鍵盤都是 16，其他的見下一列 |
| 沒在打字時，輸入列的位置 | 「訊息」；實測：composer-rest-side、composer-rest-bottom | 見 Layout 規格的「浮在底部的東西離邊多遠」。有分頁的 app，這一頁收起分頁列，見 TabBar 規格 |
| 最新的一則到輸入列 | 「訊息」（`conversation-sent`）：「已送達」離輸入列16.7 | 清單加 `.safeAreaPadding(.bottom)`，捲到最新的一則時，距離由 iOS 留；沒加會貼在輸入列上。加 `.scrollDismissesKeyboard(.interactively)`，往下捲就把鍵盤推下去：[interactively](https://developer.apple.com/documentation/swiftui/scrolldismisseskeyboardmode/interactively)「People can dismiss the keyboard by scrolling it off the display」 |
| 輸入列的高和圓角 | 「訊息」；實測：composer-height、composer-corner | 寫一行字時高 40，圓角 20 |
| 輸入列長到多高 | 「訊息」（`conversation-lines-16`）；測試：testFieldForACommentGrows | 到標題下面為止，由 `safeAreaBar` 排，再多就在裡面捲 |
| 輸入列的底 | [Liquid Glass](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views)「to custom components to make them react to touch and pointer interactions」 | `.glassEffect(.regular.interactive())` |
| 輸入列的字 | 「訊息」；實測：composer-text-start、composer-three-lines | `body`，[行距](https://developer.apple.com/documentation/swiftui/font/leading)用 `.tight`，一行20；離左邊17.33，寫三行時輸入列高80 |
| 旁邊的圓鈕 | 「訊息」的加號；實測：composer-button-size、composer-button-gap | 40，字級再大也一樣；離輸入列 12，對齊最後一行字 |
| 傳送鈕 | 「訊息」；實測：composer-send-width、composer-send-height、composer-send-side、composer-send-bottom | 寬 38、高 28，離右邊和下緣 6，字級再大也一樣；對齊最後一行字 |
| 沒有字時的勾勾 | iOS 停用的圓鈕，「檔案」的「更多」（`files-select`）；那裡沒有：「訊息」[編輯的圖](https://support.apple.com/zh-tw/guide/iphone/iphe67195653/ios)都有字，模擬器的「訊息」選單沒有「編輯」（`conversation-menu`）；實測：disabled-words | 符號用 `Color.primary.tertiary`，沒有藍底 |
| 輸入列裡照片上的叉叉 | 「訊息」輸入欄裡的照片（`conversation-photo`）；實測：attachment-remove-size、attachment-remove-place | 在照片的右上角裡面：`xmark.circle.fill`，18，裡面的叉寬7.33，叉的中心在照片中心上方63.5，加 `.touchTarget()` |
| 圓鈕和傳送鈕裡的符號 | 「訊息」；實測：composer-button-symbol、composer-send-symbol | 一樣大 |

## 一則留言的每一樣

iOS 裡對一件東西說話的地方有兩個：[Pages 的「註解」](https://support.apple.com/zh-tw/guide/pages-iphone/tancde3b34f/ios)和[「照片」共享相簿的「留言」](https://support.apple.com/zh-tw/guide/iphone/iph10caf6f49/ios)。Apple 寫了怎麼用，頁面上沒有它們的圖；模擬器量不到：模擬器裡沒有 Pages，共享相簿要登入帳號。「註解」長怎樣，看的是[別人在2020年拍的畫面](https://www.idownloadblog.com/2020/05/15/use-comments-pages-numbers-keynote/)，數字也從那裡量（1點是2個像素），現在的 Pages 可能已經不一樣。「留言」找不到畫面，只有 Apple 寫的那幾句。

| 東西 | 我們的 | Pages 的「註解」 | 共享相簿的「留言」 | 哪裡不一樣，為什麼 | 依據 |
|---|---|---|---|---|---|
| 泡泡 | 沒有 | 沒有 | 沒有寫 | 一樣 | [Pages 的「註解」](https://support.apple.com/zh-tw/guide/pages-iphone/tancde3b34f/ios)；「訊息」有泡泡的是對話，對話列表沒有（`people-messages`） |
| 頭像 | 45，在名字前面 | 沒有頭像 | 沒有寫 | 好幾個人輪流說話，一眼就要認得是誰；一串的線也靠它連起來 | 從 iOS 推導：「訊息」的對話列表也靠頭像認人（`people-messages`）；實測：avatar-row-size、item-row-picture-to-name |
| 名字 | `headline`，黑色，在第一行 | 一樣大、一樣粗，也在第一行；顏色跟註解的顏色一樣 | 沒有寫 | 顏色不拿：有頭像，不用再靠顏色分是誰說的 | 「訊息」的對話列表；實測：comment-name-height |
| 時間放在哪裡 | 見 Layout 規格的「一列的排法」 | 字的下面 | 沒有寫 | 字的下面已經有「傳送中」「已編輯」「尚未送達」，也是灰色的小字，時間再放那裡就分不清楚 | 從 iOS 推導：「訊息」的對話列表也把時間放在名字旁邊（`people-messages`）；實測：row-top-time |
| 時間怎麼寫 | `subheadline`，灰色；日子和幾點，「今天 上午8:42」 | 也是灰色的小字；寫多久以前（57分鐘前），日子和幾點在選單裡 | 沒有寫 | 不用點開選單，就知道是什麼時候說的 | 從 iOS 推導：「訊息」的對話寫的也是日子和幾點，「今天清晨5:03」（`conversation-failed`）；實測：comment-time-height、comment-time-colour |
| 字 | `body`，黑色，在名字下面，全部寫出來 | 一樣 | 沒有寫 | 一樣 | [Pages 的「註解」](https://support.apple.com/zh-tw/guide/pages-iphone/tancde3b34f/ios)；[Typography](https://developer.apple.com/design/human-interface-guidelines/typography)的 Body 也是17；模擬器量不到：模擬器裡沒有 Pages |
| 「⋯」 | 灰色，每一則都有，放在哪裡見 Layout 規格的「一列的排法」；按住整則也會打開 | 也是灰色，每一則註解和回覆都有，跟名字同一行 | 沒有寫有按鈕，按住那一則 | 兩個地方的做法都有 | [Pages 的「註解」](https://support.apple.com/zh-tw/guide/pages-iphone/tancde3b34f/ios)「點一下你想編輯的回覆旁邊的」「動作」按鈕；[「照片」共享相簿的「留言」](https://support.apple.com/zh-tw/guide/iphone/iph10caf6f49/ios)「請按住留言，然後點一下「編輯」或「刪除」」；模擬器量不到：模擬器裡沒有 Pages |
| 回覆 | 接在下面，不往右縮，一條線把頭像連起來 | 接在下面，往右縮15 | 沒有寫可以回覆一則 | 頭像已經佔了61，再往右縮，字更窄 | [「訊息」的群組對話](https://support.apple.com/zh-tw/guide/iphone/iph6c75e9c87/ios)的圖，那一串沒有往右縮，左邊一條線；模擬器量不到：模擬器的「訊息」沒有群組對話 |
| 兩則中間 | 一條線，從字的左邊開始 | 註解和回覆中間一條線，從最左邊開始 | 沒有寫 | 線由 `List` 畫，iOS 的列前面有圖時都是這樣 | 「訊息」的對話列表（`people-messages`），從哪裡開始由 `List` 排 |
| 底 | 頁面裡的一張卡片，跟別的段落一樣；全部的留言往下排 | 從下面打開的面板，一次看一則註解和它的回覆 | 沒有寫 | 留言是頁面的一段，不用打開就看得到 | 從 iOS 推導：卡片是 `List` 自己的，見 Layout 規格的「左右邊距」；實測：item-row-margin |
| 距離 | 頭像到文字16，名字到內容4；兩行的上緣差24.3 | 兩行的上緣差28.5，字離面板的邊16 | 沒有寫 | 16和4是 iOS 給所有清單的，字級變大也跟著變 | [`imageToTextPadding`](https://developer.apple.com/documentation/uikit/uilistcontentconfiguration-swift.struct/imagetotextpadding)、[`textToSecondaryTextVerticalPadding`](https://developer.apple.com/documentation/uikit/uilistcontentconfiguration-swift.struct/texttosecondarytextverticalpadding)；實測：row-name-note、item-row-picture-to-name |
| 字長的時候 | 頭像、名字、時間、「⋯」都留在最上面 | 名字和「⋯」也在最上面 | 沒有寫 | 一樣 | 使用者：一列的排法 |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 一則留言的排法 | 跟對話列表的一列一樣：頭像45，名字粗體，時間在同一行，字在下面，沒有泡泡。一定靠上，見 Layout 規格的「一列的排法」。在卡片裡，左右離螢幕36，頭像到文字16，名字到內容4；一串的線離卡片40.5 | 有：「訊息」的對話裡，名字是泡泡上面的灰色小字，每一則都有泡泡，自己的靠右邊，頭像25和33，離螢幕20和16，一串的線離螢幕29.8；對話列表沒有卡片，頭像離螢幕26、到文字12（到筆畫13），線離螢幕16，最後面是箭頭 | 留言是頁面裡的一段清單，不是整頁的對話；時間和按鈕每一則都要看得到，點一則也不換頁 | 從 iOS 推導：「訊息」的對話列表（`people-messages`）和 Pages 的「註解」，每一樣見上面的「一則留言的每一樣」；字長時一定靠上，使用者：一列的排法；實測：row-name-note；位置：跟「訊息」的對話列表一樣，頭像在前面，時間在名字那一行的右邊，內容在下面（`people-messages`） |
| 從「⋯」打開的選單 | 頁面不變暗；放在哪裡由 iOS 從按鈕算，離螢幕右邊23 | 有：「訊息」只能長按，頁面變暗，離螢幕右邊16 | 看得到的按鈕，不用猜要長按 | 從 iOS 推導：[Pages 的「註解」](https://support.apple.com/zh-tw/guide/pages-iphone/tancde3b34f/ios)也是點旁邊的按鈕；模擬器量不到：模擬器裡沒有 Pages；位置：跟「訊息」不一樣，`Menu` 從按鈕的地方打開，「訊息」從被長按的那一則打開（`conversation-menu`） |
| 有幾則回覆 | 不寫，回覆全部接在下面 | 有：[「訊息」的群組對話](https://support.apple.com/zh-tw/guide/iphone/iph6c75e9c87/ios)在被回覆的那一則下面寫藍色的「7則回覆」，點了才看到那一串 | 留言少，不用點開就看得到 | 從 iOS 推導：「訊息」點開以後的[那一串](https://support.apple.com/zh-tw/guide/iphone/iph82fb73ba3/ios)，全部接在下面，沒有寫幾則；模擬器量不到：模擬器的「訊息」沒有群組對話；位置：不放東西 |
| 好幾張照片 | 一樣大的正方形並排，圓角20 | 有：「訊息」疊在一起或排成一疊，要滑才看得到下一張 | 一次看得到全部，才知道要點哪一張 | 從 iOS 推導：[`GridItem(.adaptive)`](https://developer.apple.com/documentation/swiftui/griditem/size-swift.enum/adaptive(minimum:maximum:))，見 Attachment 規格的「照片並排（留言裡）」；位置：跟「訊息」一樣，在字的上面（`photo-messages-sent`） |
| 送到了 | 不寫 | 有：「訊息」在最後一則下面寫「已送達」 | 出現在串裡就是送到了，沒送到才寫 | Apple 規範：[Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback)「because people typically expect their action or task to succeed, they only need to know when it doesn’t」；位置：不放東西 |
| 「尚未送達」的顏色 | `ColorToken.errorText` | 有：系統紅 | 錯誤的顏色全部同一個 | 使用者：狀態色 |
| 回覆的頁面 | 那一串還是清單的列，不是泡泡；頭像之間沒有線，跟「訊息」一樣。整串放得下就從最上面開始；放不下時，最新的一則停在輸入列上面，正在回覆的那一則在它上面，放得下就一起看得到；鍵盤出來、輸入列長高也一樣 | 沒有給別的 app 用；`List` 一直從最上面開始，最新的幾則在輸入列和鍵盤後面 | 跟原來的留言同一個樣子；寫的時候看得到在回什麼 | 從 iOS 推導：「訊息」的內文回覆，和最新的一則停在輸入列上面（`conversation-sent`）；測試：testAnsweringOpensTheKeyboard、testNewestReplyStandsAboveTheField；模擬器量不到：模擬器的「訊息」選單沒有「回覆」（`conversation-menu`）；位置：跟「訊息」一樣，輸入列在最下面，關閉鈕在右上角（[內文回覆](https://support.apple.com/zh-tw/guide/iphone/iph82fb73ba3/ios)） |
| 正在編輯的留言 | 名字和時間留在原來的地方，變淡；輸入欄在下面，跟兩顆按鈕一起佔整列的寬：叉叉離卡片23.5，勾勾20。範例的字只有一行，勾勾離「已編輯」8.3 | 有：「訊息」，沒有寫是誰的；沒有卡片，叉叉離螢幕11.4，勾勾11.9；圖裡的字有好幾行，勾勾在輸入欄的正中間，離「已編輯」39.9 | 知道改的是誰、什麼時候的那一則 | 從 iOS 推導：「訊息」[編輯的圖](https://support.apple.com/zh-tw/guide/iphone/iphe67195653/ios)；測試：testChangingACommentOpensTheKeyboard、testCheckmarkIsNotCoveredAtTheLargestText、testChangedCommentIsNotCoveredWhenThePhoneTurns；模擬器量不到：模擬器的「訊息」選單沒有「編輯」（`conversation-menu`）；位置：跟「訊息」一樣，叉叉在最前面、勾勾在最後面，照片在輸入欄的上面，「已編輯」在下面（[編輯的圖](https://support.apple.com/zh-tw/guide/iphone/iphe67195653/ios)） |
| 沒送達時的「⋯」 | 換成驚嘆號，點了有「再試一次」，下面是原來選單裡的那幾項。範例的字只有一行，驚嘆號比字高24.3，離下面的「尚未送達」31 | 有：「訊息」的驚嘆號，點了只有「再試一次」；跟泡泡的正中間差0，離「尚未送達」16.4 | 名字後面一直只有一顆，每一則後面的間距才都一樣 | 從 iOS 推導：「訊息」[沒有送達](https://support.apple.com/zh-tw/118433)的圖，字的旁邊只有一顆；測試：testMarkAsksToTryAgain；位置：跟「訊息」不一樣，我們在「⋯」的地方，字的旁邊沒有放按鈕的地方 |
| 編輯時，其他的留言和輸入列 | 整則變淡，剩一半（跟 `.secondary` 對 `.primary` 一樣），照片也是；正在編輯的那一則，輸入欄和兩顆按鈕以外的也是。輸入列留在原來的地方，不能用；寫到一半的字還在裡面 | 有：「訊息」，沒有寫多淡 | 知道現在改的是哪一則 | 從 iOS 推導：「訊息」[編輯的圖](https://support.apple.com/zh-tw/guide/iphone/iphe67195653/ios)裡，加號剩57%，輸入欄的字、「已送達」剩46%到63%（跟 `conversation-sent` 比）；測試：testNewCommentWaitsWhileAnotherIsChanged；模擬器量不到：模擬器的「訊息」選單沒有「編輯」（`conversation-menu`）；位置：不放東西 |
| 最大的五種字級 | 頭像和一串的線都不畫 | 沒有 | 字才有整個寬度 | 從 iOS 推導：「訊息」的對話列表也不畫頭像，每一列從同一個地方開始（`people-messages-largest`）；測試：testLargestText、testLargestTextHasTheWholeWidth；位置：跟「訊息」的對話列表一樣，時間在名字下面，每一行從同一個地方開始（`people-messages-largest`） |
| 沒有送達 | 旁白主動說一次 | 沒有 | 畫面變了，看不到的人也要知道 | Apple 規範：[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)「Inform VoiceOver when visible content or layout changes occur」；模擬器量不到：測試聽不到旁白說的話 |
| 輸入列 | 寫字的地方、附件和傳送鈕放在同一塊玻璃裡 | 有：「訊息」，但是沒有給別的 app 用 | 樣子和位置都照「訊息」，見上一節。底部工具列代替不了：`TextField` 放在兩顆按鈕中間會不見 | 從 iOS 推導：「訊息」的輸入列，玻璃是 `glassEffect(_:in:)`；實測：composer-height、composer-corner、composer-send-side |
| 傳送鈕按得到的範圍 | 至少 44×44，樣子不變 | 有：只有看得到的那麼大，38×28。點在旁邊，碰到的是輸入欄，什麼都沒送出 | 手指按得到 | Apple 規範：[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)「a button needs a hit region of at least 44x44 pt」；測試：testFirstTouchSends |
| 輸入列裡的照片 | 高155，寬照自己的比例，直的也是，一排才整齊；離輸入列的邊6.67，圓角12。放不下就往旁邊捲；跟文字之間一條線，粗0.33，字離照片19.3。照片和字一起往上捲，正在寫的那一行一直看得到 | 有：「訊息」自己排的，沒有給 app 用的零件；線粗1，字離照片19.6 | 跟「訊息」一樣；線是系統的 `Divider`，粗細由它決定 | 從 iOS 推導：「訊息」輸入欄裡的照片（`conversation-photo`）；實測：attachment-photo-height、attachment-photo-edge；測試：testLineBelowPhotosIsNotCoveredWhenThePhoneTurns |
| 剛送的那一則一直看得到 | 送出時頁面捲到那一則（`.onChange` 裡 `scrollTo(id, anchor: .bottom)`），之後由元件留在輸入列上面：送到了、沒送到、再試一次都一樣。有人自己捲走，就留在那個人要看的地方 | 有：「訊息」，沒有給 app 用的。「傳送中」不見時那一列變矮，iPhone Duo 就把頁面的標題放回清單上面，把剛送的那一則推到輸入列後面 | 送出的人要看得到送了什麼、送到了沒有 | 從 iOS 推導：「訊息」剛送的那一則停在輸入列上面（`conversation-sent`）；測試：testSentCommentStaysAboveTheField；位置：跟「訊息」一樣，最新的一則在輸入列上面（`conversation-sent`） |
| 正在寫的那一行一直看得到 | 用 TextEditor 規格的 `.staysInSight()`：編輯留言時，輸入欄長高、鍵盤打開或轉動手機，清單自己捲到看得到整個輸入欄；放不下就看得到正在寫的那一行 | 沒有：`List` 不會跟著捲，輸入欄會被鍵盤蓋住 | 寫下去的字和勾勾不能在鍵盤後面。做法靠什麼，見 TextEditor 規格的「跟著正在寫的那一行」 | 從 iOS 推導：「訊息」正在寫的那一行一直看得到（`conversation-lines-16`）；測試：testChangedCommentIsNotCoveredWhenThePhoneTurns、testLineBelowPhotosIsNotCoveredWhenThePhoneTurns；位置：不放東西 |
| 一串的線穿過列和列中間 | 線從一則的頭像畫到下一則的頭像，中間不斷 | 沒有：SwiftUI 不說列的內容離列的邊多遠 | 做法靠 `List` 的列是 `UICollectionViewCell`，Apple 沒有寫明；哪天不是了，線只畫到字的上下緣，兩則中間會斷開，別的不變 | 從 iOS 推導：[「訊息」的群組對話](https://support.apple.com/zh-tw/guide/iphone/iph6c75e9c87/ios)的圖，線不斷；模擬器量不到：模擬器的「訊息」沒有群組對話；位置：跟「訊息」一樣，在頭像的正中間（[圖](https://support.apple.com/zh-tw/guide/iphone/iph6c75e9c87/ios)） |
| 開始回覆或編輯 | 鍵盤自動打開 | 沒有給別的 app 用 | 下一步就是寫字 | 從 iOS 推導：「訊息」點「回覆」或「編輯」就直接打字；測試：testAnsweringOpensTheKeyboard、testChangingACommentOpensTheKeyboard；位置：不放東西 |

## 看過，沒有拿的

| 哪裡 | 它怎麼做 | 為什麼不拿 |
|---|---|---|
| [Pages 的「註解」](https://support.apple.com/zh-tw/guide/pages-iphone/tancde3b34f/ios) | 「回覆」是整串共用的按鈕，寫好按「完成」 | 回覆照「訊息」，有輸入列和傳送鈕 |
| [「照片」共享相簿的「留言」](https://support.apple.com/zh-tw/guide/iphone/iph10caf6f49/ios) | 可以用表情符號回應 | 沒有做表情符號回應 |

## 無障礙

- 每則留言的「誰、什麼時候」是標題，可以一則一則跳（[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)「Support the VoiceOver rotor when possible.」）。
- 「⋯」讀「許家禾的留言選項」，傳送鈕在回覆時讀「傳送回覆」（同一頁「Provide alternative labels for all key interface elements.」）。
- 那一串在頁面前面時，旁白只聽得到那一串，後面的頁面聽不到。測試：testOnlyTheThreadIsSpoken。
