# Tip

教人一個還沒發現的功能，用過或關掉就不再出現。層級：**原生**，直接用 TipKit。什麼時候出現、出現幾次、關掉後記住，TipKit 都有，自己做反而會漏。

## 何時用

- 新功能，或不容易發現的功能，[Offering help](https://developer.apple.com/design/human-interface-guidelines/offering-help)：「Tips are a great way to teach people about new or less obvious features」。
- 三步以內做得完，一兩句話說得清楚，[Offering help](https://developer.apple.com/design/human-interface-guidelines/offering-help)：「If a feature requires more than three actions, it’s probably too complicated for a tip」。

## 何時不用

| 情況 | 改用 |
|---|---|
| 每次都可能需要，或沒看到就會做錯的說明 | 寫在 `Section` 的 `footer`。Tip 關掉就不再出現，[TipKit](https://developer.apple.com/documentation/tipkit/highlightingappfeatureswithtipkit)：「A tip dismissed by the user won’t appear again」 |
| 狀態或問題 | `Notice`，[Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback)：「near the items it describes」 |
| 廣告、更新紀錄 | 不放，[Offering help](https://developer.apple.com/design/human-interface-guidelines/offering-help)：「avoid including content that’s promotional」 |

## 選哪一種

| 項目 | 放在內容裡 `TipView` | 指著按鈕 `.popoverTip` | Apple 怎麼說 |
|---|---|---|---|
| 什麼時候 | 盡量用這個，不蓋住東西 | 內容不能被推開 | [TipKit](https://developer.apple.com/documentation/tipkit/highlightingappfeatureswithtipkit)「Use this style of tip whenever possible to avoid covering UI elements」；[Offering help](https://developer.apple.com/design/human-interface-guidelines/offering-help)「Display a popover tip when you want to preserve the content flow」 |
| 位置 | 它說的那個功能旁邊，自己一個 `Section` | 掛在那顆按鈕上，標題列的也一樣 | [TipKit](https://developer.apple.com/documentation/tipkit/highlightingappfeatureswithtipkit)「next to the feature to highlight」；[TipKit](https://developer.apple.com/documentation/tipkit/highlightingappfeatureswithtipkit)「Place the tip on the feature to highlight」 |
| 底 | 在 `List` 裡用清單的卡片，跟旁邊的一樣（實測：tip-ground）。提示自己的灰色要拿掉：淺色時跟頁面同一個灰，看不出是卡片。不在 `List` 裡就不改 | 不改 | [Color](https://developer.apple.com/design/human-interface-guidelines/color)「use the grouped background colors ⋯ when you have a grouped table view; otherwise, use the system set of background colors」「Secondary for grouping content or elements within the overall view」；[tipBackground(_:)](https://developer.apple.com/documentation/swiftui/view/tipbackground(_:))「Sets the tip’s view background to a style」 |
| 圖示 | 用實心的 | 按鈕上已經有了就不放 | [Offering help](https://developer.apple.com/design/human-interface-guidelines/offering-help)「avoid repeating the same image in both the tip and the UI」 |
| 動作 | 有設定可以改，或有更多可以看，才放 | 同左 | [Offering help](https://developer.apple.com/design/human-interface-guidelines/offering-help)「Buttons can take people directly to the settings where they make adjustments」 |

## 怎麼用

```swift
// App 的 init 做一次
try? Tips.configure([.displayFrequency(.daily)])

struct ReminderTip: Tip {
    @Parameter static var hasBorrowed = false
    var title: Text { Text("到期前收到提醒") }
    var message: Text? { Text("器材到期的前一天通知你。") }
    var image: Image? { Image(systemName: "bell.fill") }
    var rules: [Rule] { #Rule(Self.$hasBorrowed) { $0 } }
}

Section { TipView(tip).tipBackground(Color.clear).listRowInsets(EdgeInsets()) }

Button("選取件地點", systemImage: "mappin.and.ellipse") { … tip.invalidate(reason: .actionPerformed) }
    .popoverTip(tip)

// 標題列上只有圖示的按鈕
Button { … } label: { Image(systemName: "mappin.and.ellipse") }
    .accessibilityLabel("選取件地點")
    .popoverTip(tip)
```

- 標題列上只有圖示的按鈕，圖示寫成 `Image`。寫成 `Button(_:systemImage:)`，iOS 27.3 不顯示提示，也不報錯。測試：testTipPointsAtTitleBarButton。
- 一定要有條件（`rules`）：借過東西的人才需要知道提醒，[Offering help](https://developer.apple.com/design/human-interface-guidelines/offering-help)：「Define rules to help ensure your tips reach the intended audience」。
- 人做了那件事，就用 `invalidate(reason: .actionPerformed)` 收掉，[Offering help](https://developer.apple.com/design/human-interface-guidelines/offering-help)：「people who’ve already used a feature won’t appreciate viewing a tip that describes it」。
- 有好幾則時設定多久出現一次，`.displayFrequency(.daily)`，[Offering help](https://developer.apple.com/design/human-interface-guidelines/offering-help)：「for example, once every 24 hours」。
- 標題寫能做到什麼：「到期前收到提醒」，不是「提醒功能」，[Offering help](https://developer.apple.com/design/human-interface-guidelines/offering-help)：「Use direct, action-oriented language to describe what the feature does and explain how to use it」。

## 不是 iOS 給的

全部是 iOS 給的。
