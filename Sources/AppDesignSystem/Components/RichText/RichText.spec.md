# RichText

有格式、清單和連結的文字：`RichText` 只能讀，`RichTextEditor` 可以讀也可以寫。層級：**原生加固定組法**。留在 UIKit 的 [UITextView](https://developer.apple.com/documentation/uikit/uitextview)，只因為清單：SwiftUI 的 `TextEditor` 能寫有格式的文字，可是它的[文字屬性](https://developer.apple.com/documentation/foundation/attributescopes/swiftuiattributes)裡沒有清單。

## 怎麼用

```swift
// 只能讀：沒有字就整段不放
if !item.about.characters.isEmpty {
    Section("說明") { RichText(item.about) }
}

// 可以寫，在頁面上：標題一直在，寫了字也看得出是哪一段
Section("說明") {
    RichTextEditor("說明", text: $item.about, prompt: "選填")
}

// 可以寫，在表單裡：還沒寫的時候，欄位裡就是「說明」
Section {
    RichTextEditor("說明", text: $item.about)
        .fieldError(tooMany > 0 ? "說明太長，請刪掉\(tooMany)個字元。" : nil)
}
```

- **何時不用**：只有字的用 [Text](https://developer.apple.com/documentation/swiftui/text)：「A view that displays one or more lines of read-only text.」寫沒有格式的字，見 `TextEditor.spec.md`。清單裡的預覽用 `Text(String(about.characters)).lineLimit(2)`：字級一律是內文，`.font`、`.foregroundStyle` 和 `.lineLimit` 在這裡沒有作用。
- 放在 `List` 或 `Form` 的一列：跟著字長高，由頁面捲動，正在寫的那一行留在鍵盤和「格式」上面，跟「聯絡人」的附註一樣（`contacts-edit-note`）。實測：keyboard-gap；測試：testLongTextStaysAboveTheKeyboard
- 頁面怎麼放、什麼時候有「完成」，見 `TextField.spec.md` 的「直接寫在頁面上」。
- **存起來的樣子**：每一行是一段。粗體、斜體和刪除線是 `inlinePresentationIntent`（跟 Markdown 讀進來的一樣），底線是 UIKit 的 `uiKit.underlineStyle`，連結是 `link`，沒有別的屬性。SwiftUI 也有一個 `underlineStyle`，讀得到，改過以後存成 UIKit 的。清單的那一行存成「- 手套」「1. 量尺寸」，編號從第一項的數字往下數，後面寫的數字不看；寄信、存成純文字都不會不見；底線在 Markdown 裡沒有寫法，存成 Markdown 會不見。測試：testLineOfSwiftUIIsKept、testNumbersCountFromTheFirst
- 打開不會改到原本的文字，真的改了才寫回去。所以在表單裡 `draft != text` 就代表有修改，可以直接給 `.sheetCancelButton(hasChanges:)`。
- 兩個都自己收按下去的動作（寫、選取、連結），外面不要再包按鈕。
- Markdown 用 `AttributedString(markdown:options:)` 加 `.inlineOnlyPreservingWhitespace` 讀，才會留住換行。使用者打的純文字不要當 Markdown 讀，`2*3*4` 會少掉星號。

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `reading` | 讀和寫一件東西的長說明 | 「聯絡人」的附註（`contacts-edit-note`） | 字從哪裡開始 | — |
| `empty` | 還沒寫的說明 | 「行事曆」新增行程的「附註」（`values-calendar-empty-2`） | 還沒寫的時候，欄位裡就是名稱 | 「聯絡人」的附註 |
| `editing`、`writing` | 寫的時候把幾個字變粗、加底線 | [「郵件」](https://support.apple.com/guide/iphone/iph8580f163b/ios)、[備忘錄](https://support.apple.com/guide/iphone/iph1a9cae52c/ios) | 「格式」按鈕 | Pages |
| `editing`、`writing` | 在寫的字上加連結，之後再改 | [備忘錄的加入連結](https://support.apple.com/guide/iphone/add-links-iph908d1558b/ios) | 加入和編輯連結 | — |
| `writing` | 打「- 」就開始一份清單 | [iPhone 上的 Pages](https://support.apple.com/guide/pages-iphone/format-lists-tan724896ee/ios) | 打字就開始清單 | 備忘錄 |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 用 UIKit 的文字畫面 | `UITextView`，清單由 [NSTextList](https://developer.apple.com/documentation/uikit/nstextlist) 排，縮排和編號都是 iOS 的；編號後面有一個點，跟 iOS 的格式面板選出來的一樣（測試：testPanelOfIOSStartsAList） | 有：`Text` 和 `TextEditor`，但是同一份清單在它們裡面沒有項目符號，也沒有縮排 | 清單要看得出是清單，換行後對齊上一行的字 | 從 iOS 推導：`NSTextList` 自己畫的清單，三種放在一起看 `richtext-lists-swiftui`；實測：list-left |
| 字從哪裡開始 | 貼著 `UITextView` 的左邊和上面，內距只有那一列的：跟名稱差 0，第一行在文字畫面的上面下來 2.67，離卡片左邊 21、右邊 28、上面 18、下面 19，清單的符號 32 | 有：`UITextView` 自己在左右留 5、上下留 8，所以是左邊 26、右邊 40、上面 26、下面 27，清單的符號 37（`richtext-lists-ios`）；`TextField` 不留 | 列已經有內距，字要跟名稱和別的列對齊 | 從 iOS 推導：「聯絡人」的附註也沒有留（`contacts-edit-note`）；實測：text-left、text-top |
| 留下來的格式 | 粗體、斜體、底線、刪除線、連結和清單，用 iOS 自己的選單和格式面板。字體、大小、顏色、對齊、縮排和螢光標記不留，貼上的也不留 | 有：貼上的全部留著，面板裡也全都有。「備忘錄」的標題樣式和引用區塊，iOS 沒有給 app：標題的[樣式](https://developer.apple.com/documentation/uikit/uitextformattingviewcontroller/formattingstyle)要自己定，引用區塊面板裡沒有 | 寫死的大小、縮排、顏色和對齊，跟不了每個人的字級、深色模式和文字方向；螢光標記在 `AttributedString` 裡沒有[屬性](https://developer.apple.com/documentation/foundation/attributescopes/uikitattributes)可以存 | 從 iOS 推導：`Font.body` 跟著字級變大，`Color.primary` 跟著深色模式變色；測試：testSelectedTextHasTheFormatsOfIOS；位置：不放東西 |
| 中文的強調 | 用粗體，斜體留給英文，例如外文書名 | 有：`.italic()`，但是中文跟沒有設定時一樣 | 設成斜體看不出來 | iOS 壞掉：iosfaults-chinese-italic |
| 「格式」按鈕 | 正在寫的時候在鍵盤上面的橫條裡，打開 iOS 的 [UITextFormattingViewController](https://developer.apple.com/documentation/uikit/uitextformattingviewcontroller)；選了什麼由我們寫進文字。面板打開的時候頁面不變暗，還可以選別的字，跟 iOS 自己打開時一樣；按了「完成」或去別的頁，面板一起關掉，鍵盤不再出來。橫條是 iOS 的 `UIToolbar`，用 [`inputAccessoryView`](https://developer.apple.com/documentation/uikit/uitextview/inputaccessoryview) 放上去：「you could use this property to attach a custom toolbar to the keyboard」。只有一顆，玻璃寬 52，字離玻璃的左右邊 9，玻璃離鍵盤 8。iPad 不放，它的鍵盤自己有「格式」。文字的選單裡也有「格式」 | 沒有：iPhone 只從文字的選單打開面板，橫條由 app 自己放。「郵件」的有三顆，玻璃寬 174，字離玻璃的左邊 17、右邊 122。iPad 的鍵盤自己就有，在最上面一排（`richtext-writing-ipad`） | 不知道選單裡有「格式」的人也找得到 | 從 iOS 推導：[「郵件」](https://support.apple.com/guide/iphone/iph8580f163b/ios)和[「備忘錄」](https://support.apple.com/guide/iphone/iph1a9cae52c/ios)正在寫的時候，鍵盤上面的橫條第一個就是「格式」；測試：testFormatButtonOpensThePanel；位置：跟「郵件」一樣，在鍵盤上面靠右（[圖](https://support.apple.com/guide/iphone/iph8580f163b/ios)），玻璃由 `UIToolbar` 畫；離鍵盤 8，跟 iOS 自己的搜尋欄一樣；實測：format-bar-gap |
| 收回選好的格式 | 從面板選的清單和刪除線、加入和移除的連結、拖到同一段文字別處的字，跟打的字一樣，用搖一搖、三指往左滑和 ⌘Z 一件一件收回，也可以重做。打「- 」開始的清單，收回一次是打的「- 」：接著寫的字排在它後面，不再變成清單；存起來的字一樣，所以下次打開還是清單。貼上的，收回一次就全部回去。清單裡的換行、在最前面那一項開頭的刪除，和一次改到清單的好幾行，也由我們做 | 有：打的字、粗體、斜體和底線，`UITextView` 自己記；直接寫進 `textStorage` 的它不記，它在清單裡放進和拿掉的空白也不記。只用 `UITextView` 也這樣（iOS 27.3 試過）：再往回收，app 就停掉；在一項的字前面換行，再往回收會拿錯一個字，然後收不動。接起來的，它收回時只還字，不還清單。拖到別處的字它不記，也忘掉更早的步驟 | 收回的順序才跟做的順序一樣 | Apple 規範：[Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)「Let people undo multiple times. Avoid placing unnecessary limits on the number of times people can undo or redo」「People generally expect to undo every action they’ve performed」；測試：testListsAreTakenBack、testAnyOrderIsTakenBack、testListIsTakenBack、testTypedListIsTakenBack、testEveryListIsTakenBack、testDraggedLinesAreTakenBack、testDraggedWordsComeBehindTheLastItem；位置：不放東西 |
| 打字就開始清單 | 在一行的開頭打或貼上「- 」「• 」「* 」（存成「• 」）或「1. 」，沒有字也看得到記號，把字刪光也一樣；貼在一行的中間，記號照樣留著，是字 | 沒有：只能從選單的「格式」打開面板來選。最後一行還沒有字的時候，`UITextView` 不畫記號；貼進最後一個空行時，它在前面多放一行空的 | 邊寫邊開始，不用停下來找按鈕 | 從 iOS 推導：[iPhone 上的 Pages](https://support.apple.com/guide/pages-iphone/format-lists-tan724896ee/ios)「Tap where you want your list to begin, then type a dash, or a letter or number followed by a period」，空白之後才開始是[「備忘錄」的清單](https://support.apple.com/guide/icloud/mmcd9c9e9b71/icloud)「Type a hyphen followed by a space」；測試：testListsInOurEditor、testMarkerStandsThereBeforeTheFirstWord、testPastedLineKeepsItsNumber、testPanelOfIOSStartsAList、testEveryListIsTakenBack；位置：不放東西 |
| 書寫工具 | 改寫的時候不整理清單，也不存，結束才做一次 | 有：`UITextView` 自己給，改寫途中就換掉字 | 途中的字還沒有選好 | Apple 規範：[isWritingToolsActive](https://developer.apple.com/documentation/uikit/uitextview/iswritingtoolsactive)「You might use this property to prevent your app from performing actions that interfere with those changes. For example, you might stop synchronizing text to iCloud while the UI is active.」；模擬器量不到：選單裡沒有書寫工具，還沒試；位置：不放東西 |
| 打開連結 | 交給 SwiftUI 的 `openURL`，app 可以自己決定打開什麼 | 有：`UITextView` 點了連結就打開，長按是它的選單，可以編輯的文字也一樣，正在寫的時候點也會打開；但是不經過 `openURL` | 跟 `Text` 的連結走同一條路 | Apple 規範：[OpenURLAction](https://developer.apple.com/documentation/swiftui/openurlaction)「Any views that read the action from the environment, including the built-in Link view and Text views with markdown links, or links in attributed strings, use your action.」；測試：testLinkOpensAndTextBesideItIsWritten、testLinkUnderAFingerIsChanged；模擬器量不到：是不是每次長按都有選單，在模擬器裡 iOS 有時候自己收掉選單、放開時打開連結；正在寫的時候選單會打開，但是過幾秒自己關掉、回去接著寫。沒有我們的東西的 `UITextView` 兩樣都一樣，所以不另外處理；位置：不放東西 |
| 加入和編輯連結 | 選了字，或只放了游標，選單裡都有「加入連結」，打開一張 `.sheet`：左邊關閉、右邊完成，兩格是「連結至」和「名稱」；名稱空著就用網址，沒寫 `https://` 就補上，「example.com:8080」也是；`mailto:`、`tel:` 這種開頭照樣留著。連結的選單裡是「編輯連結」和「移除連結」 | 沒有：`UITextView` 只會顯示和打開連結，格式面板裡也沒有連結 | 要有地方加連結 | 從 iOS 推導：[「備忘錄」的加入連結](https://support.apple.com/guide/iphone/add-links-iph908d1558b/ios)「tap Add Link, then enter the URL to specify the link destination」「To edit or remove the link, touch and hold the link」，那一頁的圖就是這張 `.sheet`；測試：testLinkIsAddedFromTheMenu、testLinkUnderAFingerIsChanged；模擬器量不到：模擬器沒有「備忘錄」；位置：跟「備忘錄」一樣，指令在選單裡，兩格上下排，關閉在左、完成在右，隔多遠由 `Form`、`ToolbarItem` 排（[圖](https://support.apple.com/guide/iphone/add-links-iph908d1558b/ios)） |
| 提示字 | 跟 `axis: .vertical` 的 `TextField` 一樣：同一個顏色、同一個位置，放不進一行就截斷，所以只寫幾個字 | 沒有 | `UITextView` 沒有提示字 | 從 iOS 推導：可以寫好幾行的 `TextField` 的提示字（`richtext-long-prompt`）；實測：prompt-colour、prompt-left、prompt-bottom、prompt-height |

## 無障礙

- `RichTextEditor` 的第一個參數是旁白讀的名稱。[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)：「Provide alternative labels for all key interface elements」
- 打開「粗體文字」，字跟著變粗，選的粗體再粗一級；存起來的粗體只有選的那些。[Typography](https://developer.apple.com/design/human-interface-guidelines/typography)：「System fonts automatically support Dynamic Type (where available) and respond when people turn on accessibility features, such as Bold Text.」測試：testBoldTextOfThePhoneIsNotKept
