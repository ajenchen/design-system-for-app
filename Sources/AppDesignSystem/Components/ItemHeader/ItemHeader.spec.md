# ItemHeader

一件東西那一頁的開頭。大家來這裡看它是什麼，然後借、報名或拿走它。做同一件事的是 App Store 裡一個 app 的頁面（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)），排法全部照那裡：圖在左邊，旁邊是名字、一行小字和一顆按鈕。放在 `List` 或 `Form` 的最前面。層級：**原生加固定組法**：一個沒有列的 `Section` 的標題，所以沒有卡片，也不會被卡片的圓角切到。可以改的名字站在一列裡，樣子一樣。iOS 沒有把這個開頭給別的 app 用。

## 何時不用

- 狀態、地點、日期 → 下面一組，一列一件事，由 `LabeledContent` 排（「設定」的「關於本機」；[LabeledContent](https://developer.apple.com/documentation/swiftui/labeledcontent)「read-only displays of textual values」）。
- 一段介紹 → 下面自己一個 `Section`，跟 App Store 一樣（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)），不放在名字下面。
- 主要的那一件事以外的動作 → 工具列，App Store 的分享也在那裡（[Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars)「provides convenient access to frequently used commands, controls, navigation, and search」）。
- 一個人 → [`CNContactViewController`](https://developer.apple.com/documentation/contactsui/cncontactviewcontroller)「displays a new, unknown, or existing contact」，整張卡片是 iOS 自己的（`contacts-card`）。

## 怎麼用

```swift
List {
    ItemHeader("三腳架", subtitle: "一次最多借7天") {
        Avatar(.symbol("camera.aperture", hue: .indigo), shape: .thing, size: .header)
    } actions: {
        Button(isBorrowed ? "歸還" : "借用") { … }
            .buttonStyle(.borderedProminent)
    }
    Section {
        LabeledContent("狀態", value: "可借用")
        LabeledContent("取件地點", value: "攝影棚")
    }
}
.navigationTitle("三腳架")
.navigationBarTitleDisplayMode(.inline)
```

- 它自己就是一個 `Section`，不要再包一層。
- 圖跟清單的列選同一種（ItemRow 規格的「開頭的圖」）：這一件自己的圖用 `.header`；只說它是哪一種的用 `.inline`，站在哪一行見 Layout 規格的「一列的排法」（測試：testNameIsWrittenInPlace）。
- `actions` 放一顆實心的按鈕，是大家來這一頁最常做的事（[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)「use a button that has a prominent visual style for the most likely action in a view」）。沒有這樣的事就不放。
- 做完以後按鈕不消失，換成接下來能做的事：App Store 也是拿過以後就不寫「取得」（[取得 app](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)「如果看到⋯而非「取得」或價格，表示你之前已購買過此 App」），我們的「借用」變成「歸還」。接下來能做的是取消時用 `.bordered`，不用實心的，[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)：「Don’t assign the primary role to a button that performs a destructive action」。
- 常常改的東西，寫 `ItemHeader("標題", text: $item.title)`：點名字就在原地改，不用先按「編輯」，跟[「備忘錄」](https://support.apple.com/zh-tw/guide/iphone/iph9e04f3be2/ios)的標題一樣（[Create and format notes](https://support.apple.com/guide/iphone/create-and-format-notes-iph1ac0b3a2/ios)「The first line of the note becomes the note's title」）。同一頁一直用這一種，不要點下去才換。`.focused(…)` 寫在外面，正在寫時標題列放一顆 ✓（測試：testNameIsWrittenInPlace）。
- 名字也寫進 `.navigationTitle`：捲下去、按返回鍵、用旁白時都知道這是誰的頁面（[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)「The title is the first information someone receives from an assistive technology when arriving on a page or screen in your app.」）。

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `thing`、`long` | 打開一件東西的頁面，看它是什麼，然後借或報名 | [App Store 裡一個 app 的頁面](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios) | 整個元件；圖到名字；名字；名字下面的一行；按鈕；導覽列的名字 | 「設定」每一頁開頭的卡片（說明一頁設定）、TestFlight 的「Accept」、Apple Invites |
| `write` | 在這件東西的頁面上，直接改它的名字 | [「備忘錄」的一則備忘錄](https://support.apple.com/zh-tw/guide/iphone/iph9e04f3be2/ios)：第一行就是[標題](https://support.apple.com/guide/iphone/create-and-format-notes-iph1ac0b3a2/ios)，點了就寫 | `TextField` | 「行事曆」的標題、「聯絡人」的姓名：要先按「編輯」；提醒事項：在清單的列裡寫（`reminders-writing`） |
| `write` | 打開一件要做的事，知道它是哪一種 | 「行事曆」的行程（`calendar-event`、[手冊](https://support.apple.com/zh-tw/guide/iphone/iph3d1110d4/ios)「你可以設定多個行事曆來追蹤不同種類的行程」）：名字前面一個小記號，說它是哪一種。那裡是一條顏色；改成小圖示，是使用者：一列的排法 | 小圖示 | 「檔案」的「資訊」（`values-files-info`）：大圖是那個檔案自己，哪一種寫在字裡；App Store：圖是那個 app 自己的，所以大；「提醒事項」：不分種類 |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 整個元件 | 直接站在頁面的底色上，沒有卡片。圖在左邊，跟下面的卡片切齊：iPhone 離螢幕邊16，iPad 和 iPhone Duo 20；圖和名字從同一個高度開始，圖和按鈕在同一個高度結束，中間是118 | 有：App Store 自己畫的，離螢幕邊20，跟它下面的內容切齊 | 每一頁的開頭才會一樣；清單的卡片從那裡開始 | 從 iOS 推導：App Store 裡一個 app 的頁面（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)）；測試：testStandsAsInTheAppStore；模擬器量不到：模擬器沒有 App Store，在使用手冊的圖上量，誤差1；位置：跟「App Store」一樣，頁面的最上面（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)） |
| 圖到名字 | 16，iOS 的列裡圖到字的距離，見 Layout 的「元件裡的間距」 | 有：App Store 自己排的，也是16 | `HStack` 給的距離不一樣 | 從 iOS 推導：[`imageToTextPadding`](https://developer.apple.com/documentation/uikit/uilistcontentconfiguration-swift.struct/imagetotextpadding)，和 App Store 裡一個 app 的頁面（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)）；測試：testStandsAsInTheAppStore；模擬器量不到：模擬器沒有 App Store，在使用手冊的圖上量，誤差1；位置：跟「App Store」一樣，名字在圖的右邊（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)） |
| 名字 | `.title2` 半粗，不截斷 | 沒有 | 這一頁講的就是它 | 從 iOS 推導：App Store 裡一個 app 的頁面（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)）；模擬器量不到：模擬器沒有 App Store，在使用手冊的圖上量，誤差1；位置：跟「App Store」一樣，圖的右邊，從圖的頂端開始（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)） |
| 名字下面的一行 | `.subheadline`，`.secondary` 的灰，離名字4 | 沒有 | 說它是誰的、哪裡來的，比名字小一級 | 從 iOS 推導：App Store 裡一個 app 的頁面（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)）；測試：testStandsAsInTheAppStore；模擬器量不到：模擬器沒有 App Store，在使用手冊的圖上量，誤差1；位置：跟「App Store」一樣，名字下面（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)） |
| 按鈕 | iOS 給所有 app 的實心按鈕：高34.3，兩個字寬58，字離左右兩邊12到14，離上面的小字37.3 | 有：App Store 自己畫的，高32.3，兩個字寬74.2，字離兩邊22.6，離上面的小字39.5 | 跟 app 裡其他實心的按鈕一樣大，字放大時 iOS 會調整 | 從 iOS 推導：[`.borderedProminent`](https://developer.apple.com/documentation/swiftui/borderedprominentbuttonstyle)，不寫大小；模擬器量不到：模擬器沒有 App Store，在使用手冊的圖上量，誤差1；位置：跟「App Store」一樣，名字的下面，跟圖的下緣切齊（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)） |
| 小圖示 | 跟名字的字一起放大的符號，站在哪一行見 Layout 規格的「一列的排法」，離下面卡片的左緣0，到名字16。一頁只有一個，不用跟別的列對齊，所以它畫多寬就佔多寬，不像清單裡都站在24寬的一欄中間 | 沒有 | 大圖只說一件事「這是哪一種」，卻佔掉名字三分之一的寬 | 從 iOS 推導：清單裡 `Label` 的符號；使用者：一列的排法；實測：item-row-picture-to-name；測試：testNameIsWrittenInPlace；位置：跟 iOS 的 `Label` 一樣，名字的前面（`avatar-sizes-ios`） |
| 可以改的名字 | 站在一列裡：沒有卡片、沒有線，位置跟不能改的一樣：離標題列10，離下面的卡片35 | 有：`Section` 的標題裡放 `TextField` | 在標題裡寫到第三行，鍵盤自己收掉，後面打的字沒寫進去；同一個欄位站在一列裡就寫得完 | iOS 壞掉：iosfaults-writing-in-title；測試：testWritingInTitle、testNameIsWrittenInPlace |
| 名字很長 | 折行，圖留在頂端。字和按鈕比圖高時，按鈕跟著往下 | 沒有 | 名字不能截斷 | 從 iOS 推導：[Typography](https://developer.apple.com/design/human-interface-guidelines/typography)「Avoid truncating text in scrollable regions」；那裡沒有：App Store 的圖上，名字只有一行，只看得出名字和圖從同一個高度開始；測試：testLongNameMovesTheButton；位置：跟「App Store」一樣，名字從圖的頂端開始（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)） |
| 沒有圖或沒有按鈕 | 沒有圖，名字從最左邊開始；沒有按鈕，下面空著。名字的高度都不變 | 沒有 | 同一個 app 的每一頁，名字都在同一個高度 | 從 iOS 推導：名字留在有圖、有按鈕時的高度；那裡沒有：App Store 的每一頁都有圖和按鈕；模擬器量不到：iOS 沒有這樣的一頁；位置：跟「App Store」一樣，名字從圖的頂端開始（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)） |
| 最大的五種字級 | 圖在上面，名字、小字、按鈕在圖的下面，圖到名字的距離由 `VStack` 決定 | 沒有 | 圖的旁邊一行只剩四、五個字 | 從 iOS 推導：[Typography](https://developer.apple.com/design/human-interface-guidelines/typography)「consider using a stacked layout where text appears above secondary items」；模擬器量不到：Apple 沒有這一頁最大字級的圖；位置：跟「App Store」不一樣，那裡名字在圖的旁邊，最大的字放不下（[圖](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios)） |
| 導覽列的名字 | 還看得到這裡的名字時，標題列的中間空著，捲走以後才顯示；空著時旁白還是唸得到這一頁的名字，「設定」的「一般」也是。還沒往下捲時，標題列一直都在，名字離它10。打開的 iPhone Duo 往下捲時，iOS 在每一頁都把標題列收起來，往上捲一點就回來，小標題在內容的左上角 | 有：[`toolbar(removing:)`](https://developer.apple.com/documentation/swiftui/view/toolbar(removing:)) | 同一個名字不要出現兩次。拿掉標題，打開的 iPhone Duo 就整條標題列都不留，頁面往上跳58，所以放一個空的在標題的位置 | 從 iOS 推導：App Store 和「設定」的「一般」，[`.principal`](https://developer.apple.com/documentation/swiftui/toolbaritemplacement/principal)；測試：testNameStandsOnce、testWrittenNameStandsOnce、testPageStaysUnderTheFinger、testStandsAsInTheAppStore；位置：跟「設定」的「一般」一樣，還看得到開頭時，導覽列的中間空著（`settings-general`；打開的 iPhone Duo：`signin-settings`） |

## 無障礙

- 名字是標題，可以改的名字是叫「標題」的欄位。圖不另外讀，因為名字就在旁邊（[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)「Use titles and headings to help people navigate your information hierarchy.」「Exclude purely decorative images from VoiceOver.」）。
