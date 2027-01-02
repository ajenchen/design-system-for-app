# 發布 iOS 元件庫到 npm

一版有兩個套件，版號一樣，只寫在 `packaging/package.json`：

- `@qijenchen/app-design-system`：元件、規格、範本和工具，0.5 MB。
- `@qijenchen/app-design-system-pictures`：每個元件在 iOS 上的樣子和 Dev Mode 的尺寸，大約 14 MB，沒有程式。產品的 Storybook 用它，所以沒有 Mac 也看得到元件。只用元件的 app 不裝它。

`npm run ios:pack` 會把兩個都打包到 `build/npm/`，CI 用的是同一支程式。圖來自轉好的錄影（`npm run ios:recordings`）；還沒錄的會列出來，不會放進去。

## 發布一版

1. 改 `packaging/package.json` 的 `version`，開 PR。CI 的「npm package」會用打包好的檔案演練一遍，只差沒有發布。改了檢查或這裡的步驟，推之前先用上次的錄影在 Linux 跑新產品的 `ios:check -- --release`、`build-storybook`、`ios:check-storybook`，大約一分鐘。
2. 合併到 `main`。那裡的「npm package」這時只問 npm 權杖能不能用，用一行寫出結果，什麼都不送。
3. 擁有者說「發版」之後，在 `main` 執行發布：`gh workflow run release.yml --ref main -f publish=true`。`main` 的「iOS checks」和「iOS library」要先跑完。每個畫面都要錄過，而且錄的就是這一版；有幾個檢查平常只列出還沒完成的（`release.yml` 的「Nothing waits for a repair, a picture or an answer」），加上 `-- --release` 一個都不能剩；每個改動也要有沒參與做的人看過（`node scripts/ios/reading.mjs --ask`）。少一樣就不會發布。這一項跟其他檢查同時跑，大約 8 分鐘；「哪些檢查還有用」沒有先量好提交（`node scripts/ios/account.mjs --measure`），就多 10 分鐘。之前先跑 `npm run ios:recordings` 和 `npm run ios:private`：錄到的字也不能有私人詞彙，而 CI 沒有名單，不能替你看。

流程只打包一次，後面每一步用到之前，都先核對是同樣的兩個檔。打包以後的檢查同時跑，全部過了才發布。只有一項失敗，按「Re-run failed jobs」，只重跑那一項和等它的：

| 步驟 | 確認什麼 |
|---|---|
| Pack | 打包，用它開一個新產品。錄的就是這一版，不是就停 |
| Nothing waits for a repair… | 只在發布時跑：平常只列出還沒完成的檢查，這時一個都不能剩 |
| Installs in a network… | 用設計系統的同一支檢查，在一般網路和「只連得到公司 npm 鏡像」的網路各跑一次：開新產品、安裝、建置。從第二版開始，也把上一版的產品升級一次 |
| Builds and records on a Mac with Xcode alone, without network | 四台 Mac 同時跑，一台錄一種裝置。每一台只拿到 Linux 打包來的那一個檔。切斷網路，PATH 裡沒有 Node.js、npm 和 Homebrew，用那一行指令建置、錄影、裝成帶回來的檔案。錄 iPhone 的那一台最早錄完，再確認 release 版沒有錄影的程式，和打包好的 Storybook 打得開 |
| The packed Storybook opens on Windows… | 切斷網路、沒有 Node.js，用 `open.cmd` 打開，再用瀏覽器檢查一遍 |
| The new product shows its flow in Storybook | 在沒有網路的 Linux 一個一個收下四台 Mac 帶回來的檔案，少一個就是紅的。Dev Mode 看得到，`ios:check -- --release` 沒有問題 |
| Goes into a product that has a web app… | 在「只連得到公司 npm 鏡像」的網路，把 app 放到產品的網頁旁邊，再升級一次：網頁的程式和產品自己的規則沒有變，不用 Mac 的事都在 Linux 做得到，沒有一步用到 GitHub。指令照 `docs/ios-use.md` 寫的那幾行跑 |
| Publish | 兩個都發布到 npm，先圖後元件，附上來源證明 |
| npm has it… | 從 npm 拿回來的就是這兩個檔，再用它們開一個新產品 |
| Release on GitHub | 建立版本頁，附上兩個套件、`npm-files.txt`，和元件庫自己的 Storybook 裝成的一個檔案（大約 100 MB），給連不到外面的人看 |

相依套件有新的弱點公告時，在這個 repo 的 `package.json` 把 `overrides` 改成修好的版本，更新鎖檔，再發一版。新產品直接拿到修好的版本，舊產品執行 `app-design-system-update` 就會升上去。設計系統自己也修好之後，不必做任何事。

## 只有擁有者能做的事

權杖不要貼在對話裡，也不要給任何人。

### 第一次發布之前

1. 開 <https://www.npmjs.com/settings/ajenchen/tokens/granular-access-tokens/new>，建立一個只能送審的權杖：
   - Token name：`app-design-system first release`
   - Bypass two-factor authentication：不勾
   - Packages and scopes 的 Permissions：`Read and write (stage only)`，選 `Only select packages and scopes`，再選 `@qijenchen`
   - Expiration：7 天
   - 按 Generate token，複製權杖
2. 開 <https://github.com/ajenchen/design-system-for-app/settings/secrets/actions/new>，Name 填 `NPM_STAGE_TOKEN`，Secret 貼上權杖，按 Add secret。

然後說「發版」。這個權杖只能把版本送去等你核准，不能發布；這個 repo 其他分支的流程也讀得到它，所以只留 7 天，用完就刪。

### 第一版送出之後

3. 開 <https://www.npmjs.com/>，在 Staged Packages 找到 `@qijenchen/app-design-system-pictures` 和 `@qijenchen/app-design-system`，兩個都按 Approve，用兩步驟驗證確認。流程會等一小時；超過了就到那次執行按 Re-run failed jobs。
4. 到 <https://github.com/ajenchen/design-system-for-app/settings/secrets/actions> 刪掉 `NPM_STAGE_TOKEN`，並到 npm 的 Access Tokens 頁刪掉那個權杖。

### 第二次發布的當天

npm 要求設定後兩天內成功發布一次，否則設定失效，所以等到要發布時再做。做完之後，以後發版都不必再登入 npm。

5. 兩個套件各做一次，填的內容一樣：開 <https://www.npmjs.com/package/@qijenchen/app-design-system/access> 和 <https://www.npmjs.com/package/@qijenchen/app-design-system-pictures/access>，在 Trusted Publisher 選 GitHub Actions，填：
   - Organization or user：`ajenchen`
   - Repository：`design-system-for-app`
   - Workflow filename：`release.yml`
   - Environment name：`npm-release`（第一次發布時 GitHub 自己建立的）
   - Allowed actions：勾 `npm publish`
6. 發布成功後，這兩頁的 Publishing access 選 `Require two-factor authentication and disallow tokens`。
