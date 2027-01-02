# plan.md 的格式

每一格都要寫，沒有就寫 `—`。

```markdown
# 社區活動中心

## 功能

確認：2027-01-04「可以，就照這兩張表」（保留 3、合併 1、留在網頁 1、自己做 1）

| 功能 | 給誰、為了什麼 | 多常用 | 資料、權限、用字 | 網頁在哪裡 | 別家怎麼走 | 在 iOS |
|---|---|---|---|---|---|---|
| 找工作坊 | 會員，看有哪些場次 | 每週 | 公開；叫「工作坊」，不叫「課程」 | `apps/web/src/workshops/` | — | 保留 |
| 報名 | 會員，留一個位置 | 每週 | 會員才能報名，額滿不能 | `apps/web/src/register/` | 先看內容再報名，之後在同一頁取消 | 保留 |
| 看教室哪一段時間空著 | 會員，想借來練習 | 每週 | 公開；只看得到有沒有人用 | `apps/web/src/rooms/` | — | 保留 |
| 取消報名 | 會員，不能來的時候 | 每月 | 只能取消自己的 | `apps/web/src/register/` | — | 合併到「報名」 |
| 匯出名單 | 櫃台，活動前一天 | 每月 | 管理員 | `apps/web/src/admin/` | — | 留在網頁：要接到櫃台的電腦列印 |

## iOS 沒有的

| 功能 | 少了什麼 | 照誰做 | 自己做的話 | 不自己做的話 | 決定 | 量過的 |
|---|---|---|---|---|---|---|
| 看教室哪一段時間空著 | iOS 給 app 的月曆只到日期，沒有一天的時間表 | 「行事曆」的「日」：[頁名](https://support.apple.com/…) | `ScrollView` 裡照時間排，旁白和最大字級自己顧：`GardenClub/Rooms/HoursView.swift` | `List` 列出空的時段，看不出前後隔多久 | 自己做：一眼要看出空多久 | 整天、有時間、重疊的；大一級的字、深色。iPhone、iPad 在模擬器；iPhone Duo 還沒量：沒有圖 |

## 畫面

| 畫面 | 功能 | iOS 裡做同一件事的地方 | 從那裡拿的 |
|---|---|---|---|
| `workshop-registration/list` | 找工作坊 | 「行事曆」的清單：[頁名](https://support.apple.com/…) | 一列的排法：`ItemRow`；兩欄：`NavigationSplitView` |

## 跟網頁共用

| 什麼 | 正本在哪裡 |
|---|---|
| 主色 | 沒有：網頁用設計系統的藍色 |
| 分類和狀態的顏色 | `apps/garden-club/GardenClub/workshops.json` |
| 用字 | `apps/garden-club/GardenClub/workshops.json` |
| 資料和權限 | `packages/api/workshops.ts` |
| 驗證規則 | `apps/garden-club/GardenClub/rules.json` |
```

- 「畫面」的第一欄是 `<流程>/<flow.json 的 nodes>`，每個畫面一列；最後一欄每一樣都寫用哪個元件做。
- 每個功能都有現成的，「iOS 沒有的」只寫一行「沒有：每個功能都有現成的元件」。「決定」是「自己做」「用 iOS 有的」「以後做」或「留在網頁」，後面都寫為什麼。
- 沒有網頁的 app，「跟網頁共用」每一樣寫「沒有：沒有網頁」。
