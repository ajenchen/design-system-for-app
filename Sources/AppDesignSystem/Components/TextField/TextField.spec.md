# TextField

輸入一行短的文字、數字或密碼。層級：**原生**，直接用系統的 `TextField` 和 `SecureField`。另外有幾個**原生加固定組法**的小零件，因為 SwiftUI 沒有：`TextFieldRow`（名稱加輸入框）、`NameField`（直接寫在頁面上的名稱）、`NumberFieldRow`（數字加單位）、`.clearButton`（開啟系統的清除鈕）、`.fieldError`（錯誤說明）。

## 何時不用

- 答案列得出來 → `Picker` 或 `SelectionList`；日期 → `DatePicker`；數量只差一兩個 → `Stepper`。Entering data：「When possible, offer choices instead of requiring text entry」
- 會超過一行 → 見 `TextEditor.spec.md`，表單裡還是 `TextField`，多一個 `axis: .vertical`。Text fields：「To let people input larger amounts of text, use a text view instead」

## 怎麼用

```swift
TextFieldRow("電子郵件", text: $email, prompt: "name@example.com")
    .focused($focus, equals: .email)
    .keyboardType(.emailAddress)
    .textContentType(.emailAddress)
    .textInputAutocapitalization(.never)
    .autocorrectionDisabled()
    .fieldError(errors[.email])

NumberFieldRow("名額", value: $seats, in: 1...30, unit: "人")

// 密碼：直接用系統的 LabeledContent
LabeledContent("新密碼") {
    SecureField("新密碼", text: $password, prompt: Text("必填")).textContentType(.newPassword)
}
```

