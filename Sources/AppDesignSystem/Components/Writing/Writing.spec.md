# Writing

畫面上的字怎麼寫。層級：**原生**：日期、數字、「取消」「關閉」這些字由 iOS 寫。自己寫的句子照 Apple 的 Writing，用詞照 iOS 的繁體中文。

## 每個地方怎麼寫

| 地方 | 規則 | 要 | 不要 | 依據 |
|---|---|---|---|---|
| 每一句 | 能短就短。不寫「我們」，「你的」能省就省 | 無法載入器材 | 哎呀，我們無法載入你的器材 | Writing：「If you can use fewer words, do so」「Avoid using we altogether」「Use possessive pronouns sparingly」 |
| 按鈕 | 動詞，單看就知道會怎樣 | 借用、傳送驗證碼 | 確定、點這裡 | Writing：「it’s almost always best to use a verb」 |
| 還要再填資料的選單項目 | 名稱後面加「⋯」 | 搬移⋯ | 搬移... | Menus：「Append an ellipsis to a menu item’s label when the action requires more information before it can complete」 |
| 按鈕按下去正在做 | 動詞加「中⋯」 | 送出中⋯ | 請稍候 | iOS 也寫「登入中⋯」；測試：testWordsOfWriting |
| 其他正在做 | 「正在」加做的事 | 正在載入器材 | 載入中⋯ | Progress indicators：「Avoid vague terms like loading or authenticating」 |
| 沒做成 | 「無法」加動詞加東西，再說怎麼辦 | 無法載入器材 | 載入失敗、發生錯誤 | Writing：「Something like “Unable to load content” is much clearer」 |
| 填錯 | 說怎麼改 | 至少要8個字 | 密碼無效 | Writing：「“That password is too short” isn’t as helpful as “Choose a password with at least 8 characters.”」 |
| 空的 | 「沒有」加東西，下面寫怎麼開始 | 沒有喜好項目 | 這裡空空的 | Writing：「Provide clear next steps on any blank screens」 |
| 開關 | 說開啟會怎樣 | 歸還前提醒 | 是否啟用提醒功能 | Writing：「Describe what it does when turned on, and people can infer the opposite」 |
| 輸入框的提示 | 給例子 | name@example.com | 請輸入電子郵件 | Writing：「You can give an example in hint text」 |
| 要到 iOS 的設定去改 | 給按鈕，不寫路徑 | 前往「設定」 | 請到設定 > 通知 | Writing：「provide a direct link or button, rather than trying to describe its location」 |

確認和警告見 `Alert.spec.md`。

## 沒有值的時候

看是什麼意思：

