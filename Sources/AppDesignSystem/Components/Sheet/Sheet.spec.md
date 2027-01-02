# Sheet

離開目前的畫面一下，做完一件小事再回來。層級：**原生**：`.sheet`。元件庫只補一件：捨棄更動前先問的取消按鈕。

## 用哪一種

| 情況 | 用 | 依據 |
|---|---|---|
| 做一件事：建立、編輯、挑選，寫一則心得也算 | `.sheet` | Sheets：「A sheet helps people perform a scoped task that’s closely related to their current context」 |
| 寬的畫面上，只看一下按鈕旁邊的幾句話（`popover`） | `.popover`。裡面有要填的就用 `.sheet`：點旁邊，`.popover` 就關掉了 | [Popovers](https://developer.apple.com/design/human-interface-guidelines/popovers)：「People can unintentionally dismiss a nonmodal popover by clicking or tapping outside its bounds. Discard people’s work only when they click or tap an explicit Cancel button.」 |
| 拍照、看影片、一次做完的很多步驟 | `.fullScreenCover` | Sheets：「a full-screen style of modal view that can work well to display content like videos, photos, or camera views or to help people perform multistep tasks」 |
| 一次做不完，改天或換一台裝置再繼續 | 不用面板：它是清單裡的一筆，推進去一頁，邊寫邊存 | Modality：「Aim to keep modal tasks simple, short, and streamlined」；[File management](https://developer.apple.com/design/human-interface-guidelines/file-management)「automatically perform periodic saves while they’re editing」 |
| 只是確認 | 見 `Alert.spec.md` | Action sheets：「Use an action sheet — not an alert — to offer choices related to an intentional action」 |
| 面板裡還要再選東西 | 推到面板裡的下一頁，不再開一個面板（`next-page`） | Sheets：「Display only one sheet at a time from the main interface」 |

## 怎麼用

```swift
.sheet(isPresented: $showsForm) {
    NavigationStack {
        Form { … }
            .navigationTitle("借用三腳架")
            .navigationBarTitleDisplayMode(.inline)
            .sheetCancelButton(hasChanges: draft != Draft(), question: "確定要捨棄這次借用嗎？")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("確認借用", systemImage: "checkmark", role: .confirm) { … }
                        .disabled(!draft.isValid)
                }
            }
    }
}
```

| 要決定的事 | 規則 | 依據 |
|---|---|---|
| 取消，左邊 | 填過或選過的東西會不見：`.sheetCancelButton(hasChanges:question:)`，位置由 `.cancellationAction` 排。`question` 只給新的東西寫，改舊的東西會問「確定要捨棄更動嗎？」 | 模擬器的畫面：`calendar-new-discard`「確定要捨棄新的行程嗎？」、`pulled-contacts-1`「確定要捨棄新的聯絡人嗎？」，按鈕都是「捨棄所作更動」；cancel：「a cancel action implies progress will be lost by performing the operation」；Sheets：「the Cancel button belongs on the leading edge of the top toolbar」 |
| 確認，右邊；關閉，左邊 | 確認跟取消一起出現，名稱寫動作。什麼都不會不見的才用關閉。寫法見 NavigationBar 規格的「動作放哪裡」 | Sheets：「the Done button belongs on the trailing edge」；close：「a close operation doesn’t lose progress for a user」 |
| 標題 | 寫正在做的事 | Modality：「provide a title that names the modal view’s task」 |
| 高度 | 不寫 `.presentationDetents`，由 iOS 決定：iPhone 上是全高。要看著後面那一頁的才加 `.medium`，例如地圖 | Sheets：「Sheets automatically support the large detent.」；[Maps](https://developer.apple.com/design/human-interface-guidelines/maps)「Keep the location on your map visible when displaying a place card.」；模擬器的畫面：`calendar-new`、`contacts-new` |
| 寬的畫面上，`.popover` 多大 | 裡面是 `List` 就自己寫 `.frame(idealWidth:idealHeight:)`，寫在最外面，也就是 `NavigationStack` 外面。寬到字不會被切掉；高跟內容一樣，在清單上用 `.onScrollGeometryChange` 量：`contentSize.height` 加 `contentInsets` 的上和下，因為標題和列在 iPad、iPhone Duo 和每一種字級都不一樣高（`popover`；測試：testCardIsAsHighAsItsList）。內容比畫面高，像最大字級在打開的 iPhone Duo 上，它就到畫面底，裡面捲動。它們不說自己要多大，iOS 就縮到什麼都讀不到。只寫 `ideal`：窄的畫面上它自己變成面板，矮的畫面上變成整頁，`horizontalSizeClass` 或 `verticalSizeClass` 是 `.compact` 才放關閉，在 `.popover` 外面讀 | [Popovers](https://developer.apple.com/design/human-interface-guidelines/popovers)「Make a popover only big enough to display its contents and point to the place it came from.」「Reserve popovers for wide views」；[popover](https://developer.apple.com/documentation/swiftui/view/popover(ispresented:attachmentanchor:arrowedge:content:))「In vertically compact environments, such as iPhone in landscape orientation, a popover presentation automatically adapts to appear as a full-screen cover.」；沒有寫大小：`sheet-popover-ios-ipad` |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 取消按鈕 | 改過才先問，確認框從按鈕長出來（`equipment-loan-borrow` 的「還沒送出就按取消」） | 有：`confirmationDialog`，每張表單自己接 | 每張表單什麼時候問、怎麼問都一樣 | Apple 規範：[Action sheets](https://developer.apple.com/design/human-interface-guidelines/action-sheets)「when people cancel the message they’re editing in Mail on iPhone, an action sheet provides two choices: delete the draft, or save the draft」；「聯絡人」和「行事曆」也這樣問，畫面：`pulled-contacts-1`、`calendar-new-discard` |
| 往下拉 | 改過就先擋住，再打開同一個確認框。面板裡的每一頁都會問，正在搜尋時也是；問的時候手機轉向、摺起來，問句還是在標題列下面 | 沒有：面板只能擋住（`interactiveDismissDisabled`）。iOS 27 的 [`dismissalConfirmationDialog`](https://developer.apple.com/documentation/swiftui/view/dismissalconfirmationdialog(_:shouldpresent:actions:)) 問的是視窗：「Presents a confirmation dialog upon an attempt to dismiss the window for this view.」 | 沒有問就關掉，填的東西會不見 | Apple 規範：[Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets)「If people have unsaved changes in the sheet when they begin swiping to dismiss it, use an action sheet to let them confirm their action」，說的是整個面板，不是第一頁；測試：testLaterPageAsks、testEveryPageAsksWhileSomebodySearches、testQuestionFollowsThePhoneThatTurns、testQuestionFollowsThePhoneThatFolds；加了 `dismissalConfirmationDialog`，面板還是沒有問就關掉（`sheet-pulled-ios`）；「聯絡人」會問，畫面：`pulled-contacts-1` |

## 參考

- Apple：[Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets)、[Action sheets](https://developer.apple.com/design/human-interface-guidelines/action-sheets)、[cancel](https://developer.apple.com/documentation/swiftui/buttonrole/cancel)、[close](https://developer.apple.com/documentation/swiftui/buttonrole/close)、[Modality](https://developer.apple.com/design/human-interface-guidelines/modality)、[dismissalConfirmationDialog](https://developer.apple.com/documentation/swiftui/view/dismissalconfirmationdialog(_:shouldpresent:actions:))