| 要決定的事 | 規則 |
|---|---|
| 名稱放哪裡 | 用 `TextFieldRow`：系統的 `LabeledContent`，名稱在前、輸入框在後。自己寫 `LabeledContent` 放輸入框，這一組列又是 `.rows(.fromTop)` 時，加 `.labeledContentStyle(.automatic)`，不然旁白把名稱和輸入框讀成一個，寫到一半換字級，鍵盤也會收起來。Text fields：「it can also be useful to include a separate label describing the field to remind people of its purpose」。填了也看得出是什麼的（姓名、公司）才只用提示字，跟「聯絡人」一樣（`contacts-edit`） |
| 同一組的輸入框從哪裡開始 | 緊接在自己的名稱後面，隔多遠由 `LabeledContent` 排；名稱不一樣長就不會對齊。「設定」的「替代文字」是對齊的（`text-settings-replacement-new`）；`LabeledContent` 做不到，要自己量名稱的寬度，字級變大又會放不下，所以照 iOS 的控制項。實測：field-gap |
| 提示字 | 只寫幾個字，給例子，見 Writing 規格的「每個地方怎麼寫」。名稱已經說清楚了，才寫「必填」「選填」，跟 Apple 的 [TextField](https://developer.apple.com/documentation/swiftui/textfield) 一樣：「provides a prompt to indicate that the field is required」；「設定」的「替代文字」也把可以不填寫在那裡（`text-settings-replacement-new`） |
| 說明 | 寫在 `Section` 的 footer。填之前就要知道的規則（密碼長度）一開始就顯示。Entering data：「Be clear about the data you need」 |
| 鍵盤 | 一定要設 `.keyboardType`；有自動填入的欄位也設 `.textContentType`。照打的值（網址、信箱、帳號）加 `.textInputAutocapitalization(.never)` 和 `.autocorrectionDisabled()`，Apple 的 [TextField](https://developer.apple.com/documentation/swiftui/textfield) 範例寫帳號時也關掉這兩樣。中文的手機上，兩個都是 `.emailAddress` 時先打開的是注音，登入用的 `.username` 先打開的是英文，在「聯絡人」新增電子郵件時也是注音（iOS 27.3 實測），不用另外改。Text fields：「display the keyboard that’s appropriate for the type of content people are entering」 |
| 隱藏鍵盤 | 有換行鍵的鍵盤，按換行鍵就收起來。數字鍵盤（`.numberPad`、`.decimalPad`、`.phonePad`）沒有這個鍵，所以 `Form` 加 `.scrollDismissesKeyboard(.immediately)`，捲動就收起來。Apple 說不加也會收：[scrollDismissesKeyboard](https://developer.apple.com/documentation/swiftui/view/scrolldismisseskeyboard(_:))「always dismiss the keyboard on a scroll」，但是 iOS 27.3 不收（`iosfaults-number-keys`）。測試：testScrollingClosesTheNumberPad |
| 一打開就能打字 | `.task { isFocused = true }`，只用在打開就是為了寫字的畫面。上面還會疊別的頁時只做第一次：從那一頁回來 `.task` 會再跑，已經關掉的鍵盤又打開（[task](https://developer.apple.com/documentation/swiftui/view/task(name:priority:file:line:_:))「Adds an asynchronous task to perform before this view appears」）。還沒寫完就離開的，iOS 自己會把鍵盤還回來；測試：testChoosingGoesBack |
| 數字 | `NumberFieldRow` 的值是 `Int?` 或 `Decimal?`，沒填是 `nil`；千分位和小數點跟著地區。範圍從負數開始（`in: -20...40`），鍵盤才有負號（測試：testFieldsFromTheTopAreWrittenIn）。Text fields：「Use a number formatter to help with numeric data」。送出時 app 還是要檢查一次範圍，用 `.fieldError` 說明，列自己的那一句會讓開 |

## 直接寫在頁面上

什麼時候這樣做，見 `NavigationBar.spec.md` 的「直接改，還是按「編輯」」。做法只有這一種：

```swift
List {
    Section {
        NameField("名稱", text: $task.name).font(.title2.bold()).focused($focus, equals: .name)
    }
    Section("說明") {
        RichTextEditor("說明", text: $task.about, prompt: "選填").focused($focus, equals: .about)
    }
}
.toolbar {
    if focus != nil {
        ToolbarItem(placement: .confirmationAction) {
            Button("完成", systemImage: "checkmark", role: .confirm) { focus = nil }
        }
    }
}
```

- 文字寫在它原來的地方：點一下就從那裡開始寫，字和位置都不變。從 iOS 推導：「提醒事項」的標題和附註就在清單裡寫（`reminders-writing`）。測試：testTapInATextWritesThere
- 邊寫邊存。[File management](https://developer.apple.com/design/human-interface-guidelines/file-management)：「avoid making people take an explicit action to save their work」
- 正在寫時，標題列才有「完成」，只收起鍵盤。[「備忘錄」](https://support.apple.com/guide/iphone/create-and-format-notes-iph1ac0b3a2/ios)：「To save the note, tap」，那裡的圖就是這顆 ✓。
- 名稱只有一段：放不下就換行，按換行鍵就結束，選起來的字也留著。從 iOS 推導：「提醒事項」的標題也這樣（`reminders-writing`）；只有一行的 `TextField` 按換行鍵也不會少字。測試：testReturnEndsAName
- 不能改的人看到的是 `Text` 和 `RichText`，不是停用的輸入框。Text views：「If you need to display a small amount of text, it’s simpler to use a label」

## 填錯時

1. 離開那一格才檢查，所以改好以後，離開那一格錯誤才會消失。取新的帳號或密碼時例外，還在那一格就檢查。Text fields：「it’s best to validate when people switch to another field」
2. 必填的都填了，送出鈕才能按。Entering data：「make the button available only after people enter the data you require」。還不能按時，表單最下面的 footer 寫還缺什麼：「還缺電子郵件，填好才能送出。」只有一格要填的不用寫，跟「提醒事項」的「新增列表」一樣（`reminders-new-list`）。
3. 按送出時檢查全部填得對不對，把游標放到第一個錯的欄位，跟 Apple 的 [FocusState](https://developer.apple.com/documentation/swiftui/focusstate) 範例一樣。

錯誤說明怎麼寫見 Writing 規格的「每個地方怎麼寫」。

`.fieldError` 可以加在任何一列，例如 `Picker`、`DatePicker`。

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `names` | 替一件東西取名字 | 「提醒事項」的標題（`reminders-writing`） | 名稱按換行鍵就結束 | — |
| `units` | 寫一個有單位的數字 | iOS 的 [`TextField(value:format:)`](https://developer.apple.com/documentation/swiftui/textfield/init(_:value:format:prompt:))，`.percent` 就是這樣寫；中文和英文的單位看「行事曆」（`values-calendar-choose-alert-cell`）和「設定」（`settings-about`） | 單位 | 「健康」的加入資料（沒有錄到那一頁） |
| `errors` | 知道哪一格填錯了、要怎麼改 | [Apple Pay 的付款畫面](https://developer.apple.com/design/human-interface-guidelines/apple-pay)（`PKPaymentError`）：錯的那一項變紅，畫面最下面是紅色的驚嘆號和要做的事 | 錯誤說明；錯誤說明的驚嘆號 | 「設定」、「聯絡人」（錄影裡沒有填錯的欄位）、「行事曆」（結束早於開始時，在那一頁只把日期劃掉：`dates-calendar-end-before-start`） |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 名稱按換行鍵就結束 | 換行拿掉，選起來的字留著，鍵盤收起來；貼上的換行變成空格 | 有：`axis: .vertical` 的換行鍵會多一行 | 名稱不分段 | 從 iOS 推導：「提醒事項」的標題放不下會換行，按換行鍵就是下一則，`reminders-writing` 的四則就是這樣一則接一則打的；測試：testReturnEndsAName；位置：不放東西 |
| 最大的字級，數字的名稱 | `NumberFieldRow` 自己把名稱放在上面、數字放在下面 | 有：表單裡的 `LabeledContent` 也這樣排（`textfield-ios`），但是放進 `Stepper` 的名稱裡就還是一排 | 一排放不下，「120張」的「1」會被切掉，讀成「20張」 | 從 iOS 推導：`LabeledContent` 在表單裡最大字級的排法，`textfield-ios`；測試：testWholeNumberIsSeenAtTheLargestText；位置：跟那裡一樣，在名稱的正下方、從左邊開始（`textfield-ios`），隔 `RowMetrics.titleToNote` |
| 單位 | 寫在數字後面，是數字格式的一部分：一起顯示、一起讀；沒有數字時不顯示 | 沒有：`.percent` 和 `.currency` 才有 | 要看得出是人還是元 | 從 iOS 推導：`TextField(value:format:)` 的 `.percent` 就是這樣寫；測試：testUnitStandsBehindTheNumber；位置：跟 `.percent` 一樣，在數字後面（`textfield-ios`）。數字和單位是同一串字，隔多遠由 `TextField` 排。空格寫在單位裡：中文的不用，跟「行事曆」的「30分鐘前」一樣（`values-calendar-choose-alert-cell`）；英文的寫一個，`" GB"`，跟「設定」的容量一樣（`settings-about`） |
| 超過或不到範圍 | 「最多30人。」馬上說，「至少要1人。」離開才說；打好的數字不會自己變 | 沒有 | 還沒打完的 12 一開始是 1 | Apple 規範：[Entering data](https://developer.apple.com/design/human-interface-guidelines/entering-data)「provide feedback as soon as you detect a problem」；測試：testOwnUnitStandsBehindTheNumber |
| 清除鈕 | UIKit 的那一顆，`TextFieldRow` 自己有，app 不用寫；正在輸入、有字時出現，離右邊多遠由 `UITextField` 排 | 沒有：SwiftUI 沒有這個開關 | 做法靠 `TextField` 裡面是 `UITextField`，Apple 沒有寫明；哪天不是了，只會少掉清除鈕 | Apple 規範：[Text fields](https://developer.apple.com/design/human-interface-guidelines/text-fields)「Display a Clear button in the trailing end of a text field」；測試：testClearButtonInContacts |
| 錯誤說明 | 寫在那一列下面 | 沒有 | 錯誤要緊跟著出錯的欄位 | Apple 規範：[Writing](https://developer.apple.com/design/human-interface-guidelines/writing)「Show errors right next to the field」；實測：error-distance；位置：在列的下面。那裡沒有：Apple Pay 的付款畫面沒有輸入框，說明寫在畫面最下面，所以把錯的那一項變紅，看得出是哪一項。我們的說明就在那一格下面，打的字不變色 |
| 錯誤說明的驚嘆號 | `exclamationmark.circle`，在字的前面，離字多遠跟 `Label` 一樣 | 沒有 | 不能只靠紅色表示 | 從 iOS 推導：Apple Pay 的付款畫面，說明的前面也是圓圈裡的紅色驚嘆號（[圖](https://developer.apple.com/design/human-interface-guidelines/apple-pay#Payment-sheet-error-messaging)）；實測：error-symbol |
| 錯誤說明的字和距離 | 字跟 `Section` 的 footer 一樣大；距離不寫數字 | 沒有 | 兩個都是說明上面那一列的小字 | 從 iOS 推導：`Section` 的 footer 的字，`VStack` 自己的距離；實測：error-font、error-distance |
| 外面沒有 `LabeledContent` 的輸入框，旁白讀的名稱 | 另外寫 `.accessibilityLabel`。`LabeledContent` 會給名稱，兩個都寫就讀兩次；對話框裡的不收，由標題說要填什麼：「為「場地合約」輸入密碼」 | 有：`TextField` 的名稱，但是填了字以後只讀內容。對話框裡的，錄下來的內容沒有另外寫的名稱（`alert-text-field`） | 聽不出是哪一格 | iOS 壞掉：iosfaults-field-name |

## 參考

- Apple：[Writing](https://developer.apple.com/design/human-interface-guidelines/writing)、[Text views](https://developer.apple.com/design/human-interface-guidelines/text-views)、[Text fields](https://developer.apple.com/design/human-interface-guidelines/text-fields)、[Entering data](https://developer.apple.com/design/human-interface-guidelines/entering-data)、[focused(_:equals:)](https://developer.apple.com/documentation/swiftui/view/focused(_:equals:))
