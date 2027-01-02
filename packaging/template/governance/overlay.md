## iOS app 的規則

有 `app-design-system.json` 的資料夾是 iOS app，用 `@qijenchen/app-design-system` 做。這一節只管它，其他的照 `AGENTS.md` 和設計系統，跟沒有 iOS app 時一樣。

使用者要流程圖（`ui-flow`）、原型或交接，先認是網頁還是 app；兩種都有又看不出來，才問一次。app 的照 `ios-app/SKILL.md`，不用網頁的元件。只是想先看走法，可以用網頁做示意：放在 app 的資料夾外，標明不是 iOS 的樣子。

| 在 app 的資料夾裡 | 照誰的 |
|---|---|
| 工作原則、開 PR | `AGENTS.md` |
| 做 app、網頁做成 app：順序和指令，先讀 | `node_modules/@qijenchen/app-design-system/skills/ios-app/SKILL.md` |
| 元件、間距、字級、顏色 | iOS；iOS 沒有的，元件庫的規格（同一個資料夾的 `llms.txt`） |
| `AGENTS.md` 指到的網頁規格、版面分類、`--layout-space-*` | 只管網頁 |

1. 先寫 `plan.md`：「功能」和「iOS 沒有的」讓使用者確認一次，整份寫齊才做畫面。
2. iOS 有的直接用，不包一層。元件庫有的不重做。兩邊都沒有的，使用者在「iOS 沒有的」那張表決定「自己做」才做。元件有錯，回報給元件庫，不改 `node_modules`。
3. 畫面照 iOS 做同一件事的那一個地方，不照長得像的，也不從好幾個 app 各拿一點。
4. 跟網頁共用的東西（有哪些見 `ios-app/SKILL.md` 的「4. 共用的東西只寫一次」），每一樣只寫在一個檔案裡。網頁長那樣，不是 iOS app 也長那樣的理由。
5. 可以自己決定的只有分類色、狀態色、主色、一列的排法（`ItemRow` 的參數）、標籤的樣子和位置（`Tag`）。其他地方要跟 iOS 不同，使用者要明確說過那一樣，並寫進 `custom.json`：改了什麼、哪一行程式、他的原話、日期。沒說的、差不多的、覺得比較好看的，都不算。
6. iPhone、iPad、iPhone Duo 都要能用，最低 iOS 26。版面看 size class 和寬度，不看裝置種類，也不看方向。

`npm run ios:check` 擋得下違反這些的程式和計畫；`npm run build` 會跑它，CI 也會。它看不出使用者是不是真的說過那句話，也看不出對人來說對不對：由沒參與做的人看，見 `ios-app/SKILL.md` 的第 7 步。
