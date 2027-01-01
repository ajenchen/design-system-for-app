# 團隊工作

團隊用來分工，虛構的範例產品：有哪些事、誰在做、做到哪裡。

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `team-work-find` | 挑一個專案 | 「提醒事項」的「我的列表」（`reminders-root`） | 一列是圖示、名稱和一個數字，點了就到那一份清單 | 「郵件」的信箱：排法一樣。數字是還沒看過的有幾件，這一點照它 |
| `team-work-states` | 還沒有任何工作，知道這裡是空的、從哪裡開始 | 「檔案」的空檔案夾（`files-empty`） | 整頁一個圖示和一句話 | 「提醒事項」：只有一行灰字 |
| `team-work-states` | 沒有網路，還是看得到上次存的，也知道那是什麼時候的 | [「郵件」的收件匣](https://support.apple.com/zh-tw/guide/ipad/ipad99a3ef9e/ipados) | 一行小字說什麼時候更新的 | 「尋找」的裝置：離線時留著上次的位置 |
| `team-work-states`、`team-work-read-only` | 沒有權限看，知道要找誰 | [螢幕使用時間的「請求取用權」](https://support.apple.com/zh-tw/127512)，擋住的網站：「在孩子想要存取的網站上，點一下「請求取用權」」；那個畫面沒有看過 | 照 `ContentState`：整頁一個鎖頭，說誰才看得到、要找誰 | [問過以後的 App Store](https://support.apple.com/zh-tw/125399)：app 的頁面裡一張有鎖頭的卡片，圖示照它 |
| `team-work-states`、`team-work-read-only` | 這一頁沒載到，再試一次 | News 沒有網路的頁（`offline-news-tab-2-after`）、「地圖」沒有網路時搜尋（`offline-maps-search`）、「捷徑」沒有網路時的「捷徑資料庫」（`offline-shortcuts-gallery`） | 照 `ContentState`：說發生什麼事，跟 News 和「地圖」一樣；它們沒有按鈕，下面那顆照「捷徑」的「打開設定」，這裡是「再試一次」 | 「訊息」的[「尚未送達」](https://support.apple.com/zh-tw/118433)：再送一次自己寫的 |
| `team-work-states`、`team-work-read-only` | 等工作從伺服器來 | News 第一次打開（`loading-news-start-10`） | 一個轉圈和一行字，照 `ContentState` 的載入中 | 「地圖」（`loading-maps-place-6`） |
| `team-work-read-only` | 還沒有留言，知道這裡會放什麼 | 「檔案」的空檔案夾（`files-empty`） | 一個圖示和一句話 | 「提醒事項」：只有一行灰字 |
| `team-work-states` | 往下看更早的，沒載到就再試一次 | News 沒有網路時，清單的最後（`offline-news-start-end`） | 照 `LoadMoreRow`：前面的都還在，只在最後說沒載到。那裡沒有按鈕，按鈕的依據在 `LoadMoreRow` 的規格 | 「郵件」、Podcast、「訊息」、「地圖」 |
| `team-work-states` | 看到最後一件，知道後面沒有了 | [「通知中心」](https://support.apple.com/zh-tw/guide/iphone/iph6534c01bc/ios)：「向上捲動以查看較早的通知（如果有的話）」；那個畫面沒有看過 | 照 `List` 的 `Section`：最後一件下面的 footer，一句灰色的小字 | 「檔案」（`files-columns-standard`）：最下面寫「2個項目」，說的是一共有幾個、「聯絡人」（`people-contacts-below`）：最後一個人下面什麼都沒有 |
| `team-work-states` | app 不能再用了，知道自己的東西還在、去哪裡拿 | [「音樂備忘錄」停止以後](https://support.apple.com/zh-tw/guide/musicmemos/apd607d86ee6/web)：「打開「音樂備忘錄」時會顯示對話框，指出您可以將音樂靈感輸出到「語音備忘錄」App 並繼續使用」 | 一打開就說，說東西去哪裡看，也給一顆按鈕幫忙帶過去。那裡是對話框，按「好」就回到 app；這裡沒有 app 可以回去，所以是整頁 | — |
| `team-work-read-only` | 打開連結，那件工作已經不在了，知道可能是什麼原因 | 「捷徑」打開已經不在的連結（`gone-link`）：「找不到捷徑」「捷徑連結可能無效或已遭刪除。」 | 標題說找不到，下面一句說兩個可能的原因，沒有按鈕。那裡沒有圖示，這裡有，因為每一種整頁的說明都由 `ContentState` 畫 | 「備忘錄」的[停止共享](https://support.apple.com/zh-tw/guide/iphone/iphe4d04f674/ios)：從別人的裝置上消失，什麼都沒說、「音樂」裡[已經下架的歌](https://support.apple.com/zh-tw/118287)：還在清單裡，灰色，旁邊寫「無法使用」、Safari 打不開的網頁（`safari-failed`）：是連不上，不是東西不在 |
| `team-work-find` | 在寬的螢幕打開，旁邊就有一件可以看 | 「聯絡人」（`wide-contacts-root`、`wide-contacts-list-chosen`、`wide-contacts-search-nothing`） | 一打開，第一件就在旁邊；換一個專案時旁邊只有一句話；搜尋時旁邊不變。那裡沒有未讀；這裡沒有人點過的還是未讀，因為是 app 自己打開的 | 「設定」（`signin-settings`）：一打開，旁邊也已經有一頁，是「一般」，不是清單的第一個 |
| `team-work-find` | 用標題或編號找一件 | 「聯絡人」的搜尋（`contacts-search`、`contacts-search-nothing`） | 邊打邊找，找不到就說沒有結果 | 「提醒事項」：找不到時沒有說 |
| `team-work-find` | 不打開就知道是誰的事 | Mac 的「提醒事項」把[指派對象的圖片或姓名縮寫](https://support.apple.com/zh-tw/guide/reminders/remnf1ce7672/mac)放在那一件上 | 那一件上的小頭像。站在列的最後，是使用者：一列的排法 | iPhone 的「提醒事項」：手冊只寫怎麼指派，沒有圖 |
| `team-work-find` | 一件工作有好幾個人，一眼看到有誰 | [「訊息」的投票](https://support.apple.com/zh-tw/guide/iphone/iphde1787df4/ios)：選了那一項的人疊在列的最後 | 疊在一起的頭像 | Mac 的「提醒事項」：只能指派給一個人 |
| `team-work-find`、`team-work-view` | 在清單裡看做到哪裡了 | [App Store Connect 的版本清單](https://apps.apple.com/tw/app/id1234793120) | 名字下面，一個有顏色的圓形小符號和灰色的字；等著的是黃色的時鐘，好了的是綠色的打勾 | 「課業」：灰字在列的最後 |
| `team-work-find`、`team-work-view` | 在清單裡看哪一件先做 | [「提醒事項」的「重要性」](https://support.apple.com/zh-tw/guide/iphone/iph88463e18/ios) | 一到三個驚嘆號，用主色，越多越重要。這裡有四級，iOS 只有三個記號，所以最低的一級沒有。放在第二行、狀態的後面，是使用者：一列的排法 | — |
| `team-work-view`、`team-work-filter` | 只看還沒做完的 | 「提醒事項」：「[已完成的項目會在列表上隱藏](https://support.apple.com/zh-tw/guide/iphone/iph3fb74d597/27/ios/27)」 | 一開始看不到完成的，「更多」裡有「顯示已完成」 | — |
| `team-work-filter` | 只留下符合條件的 | Numbers 的[過濾](https://support.apple.com/zh-tw/guide/numbers-iphone/tan28bd63a8a/ios) | 一個面板，改了馬上生效，只有關閉 | 「課業」：一個選單；「提醒事項」的智慧型列表：存成另一份清單 |
| `team-work-view` | 把清單換一種順序看 | [「提醒事項」的「排序方式」](https://support.apple.com/zh-tw/guide/iphone/iph82596cb20/ios) | 在「更多」裡，照期限、建立時間、重要性或標題排 | 「檔案」的「更多」（`files-menu`）：選了的打勾，下面寫升冪還是降冪，再點一次就反過來，這一點照它 |
| `team-work-view` | 把清單分成一組一組看 | [「備忘錄」的「依日期分類」](https://support.apple.com/zh-tw/guide/iphone/ipha61270292/ios) | 在「更多」裡選，選了清單馬上分好 | 「檔案」（`files-menu`）：只有順序、「提醒事項」的分區：要自己一件一件放進去 |
| `team-work-write`、`team-work-fold`、`team-work-fields`、`team-work-follow` | 看一件工作，順手改掉不對的地方 | 「提醒事項」的[詳細資訊](https://support.apple.com/zh-tw/guide/iphone/iphec7a1de82/ios) | 名稱和附註點了就寫，日期和重要性各一列 | 「行事曆」的行程、「聯絡人」：要先按「編輯」 |
| `team-work-read-only` | 打開別人的一件工作，看得到，但不能改 | 「行事曆」的[唯讀行事曆](https://support.apple.com/zh-tw/guide/iphone/iph7613c4fb/ios)：「每個人都可以檢視的唯讀版本，但無法進行更改」 | 內容都看得到，改的功能都沒有 | 「設定」的「關於本機」（`settings-about`）：只能看的列沒有箭頭，這一點照它、「備忘錄」的「只限檢視和下載」：手冊沒有圖 |
| `team-work-finish` | 做完了，在它自己那一頁說一聲 | [「課業」的「標示為已完成」](https://support.apple.com/zh-tw/guide/schoolwork-teacher/phxdc5deb476/1/ios/1.0) | 頁面裡一顆實心的按鈕 | 「提醒事項」：在清單裡點圓圈 |
| `team-work-fields` | 從六種狀態裡換一種 | 沒有找到 | 照 `Picker`：一列一個選單，選了的打勾，留在同一頁 | 「提醒事項」：只有完成和沒完成、「課業」：也是、App Store Connect：跟著審查走，不是人選的 |
| `team-work-fields`、`team-work-act` | 把一件事交給別人 | [「提醒事項」的指派](https://support.apple.com/zh-tw/guide/iphone/iph2a8f9121e/27/ios/27) | 從成員裡選，自己也在裡面 | 「行事曆」的邀請對象：請人來，不是把事情交給人 |
| `team-work-follow` | 把一件大事拆小 | [「提醒事項」的子任務](https://support.apple.com/zh-tw/guide/iphone/iph82596cb20/ios) | 「子任務」這個名字 | 「備忘錄」的核對清單：不能交給別人 |
| `team-work-act` | 一次處理好幾件 | 「提醒事項」的[選取提醒事項](https://support.apple.com/zh-tw/guide/iphone/iph82596cb20/ios) | 先選好，再用按鈕指派、移動、完成或刪除 | 「檔案」：按鈕排在最下面 |
| `team-work-create` | 寫下一件要做的事 | [「提醒事項」的新增提醒事項](https://support.apple.com/zh-tw/102484) | 一個面板，左上叉叉、右上打勾；標題和說明在最上面，日期在下面 | 「行事曆」的新增行程（`calendar-new`、`calendar-new-discard`）：沒有標題就不能新增，寫了又離開會問要不要捨棄，這兩點照它 |
| `team-work-discuss` | 說一句話，請別人回 | Pages 的[註解](https://support.apple.com/zh-tw/guide/pages-iphone/tancde3b34f/ios) | 一則一則往下排，每一則後面有「⋯」 | 「訊息」：左右分邊，是兩個人在對話 |
| `team-work-photo` | 把照片附在一件工作上，讓別人看得懂 | [TestFlight 的「Send Feedback」](https://apps.apple.com/tw/app/id899247664) | 「加入照片」自己一張卡片，照片直接放在它下面 | 「提醒事項」的[加入照片](https://support.apple.com/zh-tw/guide/iphone/iphec7a1de82/ios)：一樣從圖庫或相機加，但手冊沒有加好以後的圖 |
| `team-work-follow` | 看誰改了什麼 | Pages 的[活動](https://support.apple.com/zh-tw/guide/pages-iphone/tan985ba6c07/ios) | 「活動」這個名字，一天一段 | 「備忘錄」的活動 |
| `team-work-follow` | 刪除一件很大的工作，底下別人的工作不會跟著不見 | 「照片」的[刪除相簿](https://support.apple.com/zh-tw/guide/iphone/iphc0fc668ab/ios)：「當你刪除相簿時，其中的照片和影片仍會保留在你的照片圖庫中」 | 只有外面那一個不見，裡面的留著。子任務是那一件自己的步驟，所以跟著刪除；哪些會刪除、哪些會留著，刪除前都會說 | 「備忘錄」的[刪除檔案夾](https://support.apple.com/zh-tw/guide/iphone/ipha61270292/ios)：裡面的備忘錄一起刪除，還可以從「最近刪除」拿回來，這裡不行 |
| `team-work-rate` | 給做好的東西幾顆星 | Podcast 的[評分與評論](https://support.apple.com/zh-tw/guide/iphone/iphf4ff5843c/ios)：「點一下星星來從 1 到 5 評分」 | 五顆星，點一下就給，也可以再寫幾句話 | iOS 請人評 app 的視窗（`rating-ios`）：評的是整個 app |

- 指派和「提醒事項」不一樣的地方：一件工作可以有好幾個人，成員也多，所以在下一頁選，可以搜尋。清單上把他們的頭像疊在一起，見 Avatar 規格的「好幾個人」。
- 依負責人分組時，好幾個人的那一件只排在第一個人下面，頭像留著，看得到還有誰。從 iOS 推導：`List` 記的是選了哪一件，同一件出現兩次，選一列就會選到兩列。
- 選取時只動看得到的：換一個專案，選取就結束；選好的那一件在旁邊做完或刪掉，不在清單上了，就不再算在裡面。從 iOS 推導：標題寫的件數和按鈕動到的，要跟打勾的那幾列一樣。
- 使用者決定的：狀態用圖示加字；優先順序用圖示，放在第二行；不寫有幾個子任務、幾個人負責。原話（2027-01-01）：「狀態只用 icon+label而已,且 assignee 可能有多個，x人負責和頭像應該是取一放即可」、「我覺得優先度好像可以找一個適合的圖示直接放進第二行，然後不需要有幾個子任務以及幾個人負責的文字」。詳情頁照 LabeledContent 規格的「值只寫字」，圖示只在選的地方和清單上出現。
- 狀態的顏色說的是輪到誰：藍色有人在做，黃色在等，綠色做好了，灰色沒有人要做。
- 子任務和「提醒事項」不一樣的地方：每一件都有自己的負責人和期限，有的還有自己的子任務。清單上不寫有幾件，打開才看得到。
- 「課業」還會說花了多少時間。這裡沒有做。
- `team-work-photo` 還沒有 iPhone Duo 的圖：Xcode 的 iPhone Duo 模擬器裡沒有「照片」，正在試能不能不靠它選照片。真的 iPhone Duo 有。
