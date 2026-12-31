# 社區包裹室

## 功能

確認：2027-01-01「可以，就照這張表做。」（保留 6、合併 2、留在網頁 2）

| 功能 | 給誰、為了什麼 | 多常用 | 資料、權限、用字 | 網頁在哪裡 | 別家怎麼走 | 在 iOS |
|---|---|---|---|---|---|---|
| 看包裹清單 | 住戶看自己家有什麼要領；櫃台看全部 | 每天 | 住戶只看得到自己家；狀態叫「待領取、已通知、已領取、逾期、退回」 | `apps/parcel-room/src/App.tsx` | — | 保留 |
| 搜尋和依狀態篩選 | 三種身分，很快找到某一件 | 每天 | 可搜住戶、戶號、業者、貨架、單號 | `apps/parcel-room/src/App.tsx` | — | 合併到「看包裹清單」 |
| 看一件包裹的內容和處理紀錄 | 三種身分，知道在哪個貨架、發生過什麼 | 每天 | 住戶看不到櫃台備註 | `apps/parcel-room/src/ParcelDialog.tsx` | BuildingLink：每一戶有包裹的時間軸 | 保留 |
| 登記到件 | 櫃台，包裹送到時建一筆 | 每天 | 櫃台和管理員；單號 10 到 14 位數字；大型包裹只能放 F 架 | `apps/parcel-room/src/RegisterDialog.tsx` | BuildingLink：櫃台掃貨運標籤登記，住戶收到通知 | 保留 |
| 簽收 | 櫃台，住戶來領時核對身分 | 每天 | 櫃台和管理員；核對電話末三碼 | `apps/parcel-room/src/PickupDialog.tsx` | BuildingLink：用簽名、照片或 PIN 記錄領取 | 保留 |
| 提醒住戶領取 | 櫃台，催還沒領的 | 每週 | 櫃台和管理員；可一次多件；同一件一天一次 | `apps/parcel-room/src/App.tsx` | BuildingLink：依保管規定自動提醒 | 保留 |
| 寫櫃台備註 | 櫃台，記下外箱破損等狀況 | 每週 | 最多 120 字；住戶看不到 | `apps/parcel-room/src/ParcelDialog.tsx` | — | 合併到「看一件包裹的內容和處理紀錄」 |
| 切換身分 | 示範用：看住戶、櫃台、管理員各看到什麼 | 很少 | 住戶固定是 B-5F；網頁沒有登入 | `apps/parcel-room/src/App.tsx` | — | 保留 |
| 匯出月報 | 管理員，整理本月到件 | 每月 | 只有管理員；CSV | `apps/parcel-room/src/report.ts` | — | 留在網頁：CSV 要在電腦上用試算表打開 |
| 規則設定 | 管理員，改逾期天數和服務時間 | 很少 | 只有管理員；逾期 1 到 30 天，預設 7 天、08:00–22:00 | `apps/parcel-room/src/RulesDialog.tsx` | — | 留在網頁：很少改，只有管理員用 |

## 畫面

| 畫面 | 功能 | iOS 裡做同一件事的地方 | 從那裡拿的 |
|---|---|---|---|
| `parcel-collect/list` | 看包裹清單 | App Store Connect 的版本清單（看每一件現在怎麼樣）：[App Store](https://apps.apple.com/tw/app/id1234793120) | 一列的排法和標籤的位置：`ItemRow`、`Tag`；搜尋：`.searchable`；依狀態過濾：`Menu` 裡的 `Picker`；沒有結果：`contentState`；兩欄：`NavigationSplitView` |
| `parcel-collect/detail` | 看一件包裹的內容和處理紀錄 | 「錢包」的訂單：看一件包裹的狀態和細節：[Apple 支援](https://support.apple.com/zh-tw/105065) | 開頭：`ItemHeader`；欄位：`LabeledContent`；備註：`TextField`；紀錄：`ItemRow` |
| `parcel-collect/pickup` | 簽收 | 沒有找到：找過「錢包」訂單的支援頁和元件庫各規格的「在 iOS 哪裡做同一件事」，沒有「櫃台核對身分後交件」 | 面板：`.sheet`；輸入：`TextFieldRow`；取消：`sheetCancelButton` |
| `parcel-collect/collected` | 簽收 | 「錢包」的訂單：交件後狀態在原地更新：[Apple 支援](https://support.apple.com/zh-tw/105065) | 同一頁更新，不另外給完成頁：`LabeledContent` |
| `parcel-register/list` | 看包裹清單 | App Store Connect 的版本清單：[App Store](https://apps.apple.com/tw/app/id1234793120) | 一列的排法：`ItemRow`；新增放底部：`Button` |
| `parcel-register/form` | 登記到件 | 「聯絡人」新增聯絡人：[使用手冊](https://support.apple.com/guide/iphone/add-and-use-contact-information-iph3e0ca2db/ios) | 面板和右上角的 ✓：`.sheet`；欄位：`Form`、`Picker`、`TextFieldRow`、`Toggle` |
| `parcel-remind/list` | 看包裹清單 | App Store Connect 的版本清單：[App Store](https://apps.apple.com/tw/app/id1234793120) | 一列的排法：`ItemRow` |
| `parcel-remind/choosing` | 提醒住戶領取 | 「郵件」選好幾封一起處理：[使用手冊](https://support.apple.com/guide/iphone/organize-email-in-mailboxes-iph376ef8aa3/ios) | 進入選取：`EditListButton`；勾選：`List(selection:)`；動作放底部：`.toolbar` |
| `parcel-remind/reminded` | 提醒住戶領取 | 「郵件」處理完回到清單：[使用手冊](https://support.apple.com/guide/iphone/organize-email-in-mailboxes-iph376ef8aa3/ios) | 回到清單，不另外說：`List`；震動：`.sensoryFeedback` |
| `parcel-role/list` | 看包裹清單 | App Store Connect 的版本清單：[App Store](https://apps.apple.com/tw/app/id1234793120) | 一列的排法：`ItemRow` |
| `parcel-role/roles` | 切換身分 | Safari 切換描述檔：[使用手冊](https://support.apple.com/guide/iphone/use-safari-profiles-iphd27a9ff22/ios) | 右上角的選單：`Menu`、`Picker` |
| `parcel-role/resident` | 切換身分 | Safari 切換描述檔後，看到那一個身分的內容：[使用手冊](https://support.apple.com/guide/iphone/use-safari-profiles-iphd27a9ff22/ios) | 同一份清單，只留自己家的：`List` |
| `parcel-fold/list` | 看包裹清單 | App Store Connect 的版本清單：[App Store](https://apps.apple.com/tw/app/id1234793120) | 兩欄：`NavigationSplitView` |

## 跟網頁共用

| 什麼 | 正本在哪裡 |
|---|---|
| 主色 | 沒有：網頁用設計系統的藍色 |
| 分類和狀態的顏色 | `apps/parcel-room-ios/ParcelRoomIos/parcel-room.json` |
| 用字 | `apps/parcel-room-ios/ParcelRoomIos/parcel-room.json` |
| 資料和權限 | `apps/parcel-room-ios/ParcelRoomIos/parcel-room.json` |
| 驗證規則 | `apps/parcel-room-ios/ParcelRoomIos/parcel-room.json` |
