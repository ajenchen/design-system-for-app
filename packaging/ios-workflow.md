# 做 iOS app 的步驟

前四步寫在 `apps/<app>/plan.md`，格式在最後；寫齊了才寫畫面。規則在 `governance/overlay.md`。`apps/<app>` 可以是 `apps/<產品>/app`。

[App Review](https://developer.apple.com/app-store/review/guidelines/) 每一個 app 都要過這兩條；有抽獎、小孩、健康、付錢或錄音的，先讀那一條：

- 4.2：“Your app should include features, content, and UI that elevate it beyond a repackaged website.” 不是把網頁的畫面搬過來。
- 5.2.5：“Don't create an app that appears confusingly similar to an existing Apple product, interface” 跟 Apple 學的是怎麼做一件事。名稱、圖示、主色、用字和分頁都是自己的。

## 1. 列出功能，不是列出畫面

看網頁的程式、規格和用字；沒有網頁，就從使用者說的列。功能是一件人要完成的事，例如「借一台投影機」。別的 app 只看走幾步、每一步留下什麼，不看長相。

## 2. 決定留哪些、哪些要自己做，讓使用者確認一次

| 在 iOS | 什麼時候 |
|---|---|
| `保留` | 人會在手機上做，或手機做得更好（拍照、通知、在現場） |
| `合併到「…」` | 跟另一個功能是同一件事的兩步 |
| `以後做：為什麼` | 有用，但第一版不需要 |
| `留在網頁：為什麼` | 很少做、要大螢幕、要鍵盤，或只有管理的人用 |

讀 `llms.txt`，每個功能查一次：iOS 和元件庫有現成的元件嗎？有就用。沒有，或少了什麼，寫進「iOS 沒有的」那張表，不能只寫「以後做」就帶過。「照誰做」只有兩種：

- Apple 自己的 app 有，只是沒有給別的 app 用，例如「行事曆」一週的時間表：照那個畫面。一部分一樣，就照那一部分，其餘照下一條。
- Apple 也沒有：找三個以上做得最好的產品，只拿它們共同的走法；樣子用 iOS 的元件、字級、顏色、距離和手勢排出來。

兩條路都寫：自己做的話用什麼排、多了哪些要自己顧（旁白、最大字級、轉向⋯）；不自己做的話用什麼代替、少了什麼。建議的寫在「決定」。

把兩張表一起給使用者看，問一次。iOS 不決定的事帶著建議一起問：誰可以做、誰看得到（一台裝置輪流用的，下一個人也算）、兩個人改了同一樣留哪一個、要緊的事對每一種人各用哪個詞。他說可以，就把原話和日期寫進 `確認：` 那一行。決定後來改了，要再給他看；做到一半才發現 iOS 沒有的，也一樣。

## 3. 每個畫面找一個 iOS 做同一件事的地方

只選一個，長得像不算：傳檔案失敗要看 iOS 哪裡在傳檔案，不看訊息的輸入欄。

1. 先看要用的元件：規格的「在 iOS 哪裡做同一件事」找過的，直接用。沒有的，找 Apple 的使用手冊和 App Store 的圖。
2. 真的沒有，寫「沒有找到：」和找過哪裡，照《人機介面指南》和元件的規格排。
3. 沒有元件的事先讀 Apple 那一頁，別的 app 不算。網址是 <https://developer.apple.com/design/human-interface-guidelines>（目錄）後面加：
   - 鎖定畫面、即時動態：`/live-activities`
   - 通知：`/notifications`
   - 快速鍵：`/keyboards`
   - iPad 的選單列：`/the-menu-bar`
   - 游標：`/pointing-devices`
   - 手寫、簽名：`/apple-pencil-and-scribble`，程式用 `PKCanvasView`
   - 把人留在一個 app 裡：iOS 的[「引導使用模式」](https://support.apple.com/zh-tw/111795)

照 Apple 的畫面自己做的，先把那個畫面拍齊，量它的距離、字級和手勢：每一種東西、裝置、大一級的字和深色都要。沒有 Mac 就用手機截圖，照螢幕的寬換算成 pt。拍了什麼寫進「量過的」。拿不到圖也能做，照指南和規格推，寫「還沒量：為什麼」。

## 4. 共用的東西只寫一次

主色、分類和狀態的顏色、用字（每一種人的說法）、資料、權限、驗證規則，網頁和 app 讀同一個檔案；規則寫不成 JSON 的，由伺服器判斷。網頁已經有就用它；只寫在網頁的程式裡，就搬到一個 JSON 檔，網頁也改成 `import` 它。Xcode 只收自己資料夾的檔案，所以放在 `apps/<app>/<App>/`；網頁在別的產品，那一行加 `// @workspace-boundary-allow: 網頁和 app 讀同一個檔案`。

- 分類和狀態寫設計系統的名稱，例如 `"deep-orange"`，用 `Hue(rawValue:)` 讀。
- 主色：網頁有自己的，就放進 `Assets.xcassets` 的 `AccentColor`，淺色、深色和各自的「增加對比」都要；沒有，就用設計系統的藍色，範本已經放好了。

## 5. 用元件庫的元件做

讀 `llms.txt` 最前面那一組，和要用的元件的 `*.spec.md`。

- 比 iOS 26 新的 API 用 `if #available` 包起來，沒有時也要好用。
- 第一個畫面外面要留著 `RecordingStage`，錄影才能重來。
- 自己做的放在自己的檔案，檔名寫進「自己做的話」，裡面的距離和樣子就不用逐行寫依據。數字放在一起：量的寫哪張圖，沒有圖的寫照哪個規格。
- 一次做一個流程，第 6 步看過再做下一個。

使用者明確要求跟 iOS 不同的，寫進 `apps/<app>/custom.json`。`code` 是那一整行程式，好幾行寫成 `["…", "…"]`，改掉了就拿掉；`words` 一字不改：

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
4. 錄影，打開 Storybook。每個畫面跟第 3 步的 iOS 並排看，使用者沒要求的差別就改掉。

錄影的語言是 `app-design-system.json` 的 `language`，例如 `"en-US"`；沒寫就是繁體中文。

## 7. 沒參與做的人看每一個改動

找另一個人或 agent，不告訴他為什麼這樣做。`npm run ios:check -- --ask` 列出要看什麼，他對著圖和 Apple 的指南，每一個改動都問：

1. 這裡的人要做什麼？一眼看得到、做得到嗎？
2. iOS 哪裡做同一件事？現在哪裡不一樣，為什麼，誰同意的？
3. 每個字、符號、顏色和旁白念的都是真的嗎？同一樣東西到處都同名、同樣子嗎？
4. 換一種情況還對嗎：最長的字、最大字級、深色、從右到左、轉向、捲過、iPad、iPhone Duo 的每一種拿法；沒有、一個、很多個；離線、載入中、做錯了、沒有權限？
5. 按下去以後呢：看得到結果、回得去嗎？寫的字會不會不見、會不會做兩次，游標停在哪裡？

圖的下緣切掉一半的不算錯。

他用 `-- --read <哪些> <誰> <幾處要改>` 記下來，改過的再看一次。沒有要改的，`npm run ios:check -- --release` 也沒有問題，才算完成。

## 在 Linux 做什麼，在 Mac 做什麼

| 在 Linux（Mac 也可以） | 用途 |
|---|---|
| `npm run ios:check` | 檢查程式、`plan.md`、`custom.json` 和畫面。名稱和元件庫的參數寫錯找得到；別的錯，到 Mac 建置時才知道 |
| `npm run ios:check -- --release` | 上傳前用：現在的程式每個流程都錄過，每個改動都有人看過 |
| `npm run ios:storybook` | 看流程圖和 Dev Mode。元件庫每個元件的圖、規格和 Dev Mode 也在這裡。開著時改了 flow.json，執行 `npm run ios:stories` |
| `npm run ios:build-storybook` | 做出網站用的 Storybook；`-- --package` 裝成一個檔案 |
| `npm run ios:check-storybook` | 用瀏覽器檢查 Dev Mode 跟錄影一樣；`-- --library` 也看元件庫 |
| `npm run ios:handoff` | 把 app、元件庫和錄影的程式裝成一個檔案，帶去 Mac。只錄改過的流程；`-- --all` 錄全部，`-- --only <流程>` 只用 iPhone 錄一個，再加 `--device ipad` 或 `all` |
| `npm run ios:import -- <檔案>` | 收下 Mac 帶回來的錄影 |

好幾個 app 時每個都做，`-- --app apps/<app>` 只做一個。

| 在 Mac | 用途 |
|---|---|
| `tar -xzf <產品>-for-mac.tgz && bash <產品>/record.sh` | 建置一次，錄下流程，在旁邊放一個要帶回去的檔案。Mac 怎麼準備在套件的 `README.md` |
| Xcode 的 Product → Archive | 上傳 |

在 Mac 上改了程式，要改回 Linux 的 repo，再打包一次；`record.sh` 會列出改過的檔案。程式就在 Mac 上的不用打包：`npm run ios:record -- --changed` 錄完，再 `npm run ios:convert`。

升級照套件的 `README.md`，看過畫面後開 PR。

## plan.md

標題和欄位照抄。每一格都要寫，沒有就寫 `—`。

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
