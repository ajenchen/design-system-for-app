# FilterEditor

在一個面板裡把好幾個條件組合起來。照 iPhone 的 Numbers 的「過濾」做（Apple 規範：[過濾資料](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios)，有圖）：iOS 自己的 app 裡，只有它在 iPhone 上讓人這樣組合條件。層級：**原生加固定組法**：系統的 `Form`、`Toggle`、`Picker`、`Menu`、`EditButton`，加上這裡的 ItemRow、RelativeDatePicker、SelectionList 和 PeoplePicker。產品只說有哪些欄位，畫面、比對和文字都由元件處理。

## 怎麼用

```swift
@State private var filter = FilterQuery()

private let fields: [FilterField<Equipment>] = [
    .choice("狀態", id: "status", options: statuses) { [$0.status.id] },
    .people("保管人", id: "keeper", people: members, suggestions: [me]) { $0.keepers },
    .date("歸還日", id: "returned") { $0.dueDate },
    .number("最長天數", id: "days", unit: "天") { Double($0.longestLoan) },
    .text("名稱", id: "name") { $0.name },
    .yesNo("有說明書", id: "manual") { $0.hasManual },
]

.toolbar { ToolbarItem { FilterButton(isOn: filter.activeCount(in: fields) > 0) { editsFilter = true } } }
.sheet(isPresented: $editsFilter) { FilterEditor($filter, fields: fields) }
let found = equipment.filter { filter.matches($0, fields) }
```

- 它就是整個面板的內容，外面不用再包 `NavigationStack`。
- 已經在一個面板裡時，用 `NavigationLink { FilterPage($filter, fields: fields).navigationTitle("更多過濾條件") }` 當它的下一頁：[Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets)「Display only one sheet at a time from the main interface」。外面的 `NavigationStack` 不帶 `path`，或帶 `NavigationPath`。
- 數字可以是負數時，寫範圍：`.number("最低溫", id: "low", in: -20...40, unit: "度")`，鍵盤才有負號，跟 `NumberFieldRow` 一樣。
- 選項在伺服器時，用 `.choice("活動", id: "event", search: { text in try await api.events(text) }) { $0.events }`。還沒打字時會先用空的文字問建議。選到的名稱跟條件一起存（`titles`），不用再問一次。
- 清單自己用 `filter.matches` 過濾，app 自己設了日曆或時區，照 Writing「日期和數字」傳。資料在伺服器時，把 `filter` 送過去：`FilterQuery` 可以編碼，也可以存起來（測試：testSavedFilter）。欄位的 `id` 會存進去，不要改。

## 規則

