# ChangeHistory

誰在什麼時候改了什麼。層級：**自製**。iOS 沒有給 app 用的紀錄；外框是系統 `List` 的 `Section`，一筆照 iPhone 上 [Pages 的「活動」](https://support.apple.com/zh-tw/guide/pages-iphone/tan985ba6c07/ios)：好幾個人改同一份文件，誰改了什麼。

## 怎麼用

- `ChangeHistory`：全部的紀錄，一天一段。
- `ChangeRow`：一筆紀錄。
- `FieldChange`：一個欄位改了什麼。

```swift
List {
    ChangeHistory(changes, date: \.date) { change in
        ChangeRow([
            FieldChange("狀態", from: "可借用", to: "借出中"),
            FieldChange("幫忙的人", added: ["林以澄"], removed: ["許家禾"]),
        ], by: change.author, at: change.date)
    }
}
```

| 發生的事 | 寫法 | 名字後面的字 |
|---|---|---|
| 改了欄位 | `FieldChange("狀態", from: "可借用", to: "借出中")` | 將狀態從「可借用」改為「借出中」 |
| 原本沒有值，或現在沒有值 | `from: nil` 或 `to: nil` | 將歸還日從「未設定」改為「2027年3月12日」 |
| 人或標籤多了、少了 | `FieldChange(_:added:removed:)` | 將林以澄加入幫忙的人、將許家禾從幫忙的人中移除 |
| 整段的文字，或不是改欄位的事 | `ChangeRow("編輯了使用說明", by: …, at: …)` | 就是那一句 |

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `days`、`members`、`longest` | 看誰在什麼時候改了什麼 | [Pages 的「活動」](https://support.apple.com/zh-tw/guide/pages-iphone/tan985ba6c07/ios) | 一天一段，最新的在最上面；頭像；誰改了什麼；幾點；一筆的排法 | 「家庭」的動作記錄（裝置做了什麼） |
| `fields` | 看一個欄位從什麼改成什麼 | 沒有找到 | 一次改好幾個欄位 | Pages、備忘錄、「照片」、App Store Connect |

## 從 iOS 拿的

| 東西 | iOS 的來源 | 值 |
|---|---|---|
| 用詞 | iOS 自己的字；測試：testWordsOfChangeHistory | 「未設定」「要將所有交易記錄從%@改為%@嗎？」「將%@從「喜好項目」中移除」 |
| 一天一段，最新的在最上面 | [Pages 的「活動」](https://support.apple.com/zh-tw/guide/pages-iphone/tan985ba6c07/ios)「最近的編輯和註解會先出現」，圖裡的標題是「今天」；測試：testHistoryStartsWithTheNewest | 標題寫日期，由 `Section` 排；列裡只寫幾點 |
| 頭像 | Pages 的「活動」，見 Avatar 規格的「修改紀錄的旁邊」；模擬器量不到：模擬器裡沒有 Pages | 36 |
| 誰改了什麼 | [Pages 的「活動」](https://support.apple.com/zh-tw/guide/pages-iphone/tan985ba6c07/ios)的圖，一個字23.4點陣；模擬器量不到：模擬器裡沒有 Pages | `.subheadline`，寫成一句：名字半粗、`.primary`，後面 `.secondary`。兩段中間照語言：中文連著寫，英文空一格 |
| 幾點 | [Pages 的「活動」](https://support.apple.com/zh-tw/guide/pages-iphone/tan985ba6c07/ios)的圖，在那一句的下面，數字高13.5點陣；模擬器量不到：模擬器裡沒有 Pages | `.caption`、`.secondary` |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 一筆的排法 | 頭像對前兩行，字再長也不動，見 Layout 規格的「一列的排法」。在卡片裡的距離跟其他清單一樣：卡片離螢幕16，頭像離卡片邊20，到看得到的字16.5，下面離卡片邊15，幾點離卡片下緣17；兩筆之間的線由 `List` 畫，從字開始 | 有：Pages 的頭像在一句話和幾點的中間；卡片離螢幕26，頭像離卡片邊7，到字7，下面離卡片邊10，幾點離卡片下緣8.5；線從頭像開始 | 一句話常常要兩行，一次也可能改好幾個欄位；放在清單裡，跟同一個 app 的其他清單從同一條線開始 | 從 iOS 推導：距離是 `List` 自己的；使用者：一列的排法；實測：changehistory-picture-left；位置：跟 Pages 的「活動」一樣，頭像在前面，幾點在下面（[圖](https://support.apple.com/zh-tw/guide/pages-iphone/tan985ba6c07/ios)） |
| 一次改好幾個欄位 | 一個欄位一行，名字只寫一次 | 沒有。Pages 收起來，按箭頭才看得到 | 不用打開也看得懂 | 從 iOS 推導：Pages 的[活動](https://support.apple.com/zh-tw/guide/pages-iphone/tan985ba6c07/ios)「點一下顯示箭頭來查看更多詳細的更動，例如一位參與者在多個不同位置所做的編輯。」；測試：testWordsOfChangeHistory；模擬器量不到：模擬器裡沒有 Pages；位置：跟 Pages 的「活動」不一樣，那裡一筆寫的是頁面上的位置，這裡寫的是欄位的新舊值，直接寫出來 |

## 無障礙

- 旁白把一筆讀成一句：誰改了什麼、幾點（[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)「Specify how elements are grouped, ordered, or linked.」）。