| 意思 | 用 | iOS 的哪裡 |
|---|---|---|
| 「沒有」也是一個可以選的選項 | 無 | 「行事曆」的提示和路程時間（`calendar-event`） |
| 該有人填，還沒填 | 未設定 | 「健康」的出生日期、血型、身高；測試：testWordsOfLabeledContent |
| 不會再發生 | 永不 | 「行事曆」的重複（`calendar-new`） |
| 過濾條件：找沒有填的 | 「沒有」加欄位：沒有日期 | 「提醒事項」的[智慧型列表](https://support.apple.com/zh-tw/guide/reminders/remnd9793a3d/mac) |

## 標點和空格

- 標題、按鈕、標籤不加句號，完整的句子才加：iOS 自己的畫面都是這樣（`settings-root`）。對話框的標題，Alerts：「If the title is a complete sentence, use sentence-style capitalization and appropriate ending punctuation. If the title is a sentence fragment, use title-style capitalization, and don’t add ending punctuation」。表格的欄名，[Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)：「Use nouns or short noun phrases with title-style capitalization, and don’t add ending punctuation」。
- 中文和數字、英文之間不空格：「iOS版本」（`settings-about`）。系統寫出來的日期和數字不改。
- 刪節號是「⋯」一個字元，並排的短資料中間放「 · 」：圖書室 · 一樓。測試：testWordsOfWriting。

## 日期和數字

用 `.formatted(…)` 或 `Text(_:format:)`，不自己拼字，換語言和地區才會對（[FormatStyle](https://developer.apple.com/documentation/foundation/formatstyle)）：

| 要寫的 | 怎麼寫 | 結果 |
|---|---|---|
| 日子，在一件東西的頁面上，或當一天的標題 | `date.dayText()`：離今天近的用 iOS 的字（`dates-reminder-day-today`），其他是日期，今年的也寫年份（「行事曆」的行程 `calendar-event`、「檔案」的簡介 `values-files-info`） | 今天、2027年3月8日 |
| 日子，跟名字在同一行：一列的值、一則留言 | `date.dayText(.numeric)`，跟「訊息」的對話列表一樣（`messages-list`） | 今天、2027/3/8 |
| 日子和時間 | `date.dayText(withTime: true)`，跟名字在同一行加 `.numeric`。中間要空格、逗號還是一個字，由 iOS 照語言決定 | 今天 下午2:30 |
| 要知道星期 | `.dateTime.year().month().day().weekday()` | 2027年3月8日週一 |
| 時間 | `.dateTime.hour().minute()` | 跟著手機的12或24小時制 |
| 隔了多久，寫在句子裡，例如「3天前更新」；一則留言、一列的值用上面那幾種 | `.relative(presentation: .named)` | 昨天、3天前 |
| 一段時間 | `(start..<end).formatted(.interval.year().month().day())`，一直有年份，跟「健康」一樣（`segments-health-steps`）；重複的年和月，這個格式自己省略 | 2027年3月8日至12日 |
| 千以上的數字 | `.number` | 1,280 |
| 錢 | `.currency(code: "TWD").precision(.fractionLength(0))`；iOS 的資料裡新臺幣有兩位小數，不寫 `.precision` 就是 $1,280.00 | $1,280 |

app 自己設了 `\.calendar` 或 `\.timeZone` 時，元件跟著寫，自己叫的函式看不到（[timeZone](https://developer.apple.com/documentation/swiftui/environmentvalues/timezone)「The current time zone that views should use when handling dates.」）。所以都傳同一個日曆，裡面的時區也要一樣：`date.dayText(calendar: calendar)`；`following`、`DateFilter` 和 `FilterQuery` 的也是；`.dateTime` 改寫成 `Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone)`，`.interval` 改寫成 `Date.IntervalFormatStyle(calendar: calendar, timeZone: calendar.timeZone)`，後面照樣接 `.hour().minute()`。測試：testDayOfAnotherTimeZone、testDayOfThePage、testTimeZoneOfThePage。

## 用詞

照 iOS 自己的繁體中文，一字不改。要加新的字，先到 [applelocalization.com](https://applelocalization.com/ios/27) 查 iOS 怎麼說，語言選 zh_TW；那不是 Apple 的網站，內容是從 iOS 取出來的。下面的字在 iOS 裡都找得到，測試：testWordsOfWriting。

| 用 | 不用 |
|---|---|
| 拷貝；「複製」是多做一份 | 複製（放到剪貼簿） |
| 移除（東西還在，只是不放這裡）、刪除（東西沒了） | 混著用 |
| 還原、此動作無法還原。 | 復原、刪除後不能復原。 |
| 再試一次；按下去以後寫「重試中⋯」 | 重試（寫在按鈕上） |
| 搬移⋯ | 移動到 |
| 登入、登出 | 登錄 |
| 過濾條件、移除過濾條件 | 篩選 |
| 排序方式、回復預設值 | 排序依據、回復預設 |
| 喜好項目、加入喜好項目、從喜好項目中移除 | 收藏、移除收藏 |
| 標示為已完成、標示為已讀 | 標成、標為 |
| 傳送（訊息、驗證碼）、送出（表單） | 寄送、提交 |
| 無法傳送、尚未送達 | 傳送失敗 |
| 捨棄所作更動、確定要捨棄更動嗎？ | 捨棄修改 |
| 最近搜尋項目、清除最近的搜尋項目 | 最近搜尋 |
| 混合：一部分有選，只給旁白 | 部分已選 |
| 前往「設定」、沒有網際網路連線 | 打開設定、沒有網路連線 |

## 可以翻譯

都是 [String Catalog](https://developer.apple.com/documentation/xcode/localizing-and-varying-text-with-a-string-catalog) 的規則：

| 字 | 怎麼寫 |
|---|---|
| app 自己的字 | 直接寫在引號裡：`.navigationTitle("登入後就能借用")`，Xcode 會收進 String Catalog |
| 資料：人名、檔名、留言 | 傳變數，或 `Text(verbatim:)`，不會被拿去翻譯 |
| 句子裡有數字或名稱 | 整句一起寫：`"還有\(days)天"`，不用 `+` 接，語言不同順序也不同 |

元件的標題和說明要用同一種字：都是引號裡的字，或都是變數。只有一個是變數時，引號裡的寫成 `String(localized: "…")`，不然不會被翻譯，也沒有錯誤訊息。

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| iOS 沒有的字 | 照這一頁寫，放在每個元件的 `.xcstrings` | 沒有 | 例：「其他的超過數量上限，沒有加入。」 | 從 iOS 推導：iOS 繁體中文的用詞和句子；測試：testWordsOfWriting；位置：不放東西 |

## 無障礙

只有圖示的按鈕寫動作加對象：「移除三腳架」。不寫「按鈕」（[`accessibilityLabel`](https://developer.apple.com/documentation/swiftui/view/accessibilitylabel(_:)-1d7jv)「don’t use the label “Play button”」）。

## 參考

- Apple：[Writing](https://developer.apple.com/design/human-interface-guidelines/writing)、[Alerts](https://developer.apple.com/design/human-interface-guidelines/alerts)、[Menus](https://developer.apple.com/design/human-interface-guidelines/menus)、[Progress indicators](https://developer.apple.com/design/human-interface-guidelines/progress-indicators)
