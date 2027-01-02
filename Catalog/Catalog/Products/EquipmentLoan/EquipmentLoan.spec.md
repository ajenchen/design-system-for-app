# 器材借用

社區中心出借器材，虛構的範例產品：找到一件，看能不能借，選好日期就借走。

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `equipment-loan-borrow` | 在一份清單裡看每一件現在能不能借 | [App Store Connect 的版本清單](https://apps.apple.com/tw/app/id1234793120) | 每一列都寫現在的狀態，不同的狀態用不同的顏色。樣子和放在哪裡不照它，是使用者：標籤的樣子和位置 | 「課業」、「錢包」的訂單 |
| `equipment-loan-borrow` | 只看現在借得到的，或只看一個地點的 | 「提醒事項」的[標籤](https://support.apple.com/zh-tw/guide/iphone/iph474a6685c/ios) | 點一下就用一個條件過濾，看得到哪幾個開著 | [App Store Connect 的評論](https://apps.apple.com/us/app/id1234793120)：按鈕在清單上面排成一排，這一點照它，但圖上沒有開著的、「郵件」的類別、Numbers 的過濾 |
| `equipment-loan-borrow` | 把清單換一種順序看 | 「檔案」的「更多」（`files-menu`） | 選了的打勾，下面寫升冪還是降冪，再點一次就反過來 | 「提醒事項」的「排序方式」 |
| `equipment-loan-borrow` | 在寬的螢幕打開，旁邊就有一件可以看 | 「聯絡人」（`wide-contacts-root`、`wide-contacts-search-nothing`） | 一打開，第一件就在旁邊；搜尋時旁邊不變 | 「設定」（`signin-settings`）：一打開，旁邊也已經有一頁，是「一般」，不是清單的第一個 |
| `equipment-loan-borrow` | 用名稱找一件 | 「聯絡人」的搜尋（`contacts-search`、`contacts-search-nothing`） | 邊打邊找，找不到就說沒有結果 | 「提醒事項」：找不到時沒有說 |
| `equipment-loan-borrow` | 看它是什麼，然後借走，用完還回去 | [App Store 裡一個 app 的頁面](https://support.apple.com/zh-tw/guide/iphone/iphc90580097/ios) | 圖、名字、一行小字和一顆按鈕；做過以後按鈕換成接下來能做的事 | 「檔案」的「打開」 |
| `equipment-loan-borrow` | 按錯了「歸還」，把這次借用拿回來 | [備忘錄的還原](https://support.apple.com/zh-tw/118442) | 不先問，做了標題列才有還原；按了，取件日、歸還日和用途都回來 | [「郵件」](https://support.apple.com/zh-tw/guide/iphone/iphb02be90ba/ios)（過後才去「垃圾桶」找）、「訊息」的「最近刪除」（也是過後才去找） |
| `equipment-loan-borrow` | 取件日還沒到，不借了 | 「聯絡人」的「刪除聯絡人」（`contacts-delete`） | 紅字，不是實心的按鈕；先問，問句從按鈕長出來 | 「提醒事項」的「刪除列表」（`deleting-reminders-question`）：從選單裡選的，問句在畫面中間 |
| `equipment-loan-borrow` | 選哪一天拿、借幾天 | 「行事曆」的新增行程（`calendar-new`、`calendar-new-discard`） | 一個面板，日期點了在原地選；改過又離開會問要不要捨棄 | 「提醒事項」的日期 |
| `equipment-loan-borrow` | 記得這一次哪天要還 | [「提醒事項」的列表](https://support.apple.com/zh-tw/guide/iphone/iph474a6685c/ios) | 日期寫在名稱下面，不打開就看得到。加上「歸還」兩個字，因為借用有取件日和歸還日 | [「錢包」的訂單](https://support.apple.com/zh-tw/105065)：什麼時候會送到，不是什麼時候要還、「行事曆」的行程：另外存一份，歸還日改了不會跟著改、[Apple TV app 租借的電影](https://support.apple.com/zh-tw/108816)：30天後自己消失，不用還，也沒有圖 |
| `equipment-loan-fold` | 借到一半把手機打開或摺起來，從剛才的地方接著填 | 「行事曆」的新增行程（`calendar-new`）：同一個面板，不管螢幕多大 | 表單和寫到一半的字都留著；點過的、開始借的那一件，摺起來也還在，不會跳回清單 | Apple 的 [iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo) 那一頁：只有打開和摺起來各一張圖，沒有填到一半的 |
