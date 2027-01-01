先找到要做的事，再看用什麼。連結打開元件的說明、某一個範例，或產品裡的整段流程。

## 清單

| 要做的事 | 用什麼 | 產品裡的樣子 |
|---|---|---|
| 一份往下看的清單，點一列打開詳情 | `List`、`ItemRow` | `equipment-loan-borrow` |
| 在清單裡搜尋 | `Search`、`Search/no-results` | `equipment-loan-borrow` |
| 每天用的一兩個過濾條件，點一下就好 | `FilterBar` | `equipment-loan-borrow` |
| 用好幾個條件過濾，條件自己組 | `FilterEditor` | |
| 換排序、換顯示方式 | `Menu/choices` | `equipment-loan-borrow` |
| 分成幾組，少用的先收起來 | `List/grouped`、`DisclosureGroup` | |
| 往下捲就繼續載入 | `LoadMoreRow` | |
| 載入中 | `Progress/skeleton` | |
| 還沒有資料、過濾後沒有、載入失敗 | `ContentState` | `equipment-loan-borrow` |
| 一次選好幾筆一起處理 | `List/edit` | |
| 拖著換清單的順序 | `List/edit` | |
| 往左滑或長按出現動作 | `Menu/swipe`、`Menu/long-press` | |
| 圖片比文字重要的清單 | `Photo`、`Gallery` | |
| 寬螢幕上很多欄的資料 | `Table` | |

## 一筆資料

| 要做的事 | 用什麼 | 產品裡的樣子 |
|---|---|---|
| 詳情頁的開頭：圖、名字和說明 | `ItemHeader` | `equipment-loan-borrow` |
| 一欄一欄的資料，點開就能改 | `LabeledContent`、`LabeledContent/edit` | |
| 標出狀態或分類 | `Tag` | `equipment-loan-borrow` |
| 顯示一個人；好幾個人寫「18位」，點開是名單 | `Avatar`、`Avatar/people` | |
| 誰在什麼時候改了什麼 | `ChangeHistory` | |
| 留言、回覆、提到別人 | `Comment` | |
| 一張圖片：載入中、沒有圖片、載入失敗都有固定的樣子 | `Photo` | |
| 照片和檔案 | `Attachment`、`Gallery` | |
| 把相關的幾樣東西框在一起 | `GroupBox` | |
| 整頁只有一個主要動作，例如借用 | `Button/page` | `equipment-loan-borrow` |
| 按下去做一件事，看得出哪一個比較重要 | `Button` | `equipment-loan-borrow` |
| 分享給別人 | `ShareLink` | |
| 數字、進度和趨勢 | `Gauge`、`Chart` | |

## 填資料

| 要做的事 | 用什麼 | 產品裡的樣子 |
|---|---|---|
| 一張表單 | `Sheet/form`、`TextField` | `equipment-loan-borrow` |
| 填錯時說明哪裡要改 | `TextField/errors`、`Alert/problem` | |
| 還沒儲存就要離開 | `Sheet/next-page` | `equipment-loan-borrow` |
| 很多行的字、有格式的字 | `TextEditor`、`RichText` | |
| 日期、時間、開始和結束 | `DatePicker` | `equipment-loan-borrow` |
| 選不連續的好幾天 | `DatePicker/several` | |
| 今天、過去 7 天這類期間 | `RelativeDatePicker` | |
| 從幾個固定的選項選一個 | `Picker` | |
| 從很多選項裡搜尋再選 | `SelectionList` | |
| 選人 | `PeoplePicker` | |
| 選很多個，留在表單裡，每個都可以拿掉 | `PeoplePicker/in-form` | |
| 開啟或關閉一個設定 | `Toggle` | |
| 調整數量或程度 | `Stepper`、`Slider` | `equipment-loan-borrow` |
| 拍照或選照片，上傳失敗時再試一次 | `PhotosPicker`、`Attachment/uploading` | |
| 給評分 | `Rating/give` | |

## 在畫面之間移動

| 要做的事 | 用什麼 | 產品裡的樣子 |
|---|---|---|
| app 的幾個主要地方 | `TabBar` | |
| 標題、返回和這一頁的動作 | `NavigationBar` | `equipment-loan-borrow` |
| 先做一件小事，做完回到原來的畫面 | `Sheet` | `equipment-loan-borrow` |
| 同一頁切換兩三種內容 | `SegmentedControl` | |
| 寬螢幕同時看清單和詳情 | `NavigationBar/split`、`List/sidebar` | `equipment-loan-borrow` |

## 讓人知道發生什麼事

| 要做的事 | 用什麼 | 產品裡的樣子 |
|---|---|---|
| 剛做完，可以馬上還原 | `Undo` | `equipment-loan-borrow` |
| 先停下來確認，尤其是無法還原的事 | `Alert`、`Menu/confirm` | |
| 有事還沒處理好，會一直在 | `Notice` | |
| 要等一下的工作 | `Progress` | |
| 介紹一個還沒用過的功能 | `Tip` | |
| 有新的東西還沒看 | `Badge`、`ItemRow/states` | |

## 每個 app 都有的畫面

| 要做的事 | 用什麼 |
|---|---|
| 登入 | `SignIn` |
| 第一次打開、更新後的新功能 | `Welcome` |
| 問能不能用相機、位置或通知 | `PermissionRequest` |
| 設定和帳號 | `Settings` |

## 整個 app 都一樣的地方

| 要做的事 | 用什麼 |
|---|---|
| 字用多大、多粗 | `Typography` |
| 文字、背景、狀態和分類的顏色 | `Color` |
| 哪一件事用哪一個圖示 | `Icon` |
| 左右留多寬，螢幕變寬時怎麼排 | `Layout` |
| 什麼時候會動，什麼時候震動 | `Motion` |
| 按鈕、錯誤、空畫面、日期和數字怎麼寫 | `Writing` |