| 項目 | 規則 | 依據 |
|---|---|---|
| 一個欄位 | 一張卡片：粗體的欄位名稱，下面一列一條規則，寫完整：「大於或等於7天」，點開才改，最後是「加入規則」。標題「過濾條件」旁邊是「編輯」 | [過濾資料](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios)的圖：「小於 50」；測試：testConditionsArePutTogether |
| 從清單選的值 | 寫「快速過濾」，選到的值列在下面：`顯示：「可借用」、「借出中」`，或 `隱藏：⋯`。每兩個之間都是「、」，最後一個前面也是 | [過濾資料](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios)的圖：「快速過濾」 |
| 同一個欄位好幾條 | 符合其中一條就算。數字的範圍不能用兩條規則組：「大於或等於3天」或「小於或等於10天」，每一件都符合。要讓人選範圍，把它做成從清單選的欄位（`.choice`），選項寫「3到10天」；日期有「指定範圍」 | [過濾資料](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios)「你可以為直欄使用多個規則，例如顯示直欄 C 中有「是」或「或許」的橫列」；測試：testOneOfSeveralRulesIsEnough |
| 加入 | 「加入過濾條件」在最後一張卡片，打開選單選欄位，馬上到新規則那一頁 | [過濾資料](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios)「點一下「加入過濾條件⋯」，然後點一下過濾所依據的直欄」，接著選規則、輸入值；選單照 [Pull-down buttons](https://developer.apple.com/design/human-interface-guidelines/pull-down-buttons)「An Add button could present a menu that lets people specify the item they want to add」；測試：testConditionsArePutTogether |
| 還沒填的規則 | 寫「任何」，什麼都不篩掉 | [捷徑的過濾條件](https://support.apple.com/zh-tw/guide/shortcuts/apdbdab3433f/ios)「預設的過濾字串隨即顯示，例如「相簿為所有照片」」 |
| 選的值不在了 | 照樣過濾，所以那一列寫出來：`顯示：「攝影棚」、1個已經不在的項目`，點開就能重新選。選項還沒來時寫有幾個：「顯示：2個項目」，不寫「任何」 | 從 iOS 推導：[過濾資料](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios)的圖，「快速過濾」下面列出正在過濾的每一個值；測試：testRowSaysWhatIsGone |
| 欄位不在了的規則 | 不過濾、不列出來，也不算在 `activeCount` 和 `limit` 裡，所以按鈕只在真的有過濾時亮 | 從 iOS 推導：[Toggles](https://developer.apple.com/design/human-interface-guidelines/toggles)「The app adds a blue highlight to indicate when the toggle is active, and removes it when the toggle is inactive.」；測試：testRowSaysWhatIsGone |
| 全部關掉 | 第一張卡片的「過濾清單」。條件都留著，再打開就回來 | [過濾資料](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios)「你可以關閉表格的所有過濾條件，但不刪除它們」；測試：testFilterButtonStaysAsItIs |
| 符合所有、任一 | 有兩個以上的欄位才出現 | [過濾資料](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios)「請點一下「所有過濾條件」或「任一過濾條件」」；測試：testConditionsArePutTogether |
| 刪除 | 往左滑、長按，或點「編輯」；三個地方都要有，原因見 Menu 規格。最後一條規則刪掉，卡片也跟著不見 | [過濾資料](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios)「若要刪除過濾條件，請刪除其規則」；測試：testConditionsArePutTogether、testOneOfSeveralRulesIsEnough、testNoMoreRulesThanTheLimit |
| 生效 | 改了馬上生效，標題列只有關閉 | [過濾資料](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios)的圖：只有一個叉叉，沒有打勾 |
| 規則的名字 | 是、不是、包含、不包含、大於、大於或等於、小於、小於或等於。沒有值寫「沒有」加欄位名：「沒有保管人」 | [過濾資料](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios)的「不是」，圖裡有「小於」；測試：testWordsOfFilterEditor；[智慧型列表的條件](https://support.apple.com/zh-tw/guide/reminders/remnd9793a3d/mac)有「沒有日期」「沒有重要性」 |
| 存起來的代號 | 跟捷徑過濾 app 資料時用的名稱一樣：`equalTo`、`greaterThanOrEqualTo` ⋯ | App Intents 的 [`EntityQueryComparator`](https://developer.apple.com/documentation/appintents/entityquerycomparator) |
| 日期 | RelativeDatePicker，最後多一個「沒有日期」 | 「提醒事項」的[智慧型列表](https://support.apple.com/zh-tw/guide/reminders/remnfec66479/mac) |

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `conditions`、`values`、`gone`、`longest`、`page`、`empty`、`date`、`typing` | 把好幾個條件放在一起，只看這份清單的一部分 | [Numbers 的「過濾」](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios) | 整個元件；距離、字和顏色；「快速過濾」那一列 | 提醒事項的智慧型列表（存成另一份清單）、「捷徑」、「照片」、備忘錄、「郵件」 |
| `choice`、`found` | 一個條件裡選好幾個值 | [Numbers 的「快速過濾」](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios) | 選好幾個值 | 「照片」的過濾選單、提醒事項的標籤 |
| `limit` | 知道最多能加幾條，加滿了要刪哪一條 | iOS 選照片的畫面（`peoplepicker-ios-photos`） | 上限 | [Numbers 的「過濾」](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios)（那一頁沒有寫上限） |
| `button` | 打開過濾條件來改，不打開也知道清單有沒有被過濾 | Numbers 的[「整理」按鈕](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios)，三條線，打開的就是「過濾」 | 點過濾條件按鈕 | 「照片」（點了開選單）、「郵件」（點了就開或關） |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 整個元件 | 一個欄位一張卡片，一條規則一列，點開改；最上面一個開關和「符合」 | 沒有：Numbers 有「過濾」，沒有公開 | 每個產品的條件不同，組法要一樣 | 從 iOS 推導：[過濾資料](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios)的圖，每一塊都用系統的 `Form` 排；模擬器量不到：模擬器裡沒有 Numbers；測試：testConditionsArePutTogether；位置：跟 Numbers 的「過濾」一樣，開關、每個欄位、加入，由上到下（[圖](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios)） |
| 距離、字和顏色 | 全部交給系統的 `Form`：卡片之間35，字和線離卡片的邊20到20.7，箭頭22.3、高12，加號22，開關18，「符合」的值37.7，後面有上下箭頭，寬8.7。標題離螢幕36.7，在上一張卡片下面30.3。字高15.3。「符合」的值是灰的，「編輯」比標題細，「加入過濾條件」和加號是主色，跟「加入規則」一樣 | 有：`Form`。Numbers 自己排：卡片之間16.7，字和線16到17.4，箭頭17.3、高14.7，加號18.2，開關13.5，「符合」的值16.8，標題33.4和31.9，在卡片下面22.4。那張圖的字高17.4。「符合」的值是主色，「編輯」是粗體，「加入過濾條件」和加號是黑的 | 跟 app 裡別的表單一樣 | 從 iOS 推導：[`Form`](https://developer.apple.com/documentation/swiftui/form)；實測：filtereditor-card-to-card、filtereditor-text-left、filtereditor-text-height、filtereditor-chevron-right、filtereditor-chevron-height、filtereditor-match-right、filtereditor-match-symbol |
| 「編輯」按得到的範圍 | 見 Layout 規格的「小按鈕按得到的範圍」 | 有：`EditButton` 只有字那麼大，34×20 | 手指按得到 | Apple 規範：[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)「a button needs a hit region of at least 44x44 pt」；測試：testConditionsArePutTogether |
| 「快速過濾」那一列 | 兩行，上面17.7，兩行之間8.3，下面16，箭頭離上下的線30.3和29，位置見 Layout 規格的「一列的排法」 | 有：Numbers 比較擠，9.7、4.4、8.4、19.9和18.1 | 兩行的列到處都一樣高 | 從 iOS 推導：`List` 裡兩行的列；使用者：一列的排法；實測：filtereditor-quick-top、filtereditor-quick-gap；位置：跟 Numbers 一樣，在那個欄位的卡片裡、欄位名稱下面，由 `ItemRow` 排（[過濾資料](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios)的圖） |
| 點過濾條件按鈕 | 打開面板，不是選單；開著還是關著，看面板裡有沒有條件 | 有：標題列的 `Toggle`，樣子就是它畫的，但點了就切換 | 好幾個條件要組合，選單放不下。不用打開就知道清單被過濾了 | 從 iOS 推導：Numbers「點一下「整理」按鈕，然後點一下「過濾」」（[過濾資料](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios)），圖示是三條線，也是 [Icons](https://developer.apple.com/design/human-interface-guidelines/icons) 的「Filter」。那裡沒有：開著的樣子，所以照「照片」的過濾按鈕，有條件時填滿主色，符號是白的（`photos-filtered-list`），[Toggles](https://developer.apple.com/design/human-interface-guidelines/toggles) 也寫「The app adds a blue highlight to indicate when the toggle is active, and removes it when the toggle is inactive.」；實測：filterbutton-width、filterbutton-ground、filterbutton-ring、filterbutton-symbol；測試：testFilterButtonStaysAsItIs；位置：跟「照片」一樣，在標題列右邊（`photos-filtered-list`） |
| 上限 | 有上限才給 `limit`，全部的規則一起算。最後一張卡片下面一直寫著「最多3條規則。」；加滿了，「加入規則」和「加入過濾條件」停用 | 沒有：Numbers 沒有寫上限 | 有的伺服器一次只收幾條；只變淡，看不出為什麼不能按 | 從 iOS 推導：選照片的畫面寫「選取最多5張照片。」，還沒選就看得到，滿了就不能再選（`peoplepicker-ios-photos`）；[Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback)「Show people when a command can’t be carried out and help them understand why」；測試：testNoMoreRulesThanTheLimit；位置：跟「設定」的說明一樣，在那張卡片的下面，由 `footer` 排（`values-settings-appearance`） |
| 好幾條規則下面的一句話 | 一張卡片有兩條以上規則時，下面寫「符合其中一條規則即可。」，剩一條就不寫 | 沒有：Numbers 的圖裡沒有寫 | 上面的「符合：所有過濾條件」說的是卡片跟卡片之間，不寫，人會以為兩條規則都要符合 | Apple 規範：[Pop-up buttons](https://developer.apple.com/design/human-interface-guidelines/pop-up-buttons)「You can also display explanatory text below the list to help people understand how the options work.」；測試：testOneOfSeveralRulesIsEnough；位置：跟「設定」的說明一樣，在那張卡片的下面，由 `footer` 排（`values-settings-appearance`） |
| 選好幾個值 | 點開規則就是那份清單：最上面一列「規則」選「顯示」或「隱藏」，下面每一列前面是圓圈，可以選好幾個，符合其中一個就算。選項多時能搜尋。選項還沒來或沒載到，寫在「規則」那一列下面，那一列照樣能改。就是 SelectionList，人是 PeoplePicker | 沒有：`Picker` 只能選一個。Numbers 的「快速過濾」用註記框，打勾的都顯示 | 選項在伺服器時列不完，沒有辦法把其他的都取消，所以要能說「隱藏」 | 從 iOS 推導：[Numbers 的「快速過濾」](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios)「針對你想要顯示或隱藏的資料選取或取消選取註記框」。那裡沒有：框的樣子，Apple 沒有圖，所以照「行事曆」選要顯示哪些行事曆（`calendar-calendars`）；測試：testConditionsArePutTogether；實測：selectionlist-row-to-circle、selectionlist-circle-width；位置：跟「行事曆」一樣，圓圈在每一列最前面（`calendar-calendars`） |
