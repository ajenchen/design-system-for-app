# LabeledContent

一個名稱配一個值，用在詳情頁和表單。層級：**原生**，直接用系統的 `LabeledContent`。

## 怎麼用

```swift
LabeledContent("狀態", value: item.status.name)
LabeledContent("歸還日", value: dueDate?.formatted(.dateTime.year().month().day()) ?? "未設定")
LabeledContent("幫忙的人", value: names.formatted(.list(type: .and)))   // 「許家禾、林以澄和葉沐恩」

NavigationLink { PurposeEditor(text: $purpose) } label: {             // 到下一頁改
    LabeledContent("借用目的", value: purpose.isEmpty ? "未設定" : purpose)
}

LabeledContent { Text("圖書室") } label: { Label("取件地點", systemImage: "mappin.and.ellipse") }
LabeledContent("取件代碼") { Text(code).textSelection(.enabled) }       // 長按拷貝
LabeledContent("電話") { Link(number, destination: url) }
```

## 值只寫字

| 要說的事 | 怎麼寫 | iOS 的來源 |
|---|---|---|
| 狀態、類型、日期、數量 | 只寫字，不放圖示、頭像、標籤，也不上色 | 「設定」的關於本機，每個值都是同一種灰字（模擬器的畫面：`settings-about`） |
| 好幾個名字或標籤 | 用系統的列舉格式接起來 | [ListFormatStyle](https://developer.apple.com/documentation/foundation/listformatstyle)「creates human readable text from a Sequence of values」 |
| 圖示 | 放在名稱前面，由 `Label` 排 | 「行事曆」的「提示」：前面是鈴鐺，值「無」只有字（模擬器的畫面：`calendar-event`；實測：labeledcontent-symbol-name） |
| 名稱和值一行放不下 | 不用寫，iOS 把整個值放到名稱下面 | [`prefersSideBySideTextAndSecondaryText`](https://developer.apple.com/documentation/uikit/uilistcontentconfiguration-swift.struct/preferssidebysidetextandsecondarytext)「side by side if there’s sufficient space. Otherwise, the configuration stacks the text in a vertical layout」 |
| 還沒填的值 | 見 Writing 規格的「沒有值的時候」 | — |
| 還在等的值 | `ProgressView()` | 「健康」的「分享」還在載入時（模擬器的畫面：`health-profile`） |

看過的例外只有一個：「行事曆」選哪一本行事曆，值的前面有那一本的色點，行程也用那個顏色畫（模擬器的畫面：`calendar-event`）。元件庫裡沒有這種值。

## 能不能改，看得出來

| 尾端 | 意思 | 用什麼 | iOS 的來源 |
|---|---|---|---|
| 沒有箭頭 | 只能看 | `LabeledContent` | 「設定」的「機型名稱」（模擬器的畫面：`settings-about`） |
| 上下箭頭 | 點了開選單，換一個值 | `Picker`。選項有圖示時加 `currentValueLabel:`，列上只留字 | 「行事曆」的「路程時間」（模擬器的畫面：`calendar-event`） |
| 向右箭頭 | 進下一頁 | 包在 `NavigationLink` 裡。下一頁選了或寫了就算數，按返回就回去，不放「儲存」 | 「設定」的「iOS版本」（模擬器的畫面：`settings-about`）；寫字的那一種是「語音內容」的「發音」（模擬器的畫面：`text-settings-pronunciation-written`、`text-settings-pronunciation-left`） |

## 不是 iOS 給的

全部是 iOS 給的。

## 參考

- [SwiftUI `LabeledContent`](https://developer.apple.com/documentation/swiftui/labeledcontent)
