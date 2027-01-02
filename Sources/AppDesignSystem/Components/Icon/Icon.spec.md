# Icon

圖示。層級：**原生**，全部用 Apple 的 SF Symbols：`Label(_:systemImage:)`、`Button(_:systemImage:)`、`Image(systemName:)`，不包一層。

同一件事用同一個符號（[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)「Try to associate familiar actions with familiar icons」）。

## 對照表

### Apple 的標準圖示

表裡沒有的動作，先到 Apple 那一頁找。常用的動作 Apple 都定好了（[Icons](https://developer.apple.com/design/human-interface-guidelines/icons)「For icons to represent common actions in Menus, Toolbars, Buttons, and other places in interfaces across Apple platforms, you can use these SF Symbols」）：

| 意思 | 符號 | 意思 | 符號 |
|---|---|---|---|
| 新增 | `plus` | 重新命名 | `pencil` |
| 完成、儲存 | `checkmark` | 取消、關閉 | `xmark` |
| 刪除 | `trash` | 還原 | `arrow.uturn.backward` |
| 拷貝 | `document.on.document` | 複製 | `plus.square.on.square` |
| 搜尋 | `magnifyingglass` | 過濾條件 | `line.3.horizontal.decrease` |
| 選取 | `checkmark.circle` | 更多 | `ellipsis` |
| 搬移、檔案夾 | `folder` | 列印 | `printer` |
| 分享、輸出 | `square.and.arrow.up` | 日期 | `calendar` |
| 帳號 | `person.crop.circle` | | |

帳號放在本來就是圓形的地方（標題列的按鈕、`Avatar`），用沒有圓圈的實心，跟「健康」右上角的「個人檔案」一樣（模擬器的畫面：`health-steps-card`）：按鈕寫 `person.fill`；`Avatar` 寫 `person`，它會自己換成實心。

### iOS 的旁白讀的就是這個意思

iOS 自己給每個符號一個名字，測試：testNamesOfSymbols。

| 意思 | 符號 | 意思 | 符號 |
|---|---|---|---|
| 喜好項目 | `star` | 移除喜好項目 | `star.slash` |
| 通知 | `bell` | 關閉通知 | `bell.slash` |
| 回覆 | `arrowshape.turn.up.backward` | 連結 | `link` |
| 列表 | `list.bullet` | 標示為已讀 | `envelope.open` |

### 其他的

Apple 沒有指定的，從 SF Symbols 挑一個，挑了就一直用它（[Icons](https://developer.apple.com/design/human-interface-guidelines/icons)「you can choose symbols from the SF Symbols app, using them as-is」）。

| 意思 | 符號 | 意思 | 符號 |
|---|---|---|---|
| 編輯 | `pencil` | 移除 | `minus.circle` |
| 清掉、拿掉 | `xmark.circle.fill` | 重新整理、再試一次 | `arrow.clockwise` |
| 回報問題 | `exclamationmark.bubble` | 傳送 | `arrow.up` |
| 拍照 | `camera` | 加入行事曆、預約 | `calendar.badge.plus` |
| 加人、指派 | `person.badge.plus` | 播放 | `play.fill` |
| 暫停 | `pause.fill` | 項目符號列表 | `list.bullet` |
| 很多人 | `person.2` | 候補 | `person.badge.clock` |
| 時間、紀錄 | `clock` | 地點 | `mappin.and.ellipse` |
| 設定 | `gearshape` | 照片 | `photo` |
| 照片圖庫 | `photo.on.rectangle` | 電子郵件 | `envelope` |
| 訊息 | `message` | 留言 | `text.bubble` |
| 有新的通知 | `bell.badge` | 重要 | `exclamationmark` |
| 評分 | `star.fill` | 還沒開始 | `circle.dashed` |
| 沒有可以選的 | `tray` | 離線 | `wifi.slash` |
| 沒有權限 | `lock` | 無法載入 | `exclamationmark.triangle` |
| 找不到 | `questionmark.square.dashed` | 知道一下 | `info.circle` |
| 成功 | `checkmark.circle` | 注意 | `exclamationmark.triangle` |
| 錯誤 | `exclamationmark.circle` | | |

「項目符號列表」的名稱要自己寫：不寫，旁白讀的是上一張表的「列表」，測試：testNamesOfSymbols。

## 規則

| 要決定的事 | 規則 | 依據 |
|---|---|---|
| 外框或實心 | 寫外框的名字。列裡灰色的字前面、有顏色的狀態符號用實心，跟 [App Store Connect](https://apps.apple.com/tw/app/id1234793120) 一樣。分頁列、滑動按鈕和 `Avatar` 會自己換成實心。標題列的帳號用實心，見上面的「Apple 的標準圖示」。已經開啟的開關用實心 | [SF Symbols](https://developer.apple.com/design/human-interface-guidelines/sf-symbols)「The outline variant works well in toolbars, lists, and other places where you display a symbol alongside text」「an iOS tab bar prefers the fill variant, whereas a toolbar takes the outline variant」「use the fill variant to indicate selection」 |
| 大小和粗細 | 用 `Label`，跟著旁邊的字。不寫固定的點數 | Icons：「match the weights of interface icons and adjacent text」；[Typography](https://developer.apple.com/design/human-interface-guidelines/typography)「When you use SF Symbols, you get icons that scale automatically with Dynamic Type size changes」 |
| 顏色 | 不設，由 iOS 給。只有狀態用 `ColorToken` 的狀態色 | 使用者：狀態色 |
| 有方向的 | 用 `forward`、`backward` 的名字，從右到左的語言會自己翻 | [Right to left](https://developer.apple.com/design/human-interface-guidelines/right-to-left)「When you use SF Symbols to supply interface icons for your app, you get variants for the RTL context」；測試：testReplyTurnsWithTheLanguage |
| SF Symbols 裡沒有的 | 先找意思一樣的；真的沒有，才從最像的那一個改成自訂符號，畫 `Ultralight-S`、`Regular-S`、`Black-S` 三種，其他粗細由系統算。別套圖示（例如網頁用的 Lucide）只當畫的參考：不整套換，也不當圖片放，那樣不會跟著旁邊的字。2027-01-02 的原話：「確認這是最佳實務且按照iOS 定義可以照你建議」 | [SF Symbols](https://developer.apple.com/design/human-interface-guidelines/sf-symbols)「If you need a symbol that SF Symbols doesn’t provide, you can create your own. To create a custom symbol, first export the template for a symbol that’s similar to the design you want」；[Creating custom SF Symbols](https://developer.apple.com/documentation/technologyoverviews/creating-custom-sf-symbols)「SF Symbols can dynamically generate the full range of weights and scales you don’t specify」 |
| 要不要文字 | 頁面的內容裡，每個人都認得的才只放圖示，例如喜好項目、分享、更多。標題列和工具列見 NavigationBar 規格的「動作放哪裡」 | [Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)「Consider using text when a short label communicates more clearly than an icon」 |

固定的點數只有一種情況才寫：iOS 自己也不跟字級變大，例如留言輸入列的圓鈕和傳送鈕（實測：composer-button-symbol），見 Comment 規格的「旁邊的圓鈕」。

## 怎麼用

```swift
Label("東館櫃台", systemImage: "mappin.and.ellipse")            // 跟文字一起
Button("過濾條件", systemImage: "line.3.horizontal.decrease") { … }   // 只顯示圖示時，名稱給旁白
Toggle("喜好項目", systemImage: isSaved ? "star.fill" : "star", isOn: $isSaved)
ContentUnavailableView("離線", systemImage: "wifi.slash")          // 單獨的大圖示
Label("借閱證", image: "custom.library.card")                   // 自訂符號
```

自訂符號放進 app 的 asset catalog，寫 `image:`，不寫 `systemImage:`（[Configuring and displaying symbol images](https://developer.apple.com/documentation/uikit/configuring-and-displaying-symbol-images-in-your-ui)「you use Image(systemName:) to load a system symbol image and Image(_:) to load your custom symbol」）。`Label`、`Button`、`Tab` 和 `ItemRow` 開頭的圖都放得了。這些只收系統的名字，放不了：`Avatar(.symbol(…))`、`Tag`、`ContentState`、`WelcomePoint`、有 `isWorking` 的 `Button`。有從右到左的語言時，兩個方向都要看過（[Creating custom SF Symbols](https://developer.apple.com/documentation/technologyoverviews/creating-custom-sf-symbols)「consider the directionality and overall look of both localized variants」）。

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 狀態的顏色 | `ColorToken` 的狀態色 | 有：系統的綠、黃、紅、藍 | 見 `Color.spec.md` | 使用者：狀態色 |

## 無障礙

- 單獨的 `Image` 給 `.accessibilityLabel`；旁邊的文字已經說了，就加 `.accessibilityHidden(true)`。寫在一段字裡的，iOS 連它的名字一起唸，所以整段字給 `.accessibilityLabel`，只寫字。`Label` 自己會處理。[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)「Exclude purely decorative images」。

## 參考

- Apple：[Icons](https://developer.apple.com/design/human-interface-guidelines/icons)
