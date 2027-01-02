# Undo

標題列上的還原按鈕，把剛做的事一件一件收回來，按住可以重做；搖一搖、三指往左滑、⌘Z 收回的是同一件，三指往右滑、⇧⌘Z 再做一次。層級：**原生加固定組法**：iOS 的工具列按鈕和還原符號，元件庫固定位置、什麼時候出現、搜尋時也留著。「備忘錄」也是這樣，[使用手冊](https://support.apple.com/118442)：「If you want to reverse a change you made in a note, tap the Undo button at the top of the screen. You can undo any changes that you made while you have the current note open.」

## 何時用

剛做的事沒有先問就做了，而且還得回去：移除、歸還、改狀態。[Alerts](https://developer.apple.com/design/human-interface-guidelines/alerts)：「Avoid displaying alerts for common, undoable actions」。

## 何時不用

做完了不用另外說。人本來就期待動作會成功，[Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback) 說只有夠重要的才特別確認，而且說在那件東西旁邊。

| 剛做了什麼 | 改用 |
|---|---|
| 同一個地方再按一次就回得去：開關、星號 | 不放，[Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)：「Provide undo and redo buttons only when necessary」 |
| 新增 | 新的那一筆出現在畫面上（`calendar-saved`、`contacts-new-saved` 的畫面） |

## 怎麼用

```swift
@State private var undos = Undos()

List { … }
    .navigationTitle("喜好項目")
    .searchable(text: $text)
    .undoButton($undos) {
        ToolbarItem(placement: .topBarTrailing) { ShareLink(item: link) }
    }

// 從清單移除，或把幾筆改成一樣的
undos.run("移除") { $items.remove([item.id]) }
let marked = chosen                                            // 選了哪幾個：重做時選取已經清空了
undos.run("標示") { $items.set(\.status, to: .done, of: marked) }

// 那一列可能不在畫面上：清單外面包 ScrollViewReader { list in … }，收回、重做以後就捲過去
undos.run("移除") { $items.remove([item.id])?.showing { list.scrollTo(item.id) } }

// 別的事：做完以後，用 return 交出怎麼收回
undos.run("歸還") {
    let before = loan
    loan = nil
    return { loan = before }
}
```

- 寫在 `.searchable` 後面，搜尋時標題列才會留著，[avoidHidingContent](https://developer.apple.com/documentation/swiftui/searchpresentationtoolbarbehavior/avoidhidingcontent)：「In iOS, this will avoid hiding content in the toolbar as it adapts to a search presentation」；測試：testWhileSearching。
- 別的按鈕都寫在它的括號裡，不另外寫 `.toolbar`，每一顆都要寫位置：標題列後面的用 `.topBarTrailing`，面板的 ✓ 用 `.confirmationAction`，左邊和下面的照原來的；沒有別的按鈕就不寫括號。這樣還原才會在它們前面。沒有寫位置，或另外寫 `.toolbar`，iOS 會把還原排到最後面，跟它們擠在同一塊玻璃裡；測試：testBesideOtherButtons。
- 寫在做完以後人看著的那一頁。動作做完會回到上一頁，就寫在上一頁，兩頁共用同一個值；面板關掉才看得到的，等面板關了再 `run`。
- 做一件加一件，按一次還原最後一件，[Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)：「Let people undo multiple times. Avoid placing unnecessary limits on the number of times people can undo or redo」；測試：testOneAfterTheOther。
- `run` 馬上做，重做時再做一次，所以要記的舊值（`before`）寫在大括號裡；選了哪幾個先在外面用 `let` 存好，重做時才是原來那幾個（測試：testDoingAgainMarksTheSameRows）。什麼都沒變就 `return nil`，不算一件；測試：testDoingAgainChangesNothingElse。
- 收回和重做都只動那一件：後來又加的、排的、改的都留著，不把整份換回舊的（`items = before`）。`$items.remove` 收回時只放回移除的那幾個，`$items.set` 只改回還在、也沒有再改過的那幾筆，跟 [registerUndo](https://developer.apple.com/documentation/foundation/undomanager/registerundo(withtarget:handler:)) 的例子一樣：「register an undo operation that adds an element back into a mutable array」；測試：testOnlyWhatWasTakenOutComesBack、testDoingAgainChangesNothingElse、testWhatWasChangedAgainStays。
- 那一步動過的東西後來都刪掉了，就沒有東西可以收回，也不能重做：按鈕換成再前面的一步；前面也沒有，又沒有可以重做的，就變灰。`$items.remove`、`$items.set` 自己知道；自己寫 `return` 的那一種，東西可能會不見就加 `isPossible:`，說它還在不在：`undos.run("改名", isPossible: { items.contains { $0.id == id } }) { … }`。別的步驟都留著。[Using Undo](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/UndoArchitecture/Articles/AppKitUndo.html)：「the graphic that was resized is no longer there and undoing the resize can’t have any visual effect」；測試：testNothingIsTakenBackThatIsGone、testOnlyTheStepOfWhatIsGoneIsPassedOver、testNothingIsLeftOfWhatWasMarkedAndDeleted。
- 那一頁只講一件東西，而且已經重新開始了（歸還以後又借一次），才把 `undos` 換成新的 `Undos()`：再收回上一次的歸還，會蓋掉這一次的借用。[Undo Manager](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/UndoArchitecture/Articles/UndoManager.html)：「applying a new change to an object invalidates the previous changes」。
- 放回原來上面那一個的後面；上面的都不在了，就放在原來那些的最前面。從 iOS 推導：[UndoManager](https://developer.apple.com/documentation/foundation/undomanager)「revert to the state of the last undo operation」；測試：testSortedRowsStayWhenOthersComeBack。
- 收回以後可以重做，不用另外寫：按住按鈕選「重做」、三指往右滑（[使用手冊](https://support.apple.com/zh-tw/guide/iphone/iph1a9cae52c/ios)：「重做最後的編輯：用三根手指向右滑動」）、⇧⌘Z、搖一搖。收回以後又做了別的事，就不能再重做，跟 iOS 一樣，[Undo Manager](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/UndoArchitecture/Articles/UndoManager.html)：「as soon as a new undo operation is registered, any existing redo stack is cleared」；測試：testIOSTakesBackAndDoesAgain、testTakingBackWithoutTheButton。兩頁並排時也算：在一頁做了事，另一頁剛收回的就不能再用 ⇧⌘Z、三指或搖一搖重做，那一頁的按鈕還可以，[undoManager](https://developer.apple.com/documentation/uikit/uiresponder/undomanager)：「By default, every window of an application has an undo manager: a shared object for managing undo and redo operations.」
- 放在那一頁的 `@State`，頁面關掉就一起沒有了，跟「備忘錄」一樣（[使用手冊](https://support.apple.com/118442)，最上面引的那一段）；大括號裡用到的東西也跟著放掉，不用自己清；測試：testClosedPageIsLetGo。兩頁共用時，兩頁都關掉才清；測試：testStaysUntilTheLastPageIsClosed。
- 搖一搖、三指和鍵盤不用另外接，收回的跟按鈕一樣。正在打字（搜尋欄也算）時先收回打的字：欄位有自己的 [undoManager](https://developer.apple.com/documentation/uikit/uiresponder/undomanager)。去了別的頁就不收回，也不重做，[Using Undo on iPhone](https://developer.apple.com/library/archive/documentation/Cocoa/Conceptual/UndoArchitecture/Articles/iPhoneUndo.html)：「It might seem peculiar if an undo operation in the list view undid a change to the author’s name that was made two screens away」；測試：testTakingBackWithoutTheButton。上面蓋著全螢幕的頁時照樣收回，跟 iOS 的文字欄位一樣；測試：testTakesBackBelowAnotherPageAsIOSDoes。沒有人在寫字，旁邊打開選單、面板或分享時就沒有鍵盤；測試：testNoKeyboardWhereNobodyWrites。
- 只寫那件事：「移除」「狀態」「3件」。「還原」「重做」由元件和 iOS 加在前面，[Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)：「you might create alert titles such as “Undo Name” or “Redo Address Change.”」。按鈕上只有符號，旁白讀「還原移除」；沒有可以還原的，就讀「重做移除」，因為點下去只有它。選單裡、搖一搖以後 iOS 問的，看得到的也是這幾個字；測試：testTakingBackWithoutTheButton。
- 手機第一次搖、按了「還原」，iOS 先不收回，出現一頁教人用三根手指點兩下，按「OK」關掉；在面板裡搖，連那一頁也不會出現。這是 iOS 的，每支手機只有一次，不用另外做：還沒收回就再搖一次；測試：testTakingBackWithoutTheButton。
- 還原後要看得到：那一列可能不在畫面上時，加 `.showing`，收回和重做以後都捲過去；自己寫 `return` 的，寫成 `undos.run("歸還", showing: { list.scrollTo(id) }) { … }`，[Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)：「it’s crucial to highlight the result of each undo and redo to keep people from thinking that the action had no effect」；測試：testRowThatCameBackIsSeen。
- 包了 `ScrollViewReader`，清單的資料在它外面先讀一次：`let items = items`。在裡面才讀，又放在 TabView 裡，分頁剛出現時改的那一次 iOS 27.3 會漏掉，移除的那一列還留著，到下一次改才不見。只在 `.navigationDestination` 裡讀的也一樣，要在 `NavigationStack` 外面先讀；測試：testListMissesWhatChangesAsTheTabsAppear、testPageMissesWhatChangesAsItOpens。
- 要告訴伺服器的，還原是再送一個反過來的要求，[UndoManager](https://developer.apple.com/documentation/foundation/undomanager)：「a networking library can undo a request by sending another request that invalidates the previous one」。寫在 `return` 裡，送到了才改畫面。送不到，Apple 沒寫怎麼辦，照別的要求失敗時一樣：用 `.alert` 說「無法還原」，裡面有「再試一次」和「取消」。「再試一次」要放在那裡，因為還原按鈕不會再收回它：一按，那一步就移到重做那一邊，不等結果，跟 iOS 一樣，[undoNestedGroup()](https://developer.apple.com/documentation/foundation/undomanager/undonestedgroup())：「recording the operations on the redo stack as a single group」。

不用錄「最長的字」：按鈕只有圖示；選單只有一行，寫的是剛做的那件事，都很短。

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `detail`、`sheet` | 收回剛才在這一頁改的 | [備忘錄的還原](https://support.apple.com/zh-tw/118442) | 什麼時候放 | Pages、Numbers、Keynote（按鈕一直在，沒有東西可以還原時是灰的） |
| `redo` | 收回以後又改變主意，再做一次 | [Pages 的「重做」](https://support.apple.com/zh-tw/guide/pages-iphone/tana7e101d4c/ios) | 按住「還原」打開選單 | 備忘錄（使用手冊只寫了還原） |
| `list`、`searching` | 拿回剛才移除的一件東西 | [「提醒事項」刪除一個項目以後](https://support.apple.com/zh-tw/guide/iphone/iph51b488c05/ios)：「若要立即還原動作，用三指點一下或晃動 iPhone。」手冊沒有寫按鈕，畫面上看不出來可以還原，所以按鈕照「備忘錄」的放 | 搖一搖、三指、⌘Z | [「郵件」](https://support.apple.com/zh-tw/guide/iphone/iphb02be90ba/ios)（過後才去「垃圾桶」找）、「訊息」的「最近刪除」（也是過後才去找）、備忘錄（收回改過的字） |

## 從 iOS 拿的

| 東西 | iOS 的來源 | 值 |
|---|---|---|
| 位置 | [Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)：「use the standard system-provided symbols and put the buttons in a toolbar」 | 標題列的後面，自己一塊玻璃，分享和「更多」是另一塊；「備忘錄」的圖就是這樣（[使用手冊](https://support.apple.com/zh-tw/118442)），由 `ToolbarItem`、`ToolbarSpacer` 排；大小和兩塊玻璃之間的距離跟「提醒事項」的標題列一樣，實測：undo-width、undo-height、undo-beside-width、undo-sheet-beside-width、undo-beside-gap |
| 圖示 | [Icons](https://developer.apple.com/design/human-interface-guidelines/icons) 給還原和重做的符號 | `arrow.uturn.backward`、`arrow.uturn.forward` |
| 搖一搖、三指往左或往右滑、⌘Z、⇧⌘Z | [Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)：「people can use a three-finger swipe to initiate an undo or redo, or shake their iPhone」 | 由 iOS 的 `UndoManager` 做；測試：testTakingBackWithoutTheButton（⌘Z、⇧⌘Z 和搖一搖）、testShakingInASheet、testWhileSearching（關掉搜尋、沒在打字以後才搖）；模擬器量不到：測試沒有三根手指 |
| 「還原」 | iOS 自己的字；測試：testWordsOfWriting | 後面接剛做的那件事 |
| 「重做」 | [redoMenuTitle(forUndoActionName:)](https://developer.apple.com/documentation/foundation/undomanager/redomenutitle(forundoactionname:))：「the localized title of the Redo menu command」 | 「重做移除」，跟搖一搖以後 iOS 問的一樣 |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 什麼時候放 | 第一次有東西可以還原時出現，留到離開這一頁；沒有可以還原的，也沒有可以重做的，就變灰 | 有：「備忘錄」的圖有時有這顆，有時沒有，Apple 沒寫什麼時候；Pages、Numbers、Keynote 一直放著，沒有東西時是灰的 | 沒做過事的人用不到；做過以後拿掉，摺起來的 iPhone Duo 上「分享」會移到手指下面，再按一次就按錯 | 從 iOS 推導：[有這顆的圖](https://support.apple.com/zh-tw/118442)、[沒有的圖](https://support.apple.com/zh-tw/guide/iphone/iph1a9cae52c/ios)，[Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)「Provide undo and redo buttons only when necessary」，[iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo)「Controls that disappear or shift dramatically are harder to find and track, so favor small adjustments over rearrangement.」；測試：testOneAfterTheOther、testBesideOtherButtons；位置：跟「備忘錄」一樣，標題列的後面，在分享的前面（[使用手冊](https://support.apple.com/zh-tw/118442)），由 `ToolbarItem` 排 |
| 重做 | 跟「還原」同一顆：點一下還原，按住出現選單，裡面是「重做移除」。沒有可以還原的，點一下就打開那個選單 | 有：[Pages](https://support.apple.com/zh-tw/guide/pages-iphone/tana7e101d4c/ios)「重做上一個動作： 按住 ⋯ 然後點一下「重做」」。沒有可以還原的時候點一下會怎樣，Apple 沒寫；「備忘錄」的[使用手冊](https://support.apple.com/118442)只寫了還原 | 標題列不用多一顆。都還原了還可以重做，按鈕就不是灰的，點了要有反應 | 從 iOS 推導：[Pull-down buttons](https://developer.apple.com/design/human-interface-guidelines/pull-down-buttons)「You can also let people reveal a pull-down menu by performing a specific gesture on a button」，由 [`Menu`](https://developer.apple.com/documentation/swiftui/menu) 做：「the menu presentation will happen on a secondary gesture, such as on long press」；[Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)「a document-based app might use menu item labels like Undo Typing or Redo Bold」；測試：testDoingAgainWithTheButton、testButtonLooksAsAnyOther；位置：跟 Pages 一樣，在「還原」那一顆的選單裡（[使用手冊](https://support.apple.com/zh-tw/guide/pages-iphone/tana7e101d4c/ios)） |
