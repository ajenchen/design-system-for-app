# PeoplePicker

選一個或好幾個人。層級：**原生加固定組法**：就是列出人的 `SelectionList`。iOS 選聯絡人的畫面（[`CNContactPickerViewController`](https://developer.apple.com/documentation/contactsui/cncontactpickerviewcontroller)）只列通訊錄裡的人，不能放 app 自己的成員。

## 怎麼用

```swift
.sheet(isPresented: $picksPeople) {
    NavigationStack {
        PeoplePicker(members, selection: $draft, suggestions: recent, limit: 5)
            .navigationTitle("負責的志工")
            .navigationBarTitleDisplayMode(.inline)
            .sheetCancelButton(hasChanges: draft != chosen)
            .toolbar { ToolbarItem(placement: .confirmationAction) { … } }
    }
}

PeoplePicker(selection: $draft, suggestions: recent) { text in try await api.people(text) }   // 向伺服器找
```

- `selection` 是 `[PersonItem]` 就能選好幾位，是 `PersonItem?` 就只能選一位；推進下一頁的加 `.dismissesAfterChoice()`，選了就回去。可以沒有人時加 `none: "無"`，排在最前面。
- `PersonItem` 是這個元件庫共用的「一個人」：`id`、名字、第二行（`subtitle`，例如團隊）、照片（`image` 或網址 `imageURL`）。產品把自己的資料轉成它。
- 向伺服器找時，選好的人列在「建議」的最前面，後面是 `suggestions`；沒給就是伺服器對空的文字回的那些。
- `isEnabled` 決定哪些人不能選。為什麼，寫在他的第二行（「已離開」）：[Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback)「Show people when a command can’t be carried out and help them understand why」。

選好的人要留在表單裡、可以一個一個拿掉時，用「聯絡人」編輯電話的那種列（`wide-contacts-edit`）。選的不是人也一樣，「加入」那一列改成打開 `SelectionList`：

```swift
Form {
    Section("一起籌備的人") {
        ForEach(helpers) { person in
            ItemRow(person.name) { Avatar(person.avatar) }
        }
        .onDelete { helpers.remove(atOffsets: $0) }
        Button { isChoosing = true } label: {
            Label { Text("加入一起籌備的人") } icon: {
                Image(systemName: "plus.circle.fill").foregroundStyle(.white, .green)
            }
        }
        .foregroundStyle(.primary)
    }
}
.environment(\.editMode, .constant(.active))     // 減號一直都在
```

## 規則

| 項目 | 規則 | 依據 |
|---|---|---|
| 清單的樣子 | 全部照 iOS 選聯絡人的畫面：白底，沒有卡片；第二行跟名字一樣大，灰色；照片上下各16 | `peoplepicker-ios-chosen`；實測：peoplepicker-row-height、peoplepicker-name-to-note、peoplepicker-picture-to-name、peoplepicker-row-to-picture |
| 名字很長 | 一律折行，不截，因為按下去就是選，別處看不到全文。字短的人不變，字放不下的那一列自己變高，字從照片的頂端往下排（Layout「一列的排法」） | 從 iOS 推導：「聯絡人」的清單把長的名字折成兩行，只有那一列變高（`people-contacts-long`）；選聯絡人的畫面在最大的字級也折行（`peoplepicker-ios-chosen`）。測試：testLongNamesAreNotCut |
| 最大的五種字級 | 照片留著，在圓圈和名字中間，跟平常一樣大，45。別的清單裡，人的照片在這五級不畫，見 Avatar | iOS 選聯絡人的畫面：`peoplepicker-ios-chosen`；測試：testLongNamesAreNotCut |
| 選好幾位 | 跟 `SelectionList` 的圓圈一樣；標題不變 | iOS 選聯絡人的畫面：`peoplepicker-ios-chosen`；實測：peoplepicker-chosen-ground、peoplepicker-circle-width、peoplepicker-row-to-circle |
| 只選一位 | 人不多、不用搜尋時，不用這個元件，用系統的選單 `Picker`。人多時用這個元件，列尾打勾。可以沒有人時，第一個是「無」 | 提醒事項的[「指派」](https://support.apple.com/zh-tw/guide/reminders/remnf1ce7672/mac)「重新指派提醒事項給其他人，或選擇「無」」，從選單選；[Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)「adding an image — such as a checkmark」 |
| 常找的人 | 最前面一區寫「建議」，其他人在下面；一個人只出現一次。每一區的標題下面一條線，從名字開始，最後一個人的下面沒有 | 標題和線：`peoplepicker-ios-chosen`；實測：peoplepicker-title-to-picture；「設定」的搜尋一打開先列「建議」：`recent-search-settings` |
| 不能選的人 | 留在清單裡，字變淡，圓圈和照片不變，選一個和選好幾個都一樣 | iOS 選聯絡人的畫面：`peoplepicker-ios-chosen`，[`predicateForEnablingContact`](https://developer.apple.com/documentation/contactsui/cncontactpickerviewcontroller/predicateforenablingcontact)；測試：testWhoCannotBeChosenKeepsTheirPhoto |
| 選好的人留在表單裡 | 一人一列，照選的順序，照片跟「聯絡人」的清單一樣大，45。前面是紅色減號，按了出現「刪除」，再按一次才拿掉。最後一列是綠色加號。減號由 `editMode` 排，加號由 `Label` 排 | 減號和「刪除」是系統的編輯模式：[`EditMode`](https://developer.apple.com/documentation/swiftui/editmode)「provides controls to delete or move list items while in edit mode」；減號和加號都照「聯絡人」編輯電話的列：`wide-contacts-edit`；照片：Avatar 規格的 avatar-row-size；測試：testPeopleInAFormAreAddedAndTakenOut |

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `several`、`longest` | 從一份名單裡選好幾位 | iOS 選聯絡人的畫面（`peoplepicker-ios-chosen`） | 選 app 自己的人；標題的線 | [「行事曆」的「邀請對象」](https://support.apple.com/zh-tw/guide/iphone/iph82c5721ca/27/ios/27)（打開的是「聯絡人」的清單，`people-contacts`） |
| `one` | 決定這件事由誰做，或不指定 | [提醒事項的「指派」](https://support.apple.com/zh-tw/guide/reminders/remnf1ce7672/mac)：「重新指派提醒事項給其他人，或選擇「無」」 | `SelectionList` 的「只選一個時的勾號」和「無」 | 「聯絡人」、「行事曆」 |
| `limit`、`limit-searching` | 知道最多能選幾位 | iOS 選照片的畫面（`peoplepicker-ios-photos`） | `SelectionList` 的「選滿了」 | 選聯絡人的畫面、「行事曆」、提醒事項、專注模式、「訊息」、「家庭」、Schoolwork |
| `in-form` | 看表單裡已經選了誰，拿掉一位或再加一位 | 「健康」醫療卡的[「緊急聯絡人」](https://support.apple.com/zh-tw/guide/iphone/iph08022b192/ios)：「點一下「加入緊急聯絡人」，然後加入你的聯絡人」；那個畫面沒有看過，紅色減號和綠色加號照「聯絡人」編輯電話的列（`wide-contacts-edit`，那裡是一個人的好幾個號碼） | `EditMode` | 「行事曆」的「邀請對象」（自己一頁，往左滑） |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 選 app 自己的人 | `SelectionList` 的列，前面放頭像 | 沒有：系統的畫面只列通訊錄 | 成員不在通訊錄裡 | 從 iOS 推導：iOS 選聯絡人的畫面（`peoplepicker-ios-chosen`）；測試：testNothingMoreCanBeChosenAtTheLimit；實測：peoplepicker-row-height、peoplepicker-row-to-picture、peoplepicker-picture-to-name、peoplepicker-name-to-note、peoplepicker-chosen-ground；位置：跟「聯絡人」不一樣，旁邊沒有字母索引，因為索引是用來跳到那個字母的一區：[Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)「People can jump to a specific section in the list by choosing the index letter that maps to it」。我們的第一區是「建議」，其他人照產品給的順序，不分字母，找人用搜尋。照片也不能單獨點，因為成員沒有「聯絡人」的卡片可以打開 |
| 標題的線 | 在標題下面，從名字開始，離螢幕117 | 有：選聯絡人的畫面從標題開始，離螢幕16 | `List` 照第一列畫這條線。把第一列的線移到標題，這一區每個人之間的線就不能留：它們只能跟著同一列一起移或一起拿掉 | 從 iOS 推導：[`listRowSeparatorLeading`](https://developer.apple.com/documentation/swiftui/horizontalalignment/listrowseparatorleading)「Use this guide to align the leading end of the bottom List row separator」，沒有另外給標題下面那一條；位置：跟選聯絡人的畫面不一樣，它從標題開始（`peoplepicker-ios-chosen`），我們的由 `List` 排 |

## 參考

- Apple：[Lists and tables](https://developer.apple.com/design/human-interface-guidelines/lists-and-tables)、[Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets)
