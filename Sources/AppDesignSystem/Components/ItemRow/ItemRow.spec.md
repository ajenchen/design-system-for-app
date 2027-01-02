# ItemRow

給人快速掃過的一列：開頭是用來辨認的圖，中間是名字和說明，列尾是一個重點。層級：**原生加固定組法**。左右邊距、分隔線、按下和選取的樣子都是系統 `List` 的。每一樣東西站在多高、字在哪裡折行和截斷，只有一條規則，不在這裡重寫：Layout「一列的排法」（使用者：一列的排法）。

## 何時不用

- 一個名稱配一個值 → `LabeledContent`（[LabeledContent](https://developer.apple.com/documentation/swiftui/labeledcontent)「its label identifies or describes the purpose of that value」）。
- 只有圖示和名稱 → `Label`（[Label](https://developer.apple.com/documentation/swiftui/label)「consisting of an icon with a title」）。

## 怎麼用

```swift
ItemRow("三腳架", tag: Tag("可借用", hue: .green)) { Avatar(…) }
ItemRow("林以澄", subtitle: "望遠鏡可以多借兩天嗎？", value: message.date.formatted(.dateTime.hour().minute()), isUnread: message.isUnread) { Avatar(…) } details: { Text(…) }
```

| 要放的東西 | 寫在哪裡 |
|---|---|
| 開頭的圖 | 這一件自己的，例如人、照片、一件器材：`Avatar(…)`。只說它是哪一種，好幾列都會一樣：小圖示，`Avatar(.symbol(…, hue: …), shape: .thing, size: .inline)`，就是 iOS 的 [`Label`](https://developer.apple.com/documentation/swiftui/label) 放在清單裡的符號，不佔名字的地方（實測：avatar-inline-symbol、avatar-inline-text） |
| 時間、金額、數量這類要上下比較的短字 | `value`：灰色的 `subheadline`，跟名字在同一條基線上，跟「訊息」的時間一樣（`messages-list`）。哪一種灰見 Color 規格的「系統的顏色」 |
| 狀態 | `tag` |
| 誰負責 | `people: [Avatar(…, size: .inline, label: "負責人林以澄")]`，一個人一張，`label` 給旁白讀；這一列沒有人時給 `[]` |
| 對整列做的一個動作 | `trailing`：一顆 `Button`，不寫樣式，跟 TestFlight 的「更新」一樣（[圖](https://apps.apple.com/tw/app/id899247664)），也不會整列都變成按鈕 |
| 一段話、進度 | `details`，字自動用說明的樣子。一段話，點進去看得到全文時可以限制成兩行，跟「郵件」一樣（[Mail](https://support.apple.com/guide/iphone/check-your-email-iph461684497/ios)：預設顯示兩行） |
| 幾件小事，例如日期和人數 | `details` 裡的一段 `Text("\(workshop.start.dayText(.numeric, withTime: true)) · 還有4個名額")`，由 iOS 換行 |
| 小事前面的符號、不一樣的顏色 | 寫在同一段字裡，跟 iOS 把[符號放進字裡](https://developer.apple.com/documentation/swiftui/text)一樣：`Text("\(Image(systemName: "clock.fill")) 借出中").accessibilityLabel("借出中")`、`Text("\(Text(loan.dueDate.dayText(.numeric)).foregroundStyle(ColorToken.errorText)) · 林以澄")`。清單的列能打開或選取時，寫成一個自己的 `View` 放進 `details`，在裡面讀 `@Environment(\.backgroundProminence)`，是 `.increased` 就不給顏色：那時是藍底，一段字裡面的顏色不會自己變白。例子是 `list-reports` |
| 開關 | 列放進開關裡：`Toggle(isOn: …) { ItemRow(…) }` |
| 收到的東西，例如訊息和通知 | `isUnread: true`，看過了是 `false`。只在 `List` 裡用，樣子是 `.plain`、`.insetGrouped` 或 `.sidebar`：點畫在清單留的邊距裡，清單以外沒有那個地方，就不畫（實測：item-row-unread-room、item-row-unread-column） |
| 同一組裡的按鈕，例如「新增子任務」 | [`.labelStyle`](https://developer.apple.com/documentation/swiftui/labelstyle)`(.besideUnread)`：上面的列空了點的位置，按鈕的符號和字才跟它們對齊 |
| 重要性低、中、高 | `priority: .low`、`.medium`、`.high`；叫法不同時 `.high(label: "優先順序最高")`，給旁白讀 |
| 點進下一頁的箭頭 | 列放進 `NavigationLink`，箭頭由 iOS 畫。列尾已經有按鈕或開關的列不放，跟「電話」的[通話記錄](https://support.apple.com/guide/iphone/make-a-call-iph3c993cbc/ios)一樣。寬螢幕的第一欄 iOS 不畫，iPad 的「設定」也沒有（`signin-settings`） |
| 按一下就打開或就做，沒有下一頁 | 列放進 `Button`，按鈕後面加 `.foregroundStyle(.primary)`。名字說的是一件東西，所以是黑的，說明是灰的，跟 Safari 的「下載項目」一樣：點一列就打開檔案，只有後面的動作是主色（`downloads-list`；實測：item-row-button-name）。不加的話，iPhone 卡片裡的這一列會被 iOS 當成動作，字都變成主色。只說動作的一列，例如「新增子任務」，不用 `ItemRow`，直接寫 `Button` |
| 目前開著（寬螢幕的第一欄） | 見 List 規格的「怎麼用」 |
| 不能用 | 外面的連結、按鈕、開關或選項加 [`.disabled(true)`](https://developer.apple.com/documentation/swiftui/view/disabled(_:))，就跟 iOS 自己的列一樣：按鈕和連結的名字和說明都變淡，開關只有它自己變淡，選項只有名字變淡（實測：item-row-unavailable-button-name、item-row-unavailable-button-note、item-row-unavailable-link-name、item-row-unavailable-link-note、item-row-unavailable-switch-name、item-row-unavailable-switch-note、item-row-unavailable-choice-name、item-row-unavailable-choice-note） |
| 載入中 | 用長度差不多的假資料畫出幾列，加 `.redacted(reason: .placeholder)` 和 `.accessibilityHidden(true)`（[Loading](https://developer.apple.com/design/human-interface-guidelines/loading)「consider showing placeholder text, graphics, or animations as content loads」） |

狀態、優先順序和負責的人都要看得到時，狀態用圖示加字，優先順序用圖示，都放在第二行，人只放頭像，不寫「2人負責」（使用者：一列的排法，2027-01-01：「狀態只用 icon+label而已,且 assignee 可能有多個，x人負責和頭像應該是取一放即可」、「我覺得優先度好像可以找一個適合的圖示直接放進第二行，然後不需要有幾個子任務以及幾個人負責的文字」）。範例是 `list-reports`。

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `lines` | 掃過一份清單，找到要的那一件、那個人、下一件要做的事 | [「檔案」的清單](https://apps.apple.com/app/id1232058109)、「聯絡人」（`people-contacts`）、「提醒事項」（`reminders-writing`） | 整個元件；大小和距離 | 「訊息」：那裡看的是收到了什麼 |
| `beside` | 看剛才發生了什麼、什麼時候，要不要打開 | [「家庭」的「活動」](https://support.apple.com/zh-tw/105011) | 時間、金額、數量 | 「訊息」 |
| `details` | 看誰寄來什麼、說了什麼，哪幾則還沒讀 | [「郵件」](https://support.apple.com/zh-tw/guide/iphone/iph461684497/ios) | 第三行以後；收到的東西 | 「訊息」：沒有主旨 |
| `details` | 挑一場想去的工作坊，比在哪裡、什麼時候 | [Apple Invites 的活動](https://apps.apple.com/tw/app/id6472498645)：名字，一行時間，一行地點。那裡一場是一張卡片，不是一列 | 第三行以後 | 「地圖」：只有在哪裡，沒有什麼時候；「行事曆」：錄到的清單是空的 |
| `states` | 看哪一則訊息還沒讀 | 「訊息」（`messages-unread`、`people-messages-largest`） | 未讀的點；收到的東西；最大的五種字級 | 「郵件」 |
| `states` | 看哪一件最重要，先處理 | [「提醒事項」的清單](https://support.apple.com/zh-tw/guide/iphone/iph474a6685c/ios)：有兩個驚嘆號的、三個驚嘆號的，也有沒標的 | 重要性 | 「郵件」和「訊息」：沒有驚嘆號 |
| `states` | 在一份清單裡看每一件現在怎麼樣 | [App Store Connect 的版本清單](https://apps.apple.com/tw/app/id1234793120) | 標籤的位置 | Schoolwork、[「錢包」的訂單](https://support.apple.com/zh-tw/105065) |
| `states` | 看到有這個設定，也知道現在為什麼不能開 | 「設定」裡行事曆的那一頁（`values-settings-app-2`）：「辨識行程詳細資訊」變淡，也寫了要先開 Siri | `Toggle` | — |
| `states` | 等清單載入，先看到大概長什麼樣子 | iOS 的小工具，第一次出現時（[`placeholder(in:)`](https://developer.apple.com/documentation/widgetkit/timelineprovider/placeholder(in:))「giving the user a general idea of what the widget shows」） | `redacted` | 「地圖」、News、「健康」的清單：都只有轉圈 |
| `trailing` | 不打開那一頁，直接做一件事 | [TestFlight 的 app 清單](https://apps.apple.com/tw/app/id899247664)：一列的最後一顆按鈕，「更新」或「打開」 | `Button`；列尾的按鈕 | — |
| `trailing` | 開或關一件事，看一件事現在的值 | 「設定」（`values-settings-app`） | `Toggle`；`LabeledContent` | — |
| `person` | 不打開就知道是誰的事 | Mac 的提醒事項把[指派對象的圖片或姓名縮寫](https://support.apple.com/zh-tw/guide/reminders/remnf1ce7672/mac)放在列的最後 | 誰負責 | iPhone 的提醒事項（手冊只寫怎麼指派，沒有圖） |
| `open` | 兩欄並排時，知道右邊打開的是哪一頁 | iPad 和 iPhone Duo 上的「設定」（`signin-settings`）：打開的那一列有圓角的底色，沒有箭頭 | `List` | — |
| `open` | 兩欄並排時，知道右邊打開的是哪一件東西 | [iPad 的「郵件」](https://support.apple.com/zh-tw/guide/ipad/ipad99a3ef9e/ipados)：打開的那一列是藍底白字，圓角，沒有箭頭 | `List` | — |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 整個元件 | 圖、名字、說明、時間排成一列 | 有：`Label` 和 `LabeledContent` | `Label` 的圖示欄只有 24 寬，放不下頭像；`LabeledContent` 沒有圖的位置。郵件和訊息的列沒有公開給 app 用 | 從 iOS 推導：`UIListContentConfiguration` 的圖、名字、說明；實測：item-row-picture-to-name、item-row-name-to-line；使用者：一列的排法；位置：跟「檔案」一樣，圖在最前面，名字下面是一行灰字（[App Store 的圖](https://apps.apple.com/app/id1232058109)） |
| 大小和距離 | 不自己寫，用 iOS 給所有 app 的：離卡片邊20（離螢幕邊36），收到的東西除外（見「未讀的點」），照片到名字16，名字一行高20.3，到下一行4，時間到箭頭14，箭頭離卡片邊22.3（離螢幕邊38.3），最後一行到分隔線16，線離螢幕邊36。照片跟「聯絡人」和「訊息」一樣，45。小圖示那一欄24，高20.3，後面的時間離卡片邊21。第一欄裡，名字下面有說明時，名字離選取的底色上緣12.5、下緣38 | 有：有些 app 的列是自己排的。離螢幕邊，「聯絡人」16，名字一行高19.3；「訊息」26，照片到名字12，箭頭16.7；「郵件」箭頭13.8，線13.3，時間到箭頭8，最後一行到線11.5；「家庭」的活動圖示25.9×26.6，離卡片邊15，時間離卡片邊17.1；TestFlight 的圖42.5，離卡片邊16；「設定」的第一欄只有名字一行，離底色上緣18、下緣18.5 | 自己的 app 裡，每一份清單都要一樣，也跟「設定」一樣 | 從 iOS 推導：[`UIListContentConfiguration.cell()`](https://developer.apple.com/documentation/uikit/uilistcontentconfiguration-swift.struct)；實測：item-row-margin、item-row-picture、item-row-picture-to-name、item-row-name-to-line、item-row-line-to-line、item-row-arrow-to-edge |
| 時間、金額、數量 | `value`，灰色的 `subheadline` | 有：`LabeledContent` 的值 | `LabeledContent` 沒有圖和說明的位置 | 從 iOS 推導：「訊息」的時間（`messages-list`）；實測：row-top-time；使用者：一列的排法；位置：跟「家庭」的「活動」一樣，列的最後面（[圖](https://support.apple.com/zh-tw/105011)），「訊息」也是（`messages-list`） |
| 列尾的按鈕 | 灰底的小按鈕，高28，字是 `subheadline`；`.touchTarget()` 元件自己加 | 有：`.bordered` 高34.3，字是 `body`；清單裡沒有給樣子的按鈕，整列都按得到 | 按鈕是列的一部分，不搶名字；手指和輔助技術都按得到，按在外圍時一樣變淡 | 從 iOS 推導：TestFlight 清單裡的「更新」寬71.1、「打開」寬58.2，都高28.1，灰底，字15（[App Store 的圖](https://apps.apple.com/tw/app/id899247664)），就是 [`.controlSize(.small)`](https://developer.apple.com/documentation/swiftui/controlsize/small)；測試：testButtonIsEasyToTouch；模擬器量不到：模擬器沒有 TestFlight；位置：跟「TestFlight」一樣，列的最後面，對圖的中間（[App Store 的圖](https://apps.apple.com/tw/app/id899247664)） |
| 第三行以後 | `details`，跟說明同一種灰字。收到的東西，說明是主旨，跟名字一樣黑 | 沒有 | 一段話、進度和幾件小事要有地方放 | 從 iOS 推導：「提醒事項」在名字下面再放一段灰字的附註；[Apple Invites](https://apps.apple.com/tw/app/id6472498645) 的活動在名字下面有一行時間、一行地點；「郵件」的[主旨是黑的，內文是灰的](https://support.apple.com/zh-tw/guide/iphone/iph461684497/ios)；畫面：`tags-list`；位置：跟「提醒事項」一樣，名字下面（`tags-list`） |
| 收到的東西 | 名字是半粗，看過了也一樣；其他的列，名字是一般的粗細 | 沒有 | iOS 有兩種列，用粗細分得出是別人寄來的，還是一件東西 | 從 iOS 推導：會有未讀點的「訊息」、「郵件」、「電話」都是半粗，看過了也一樣；「檔案」、「提醒事項」、「設定」和「家庭」的活動都不是，「家庭」的時間也在名字旁邊；畫面：`messages-list`；實測：item-row-name |
| 未讀的點 | 主色的圓點，直徑 11，在圖前面空出來的 26 的正中間，離列的邊 7.3：正中間不是整個像素時靠外面那一個；看過的列也空 26，圖才對得齊。iOS 給一列的邊距每種螢幕不一樣，iPhone Duo 在鏡頭那一邊是 0，所以讀那一列實際的邊距，再補到 26；包不包在 `NavigationLink` 裡都一樣 | 沒有 | 郵件和訊息都有，但沒有公開 | 從 iOS 推導：「訊息」每一列的圖前面都空這麼多，點在正中間；`List` 自己空的比較少，在寬螢幕的欄裡，點會壓到選取的圓圈；實測：item-row-unread、item-row-unread-edge、item-row-unread-room、item-row-unread-column；測試：testRoomAndLineWhateverMarginIOSGives、testRowIsTheSameWithoutALink；位置：跟「訊息」一樣，圖的前面、空白的正中間（`messages-unread`） |
| 標籤的位置 | 一列的最後，站在哪一行見 Layout 規格的「一列的排法」。名字會因為它剩不到一半寬時，它到名字下面 | 有：App Store Connect 把狀態放在名字下面 | 見 Tag 規格的「不是 iOS 給的」。放不下時，跟 `LabeledContent` 的值一樣到下面 | 使用者：標籤的樣子和位置；測試：testWideTagStandsBelowTheName |
| 重要性 | 名字前面一到三個驚嘆號，用主色，中間一個空格，由 `Text` 排 | 沒有 | 跟名字在同一段字裡，換行時才對齊 | 從 iOS 推導：「提醒事項」把重要性寫在名字前面，用[列表的顏色](https://support.apple.com/zh-tw/guide/iphone/iph474a6685c/ios)；實測：item-row-importance；位置：跟「提醒事項」一樣，名字前面（[使用手冊的圖](https://support.apple.com/zh-tw/guide/iphone/iph474a6685c/ios)） |
| 藍底的列 | 每一列藍底上的字、驚嘆號、小圖示和未讀的點都是白的，選好幾列或一打開就選好的也一樣。表格的一格裡直接放 `Tag` 或 `Avatar`，沒有 `ItemRow`，也看得清楚 | 有：名字和說明 iOS 自己變白，但是選了三列，沒有一列聽得到自己是藍底（`iosfaults-chosen-rows`） | 驚嘆號和點會是藍底藍字，看不見 | 從 iOS 推導：[`backgroundProminence`](https://developer.apple.com/documentation/swiftui/environmentvalues/backgroundprominence)「The property can be read and used for custom styled elements」；`List` 的列是 `UICollectionViewCell`，底色從那裡讀，Apple 沒有寫明，哪天不是了，就只剩 iOS 告訴它的；測試：testAllWordsOfChosenRowsCanBeRead、testAllWordsOfAnOpenRowCanBeRead；位置：不放東西 |
| 誰負責 | 列的最後放小頭像，跟 `Avatar` 的 `.inline` 一樣大；好幾個人就疊在一起，見 Avatar 規格的「好幾個人」；最大的五種字級不畫，元件自己把名字寫成最後一行 | 沒有 | 不用點進去，就知道是誰的事 | 從 iOS 推導：Mac 的「提醒事項」把[指派對象的圖片或姓名縮寫](https://support.apple.com/zh-tw/guide/reminders/remnf1ce7672/mac)放在列的最後，那裡只能指派給一個人，好幾個人照「訊息」的[投票](https://apps.apple.com/tw/app/id1146560473)；最大字級照「訊息」，列裡的頭像不畫，名字旁邊的東西到下面（`people-messages-largest`）；實測：avatar-inline-text；測試：testFaceStandsOnTheFirstLine、testNameOfAPersonIsWritten；位置：跟 Mac 的「提醒事項」一樣，名字那一行的最後面（[使用手冊的圖](https://support.apple.com/zh-tw/guide/reminders/remnf1ce7672/mac)） |
| 最大的五種字級 | 名字、時間、說明、按鈕上下排；頭像不畫；其他的圖、勾號、開關和箭頭留在字的旁邊 | 沒有 | 並排時字只剩一兩個字寬 | 從 iOS 推導：「訊息」把時間放到名字下面、頭像不畫，「設定」的圖留在字的旁邊；畫面：`people-messages-largest`；畫面：`settings-root-largest`；實測：item-row-value-below；測試：testLargestText |

## 無障礙

- 整列讀成一句，先讀「未讀」。列尾的按鈕會變成這一列的動作（[combine](https://developer.apple.com/documentation/swiftui/accessibilitychildbehavior/combine)「a default action may become a named action」）。
