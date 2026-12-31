# 做 iOS app 的步驟

前四步寫在 `apps/<app>/plan.md`，格式在最後。`npm run ios:check` 會檢查，錯了會說要怎麼寫。要守的規則在 `governance/overlay.md` 的「iOS app 的規則」。

[App Review](https://developer.apple.com/app-store/review/guidelines/) 有兩條界線：

- 4.2：“Your app should include features, content, and UI that elevate it beyond a repackaged website.” 不是把網頁的畫面搬過來。
- 5.2.5：“Don't create an app that appears confusingly similar to an existing Apple product, interface (such as Finder), app (such as the App Store, iTunes Store, or Messages) or advertising theme.” 跟 Apple 學的是怎麼做一件事。名稱、圖示、主色、用字和分頁都是自己的。

## 1. 列出功能，不是列出畫面

看網頁的程式、規格和用字；沒有網頁，就從使用者說的列。一個功能是一件人要完成的事，例如「借一台投影機」，不是「清單頁」。想知道別人怎麼做，看知名的 app 走幾步、每一步留下什麼；長相不看，那是 iOS 的事。

## 2. 決定留哪些，讓使用者確認一次

| 在 iOS | 什麼時候 |
|---|---|
| `保留` | 人會在手機上做，或手機做得更好（拍照、通知、在現場） |
| `合併到「…」` | 跟另一個功能是同一件事的兩步 |
| `以後做：為什麼` | 有用，但第一版不需要 |
| `留在網頁：為什麼` | 很少做、要大螢幕、要鍵盤，或只有管理的人用 |

把整張表給使用者看，問一次。他說可以以後，把原話和日期寫進 `確認：` 那一行，才開始做。表後來改了，要再給他看。

## 3. 每個畫面找一個 iOS 做同一件事的地方

找 iOS 哪裡也在做這件事。長得像不算：傳檔案失敗要看 iOS 哪裡在傳檔案，不看訊息的輸入欄。

1. 先看要用的元件：規格的「在 iOS 哪裡做同一件事」找過的，直接用。沒有的，找 Apple 的使用手冊和 App Store 的圖。
2. 只選一個地方。一個畫面從三個 app 各拿一點，湊起來就不像 iOS。
3. 真的沒有，寫「沒有找到：」和找過哪裡，照《人機介面指南》和元件的規格排。

## 4. 共用的東西只寫一次

主色、分類和狀態的顏色、用字、資料、權限、驗證規則，網頁和 app 讀同一個檔案。網頁已經有這樣的檔案就用它；只寫在網頁的程式裡，就搬到一個 JSON 檔，網頁也改成 `import` 它。Xcode 只收自己資料夾裡的檔案，所以放在 `apps/<app>/<App>/`，網頁那一行加 `// @workspace-boundary-allow: 網頁和 app 讀同一個檔案`。

- 分類和狀態寫 `Hue` 的名稱（`ColorToken+Generated.swift`），例如 `"green"`；兩邊是同一組。
- 主色：網頁有自己的，就放進 `Assets.xcassets` 的 `AccentColor`，淺色和深色都要；沒有，就用設計系統的藍色，範本已經放好了。這是產品的顏色，不用寫進 `custom.json`。

## 5. 用元件庫的元件做

讀 `llms.txt`：最前面那一組（顏色、字級、版面、用字等）每一份都讀，再讀要用的元件的 `*.spec.md`。它們在 iOS 上的樣子看 `npm run ios:storybook`。層級寫「原生」的，照規格用系統元件。

- 顏色用 `ColorToken`、`Hue` 和 iOS 系統色；字級用系統的文字樣式；大小跟著字級走的用 `@ScaledMetric`。
- 內容用 `List`、`Form`，清單外面的加 `.pageMargins()`；多欄用 `NavigationSplitView`，分頁用 `TabView` 的 `.sidebarAdaptable`。
- 較新的 iOS 才有的 API 用 `if #available` 包起來，沒有時的樣子要一樣好用。
- 畫面寫在 `apps/<app>/<App>/`，Xcode 會自己加入。第一個畫面外面要留著 `RecordingStage`，錄影才能重來；release 版不含錄影的程式。

使用者明確要求某一樣跟 iOS 不同，才寫 `apps/<app>/custom.json`。`code` 是那一整行程式，`words` 一字不改；好幾行就寫好幾項；那一行改掉了，這一項也拿掉：

```json
[
  {
    "what": "公告那一列的底是黃色",
    "file": "GardenClub/Announcements.swift",
    "code": ".listRowBackground(Color.yellow)",
    "words": "公告那列底色幫我改黃色",
    "date": "2027-01-04"
  }
]
```

## 6. 錄下來，跟 iOS 並排看

1. 每個流程一個資料夾，放畫面和 `<流程>.flow.json`；共用的放外面。flow.json 寫畫面（`nodes`）、從哪裡來、做什麼，和要展示的路線（`journeys`）。`settingsOf` 是也要錄深色和最大字級的畫面，`order` 是第幾個，`links` 是不在路線上的動作，例如「取消」。
2. 每個流程都加上 `"devices": ["ipad", "duo", "duo-folded"]`，做不到的寫 `"without": { "duo": "原因" }`。寬螢幕上清單和內容並排，不用返回：那一步不一樣的欄位寫在 `"wide"` 裡：`action`、`detail`。摺手機的流程寫 `"iphone": false`，測試裡用 `turnHinge`、`turn`。其中一條走過 `half`（110 度）、`upright`（打開直拿）、`sideways`（摺著橫拿）。
3. 在 `apps/<app>/<App>UITests/` 用 `ScreenRecorder.flow("<流程>")` 走一遍，畫面名稱跟 flow.json 一樣。`.sheet`、`.fullScreenCover` 裡的畫面加 `.specSurface()`（在 `SpecRecorder`），不然 Dev Mode 會連後面的畫面一起量。
   清單的列，編輯時也用 `app.row("…")` 找；打字用 `write("…")`，拍過一張鍵盤會收走。
4. 錄影，打開 Storybook（下面的指令）。每個畫面跟第 3 步寫的 iOS 畫面並排看：有哪些東西、放在哪一邊、先後順序。使用者沒要求的差別就改掉。
5. 標準、深色、最大字級、最長的字、捲到一半，和每一種裝置都看過，`npm run ios:check -- --release` 沒有問題，才算完成。

app 用哪種語言錄，寫在 `app-design-system.json` 的 `language`，例如 `"en-US"`；沒寫就是繁體中文。

## 在 Linux 做什麼，在 Mac 做什麼

寫程式和檢查都在 Linux，只要連得到公司的 npm 鏡像。需要 Mac 的只有錄改過的流程和上傳。

| 在 Linux（Mac 也可以） | 用途 |
|---|---|
| `npm run ios:check` | 檢查程式、`plan.md`、`custom.json` 和畫面。沒有人寫過的名稱、元件庫沒有的參數、沒成對的括號，這裡就找得到；其他 Swift 的錯，到 Mac 建置時才知道。還沒寫、還沒錄的只列出來 |
| `npm run ios:check -- --release` | 上傳前用：每個流程都要錄過，而且錄的是現在的程式 |
| `npm run ios:storybook` | 看流程圖和 Dev Mode，跟網頁的 Storybook 分開。元件庫每個元件的圖、規格和 Dev Mode 也在這裡，不需要 Mac。還沒錄的流程先列出每個畫面用的元件。開著時改了 flow.json，執行 `npm run ios:stories` 更新 |
| `npm run ios:build-storybook` | 做出可以放到網站的 Storybook，在 `build/storybook`。加上 `-- --package` 裝成一個檔案，斷網也能打開 |
| `npm run ios:check-storybook` | 用瀏覽器檢查 Dev Mode 顯示的就是錄到的。元件庫的元件只看一個，加上 `-- --library` 看全部 |
| `npm run ios:handoff` | 把 app、元件庫和錄影的程式裝成一個檔案，帶去 Mac。只錄改過的流程；`-- --all` 錄全部，`-- --only <流程>` 只用 iPhone 錄一個，再加 `--device ipad` 換裝置（`iphone`、`ipad`、`duo`、`duo-folded`、`all`） |
| `npm run ios:import -- <檔案>` | 收下 Mac 帶回來的錄影。那裡建置失敗的話，說出 Xcode 說的錯 |

| 在 Mac | 用途 |
|---|---|
| `tar -xzf <產品>-for-mac.tgz && bash <產品>/record.sh` | 建置一次，錄下流程，在旁邊放一個要帶回去的檔案。只要 Xcode 27 和它的 iOS 模擬器，缺哪個它會說；不需要 Node.js、npm、git 或網路。怎麼裝在套件的 `README.md` |
| Xcode 的 Product → Archive | 上傳。這一步要連到 Apple |

在 Mac 上改了程式（建置時的錯、簽署的團隊、版本），要改回 Linux 的 repo，再打包一次；`record.sh` 會列出改過的檔案。程式就在那台 Mac 上的，不用打包：`npm run ios:record -- --changed` 錄完，再 `npm run ios:convert` 轉成 Storybook 的格式。

升級：`npm exec --package=@qijenchen/app-design-system@<版號> -- app-design-system-update`，再 `npm run setup:all`，看過畫面後開 PR。版號一律寫完整的。overlay.md 的「iOS app 的規則」、強調色和 app 的 `.storybook` 來自元件庫，會跟著升級；產品自己改過的不會被動到，升級時會列出來比對。

## plan.md

標題和欄位照抄，檢查用它們認。每一格都要寫，沒有就寫 `—`。

```markdown
# 社區活動中心

## 功能

確認：2027-01-04「可以，就照這張表」（保留 2、合併 1、留在網頁 1）

| 功能 | 給誰、為了什麼 | 多常用 | 資料、權限、用字 | 網頁在哪裡 | 別家怎麼走 | 在 iOS |
|---|---|---|---|---|---|---|
| 找工作坊 | 會員，看有哪些場次 | 每週 | 公開；叫「工作坊」，不叫「課程」 | `apps/web/src/workshops/` | — | 保留 |
| 報名 | 會員，留一個位置 | 每週 | 會員才能報名，額滿不能 | `apps/web/src/register/` | 先看內容再報名，之後在同一頁取消 | 保留 |
| 取消報名 | 會員，不能來的時候 | 每月 | 只能取消自己的 | `apps/web/src/register/` | — | 合併到「報名」 |
| 匯出名單 | 櫃台，活動前一天 | 每月 | 管理員 | `apps/web/src/admin/` | — | 留在網頁：要接到櫃台的電腦列印 |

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
| 驗證規則 | `packages/api/register.ts` |
```

- 「畫面」的第一欄是 `<流程>/<flow.json 的 nodes>`，每個畫面一列；最後一欄每一樣都寫用哪個元件做。
- 沒有網頁的 app，「跟網頁共用」每一樣寫「沒有：沒有網頁」。
