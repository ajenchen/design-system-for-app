# Undo

標題列上的還原按鈕，把剛做的事一件一件收回來；搖一搖、三指往左滑、⌘Z 收回的是同一件。層級：**原生加固定組法**：iOS 的工具列按鈕和還原符號，元件庫固定位置、什麼時候出現、搜尋時也留著。「備忘錄」也是這樣，[使用手冊](https://support.apple.com/118442)：「If you want to reverse a change you made in a note, tap the Undo button at the top of the screen. You can undo any changes that you made while you have the current note open.」

## 何時用

剛做的事沒有先問就做了，而且還得回去：移除、歸還、改狀態。[Alerts](https://developer.apple.com/design/human-interface-guidelines/alerts)：「Avoid displaying alerts for common, undoable actions」。

## 何時不用

做完了不用另外說。人本來就期待動作會成功，[Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback) 說只有夠重要的才特別確認，而且說在那件東西旁邊。

| 剛做了什麼 | 改用 |
|---|---|
| 同一個地方再按一次就回得去：開關、星號 | 不放，[Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)：「Provide undo and redo buttons only when necessary」 |
| 新增 | 新的那一筆出現在畫面上（`calendar-saved`、`contacts-new-saved` 的畫面） |
| 失敗 | 在失敗的地方說：欄位下面的字、`Notice`、`ContentState`；沒有地方可以說才用 `Alert.spec.md` |

## 怎麼用

```swift
@State private var undos: [Undo] = []

List { … }
    .navigationTitle("喜好項目")
    .searchable(text: $text)
    .undoButton($undos) {
        ToolbarItem(placement: .topBarTrailing) { ShareLink(item: link) }
    }

undos.append(Undo("移除") { restore() })
```

- 寫在 `.searchable` 後面，搜尋時標題列才會留著，[searchPresentationToolbarBehavior](https://developer.apple.com/documentation/swiftui/view/searchpresentationtoolbarbehavior(_:))：「By default on iOS, a toolbar may hide parts of its content when presenting search to focus on searching」。
- 標題列上別的按鈕寫在它的括號裡，每一顆都寫 `placement: .topBarTrailing`，不另外寫 `.toolbar`；沒有別的按鈕就不寫括號。這樣還原才會在它們前面。沒有寫位置，或另外寫 `.toolbar`，iOS 會把還原排到最後面，跟它們擠在同一塊玻璃裡；五種寫法都錄過，寫在一起、每一顆都有位置的才對；測試：testBesideOtherButtons。
- 寫在做完以後人看著的那一頁。動作做完會回到上一頁，就寫在上一頁，兩頁共用同一個值；面板關掉才看得到的，等面板關了再加。
- 做一件加一件，按一次還原最後一件，[Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)：「Let people undo multiple times. Avoid placing unnecessary limits on the number of times people can undo or redo」；測試：testOneAfterTheOther。
- 放在那一頁的 `@State`，頁面關掉就一起沒有了，跟「備忘錄」一樣，[使用手冊](https://support.apple.com/118442)：「You can undo any changes that you made while you have the current note open」。
- 不用另外接搖一搖、三指往左滑和鍵盤的 ⌘Z，元件跟 iOS 的 `undoManager` 說這顆按鈕現在會收回什麼。按鈕不在或不能按的時候（都收回了、去了別的頁、被面板蓋住），這三種也不會收回這一頁的事，[Using Undo on iPhone](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/UndoArchitecture/Articles/iPhoneUndo.html)：「It might seem peculiar if an undo operation in the list view undid a change to the author’s name that was made two screens away」；測試：testTakingBackWithoutTheButton、testNothingIsTakenBackBehindASheet。
- 正在打字時，這三種先收回打的字，因為欄位有自己的 `undoManager`，[undoManager](https://developer.apple.com/documentation/uikit/uiresponder/undomanager)：「instances of UITextField have their own undo manager that’s cleared when the text field resigns first-responder status」。
- 只寫那件事：「移除」「狀態」「3件」。「還原」由元件和 iOS 加在前面，[Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)：「you might create alert titles such as “Undo Name” or “Redo Address Change.”」。畫面上只有符號，「還原移除」給旁白讀，搖一搖以後 iOS 問的也是這幾個字，[Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)：「Help people predict the results of undo and redo as much as possible」。
- 還原後要看得到：那一列可能不在畫面上時，在還原的那段程式裡也捲過去，[Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)：「it’s crucial to highlight the result of each undo and redo to keep people from thinking that the action had no effect」。

不用錄「最長的字」：按鈕只有圖示，名稱只給旁白讀。

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `detail`、`sheet` | 收回剛才在這一頁改的 | [備忘錄的還原](https://support.apple.com/zh-tw/118442) | 什麼時候放 | Pages、Numbers、Keynote（按鈕一直在，沒有東西可以還原時是灰的） |
| `list`、`searching` | 拿回剛才移除的一件東西 | 沒有找到 | 什麼時候放 | [「郵件」](https://support.apple.com/zh-tw/guide/iphone/iphb02be90ba/ios)（過後才去「垃圾桶」找）、「訊息」的「最近刪除」（也是過後才去找）、備忘錄（收回改過的字）、搖一搖（[Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)：「describe the result in the alert that displays when people shake the device」；app 有支援才會問，畫面上看不出來可以搖） |

## 從 iOS 拿的

| 東西 | iOS 的來源 | 值 |
|---|---|---|
| 位置 | [Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)：「use the standard system-provided symbols and put the buttons in a toolbar」 | 標題列的後面，自己一塊玻璃，分享和「更多」是另一塊；「備忘錄」的圖就是這樣（[使用手冊](https://support.apple.com/zh-tw/118442)），由 `ToolbarItem`、`ToolbarSpacer` 排；大小和兩塊玻璃之間的距離跟「提醒事項」的「編輯」和「搜尋」一樣，實測：undo-width、undo-height、undo-beside-width、undo-sheet-beside-width、undo-beside-gap |
| 圖示 | [Icons](https://developer.apple.com/design/human-interface-guidelines/icons) 給還原的符號 | `arrow.uturn.backward` |
| 搖一搖、三指往左滑、⌘Z | [Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)：「people can use a three-finger swipe to initiate an undo or redo, or shake their iPhone」 | 收回的跟按鈕一樣，也跟按鈕一起結束，由 iOS 的 `UndoManager` 做；測試：testTakingBackWithoutTheButton（⌘Z 和搖一搖）、testShakingInASheet、testWhileSearching（搜尋結束以後）；模擬器量不到：測試沒有三根手指 |
| 「還原」 | iOS 自己的字；測試：testWordsOfWriting | 後面接剛做的那件事 |
| 搜尋時 | [avoidHidingContent](https://developer.apple.com/documentation/swiftui/searchpresentationtoolbarbehavior/avoidhidingcontent)：「In iOS, this will avoid hiding content in the toolbar as it adapts to a search presentation」；測試：testWhileSearching | 標題列留著 |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 什麼時候放 | 第一次有東西可以還原時出現，留到離開這一頁；都還原了就變灰 | 有：「備忘錄」的圖有時有這顆，有時沒有，Apple 沒寫什麼時候；Pages、Numbers、Keynote 一直放著，沒有東西時是灰的 | 沒做過事的人用不到；做過以後拿掉，摺起來的 iPhone Duo 上「分享」會移到手指下面，再按一次就按錯 | 從 iOS 推導：[有這顆的圖](https://support.apple.com/zh-tw/118442)、[沒有的圖](https://support.apple.com/zh-tw/guide/iphone/iph1a9cae52c/ios)，[Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)「Provide undo and redo buttons only when necessary」，[iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo)「Controls that disappear or shift dramatically are harder to find and track, so favor small adjustments over rearrangement.」；測試：testOneAfterTheOther、testBesideOtherButtons；位置：跟「備忘錄」一樣，標題列的後面，在分享的前面（[使用手冊](https://support.apple.com/zh-tw/118442)），由 `ToolbarItem` 排 |

## 參考

- Apple：[Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)（用系統的符號，放在工具列；說清楚會還原什麼；可以一直還原）、[Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback)
