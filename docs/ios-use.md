元件庫是一個 Swift package，用 npm 安裝。建置時不連網路，也不需要 GitHub。需要 Xcode 27.1 以上，app 最低支援 iOS 26。

## 加到已經有的 app

1. 在 app 的資料夾執行 `npm install --save-exact @qijenchen/app-design-system`。`node_modules` 不進 git，所以在別台電腦和 CI 上，要先 `npm ci` 才能開 Xcode。
2. 在 Xcode 選 File → Add Package Dependencies → Add Local，選 `node_modules/@qijenchen/app-design-system`，把 `AppDesignSystem` 加到 app。
3. 在 Build Settings 把 Swift Language Version 設成 6。還不能換的 app，把 Forward Trailing Closures 設成 Yes。兩個都沒設，`ItemRow("…") { … }` 這類寫法會把內容放到別的位置，Xcode 只會警告。
4. 在專案的 Info → Localizations 加上繁體中文。元件自己的字有中文和英文，app 沒有的語言不會出現。手機是別的語言時，用手機語言順序裡的下一種；都沒有，就用 app 在 Xcode 設的開發語言。
5. 會拍照的 app，在 Info 加上相機的用途說明（`NSCameraUsageDescription`），不然一開相機 app 就會關閉。
6. 在畫面裡匯入，放進系統的 `List`、`Form` 和工具列。邊距、分隔線、深色和字級由 iOS 處理。

```swift
import AppDesignSystem
import SwiftUI

struct EquipmentList: View {
    let items: [Equipment]

    var body: some View {
        List(items) { item in
            ItemRow(item.name, subtitle: item.place, tag: Tag("可借用", hue: .green))
        }
        .navigationTitle("器材借用")
    }
}
```

app 自己有同名的型別時（例如 `Tag`、`Photo`、`Comment`），元件庫的寫成 `AppDesignSystem.Tag`。

步驟和元件的規格從套件的 `llms.txt` 開始看。

## 開一個新產品

執行 `npx @qijenchen/app-design-system init garden-club`，照它最後印的步驟做。只連得到公司鏡像的網路，先看「封閉網路」。會得到一個設計系統的產品 repo，裡面有：

- `apps/garden-club/`：iPhone、iPad、iPhone Duo 都能用的 Xcode 專案，有一個畫面和一個流程。
- UI 測試：把流程走一遍，錄下每個畫面。
- 它自己的 Storybook：流程的畫布和 Dev Mode，跟這個元件庫的一樣。元件庫的每個元件也在裡面，有 iOS 上的樣子、規格和 Dev Mode。
- `npm run ios:check`：檢查程式、計畫和客製化有沒有照規則。
- `governance/overlay.md`：最後一節是 iOS app 的規則，AI 開啟這個資料夾就會讀到。

## 加到已經有網頁的產品

在設計系統的產品 repo 根目錄執行 `npx @qijenchen/app-design-system add garden-club`。要跟網頁在同一個產品，加上 `--in apps/<產品>/app`。它先列出會寫哪些檔案，看過以後加上 `--yes` 才寫。再做一個 app，就再執行一次。

- 新增 `apps/garden-club/`：Xcode 專案、第一個畫面和流程、它自己的 Storybook 和 `app-design-system.json`。
- 修改 `package.json`、`.gitignore`，並在 `governance/overlay.md` 最後加一節，前後有記號。網頁的程式、網頁的 Storybook 和你自己的規則一個字都不改。
- 有還沒 commit 的修改、名稱已經有人用、設計系統太舊時，它不寫，會說怎麼解決。
- repo 自己有檢查把 `apps/` 裡都當成網頁的，要略過有 `app-design-system.json` 的資料夾。

從網頁做成 app 的順序寫在套件的 `skills/ios-app/SKILL.md`：列功能、讓使用者確認一次，替每個畫面找 iOS 做同一件事的地方、量好，最後才做。

## 錄影和檢查

寫程式、檢查和看 Storybook 都在 Linux 或 Mac 上做，不需要 GitHub，也沒有費用。iOS 的畫面只有 Mac 上的模擬器畫得出來，所以錄影要到 Mac 上做：一個檔案過去、一個檔案回來。這台 Mac 只要有 Xcode，不需要 Node.js、git 或任何網路。

寫程式的電腦：

```text
npm run ios:check
npm run ios:record
```

它把 app、元件庫和錄影的程式裝成 `build/garden-club-for-mac.tgz`，只錄改過的流程；檔名是 repo 資料夾的名稱。裡面有產品的程式，帶出公司前先確定公司准許。在 Mac 上：

```text
tar -xzf garden-club-for-mac.tgz && bash garden-club/record.sh
```

它錄完，在旁邊放 `garden-club-from-mac.tgz`。建置失敗也有這個檔案，裡面是 Xcode 說的話。帶回來：

```text
npm run ios:import -- garden-club-from-mac.tgz
npm run ios:storybook
npm run ios:check -- --release
```

錄影不放進 git，一個流程錄三種裝置大約 2 MB。指令還能怎麼用、程式就在 Mac 上時怎麼錄，見 `ios-app/SKILL.md` 的「指令」。

`ios:check` 是 app 的 `build`，所以 `npm run verify:consumer` 會跑到它。推到 GitHub 以外的地方時，推送前的檢查會擋；推到 GitHub 時由 CI 擋。

### 那台 Mac 要先裝什麼

只裝一次。要 Apple 晶片的 Mac、macOS 26.6 以上（[條件](https://developer.apple.com/documentation/xcode-release-notes/xcode-27-release-notes)），和兩個檔案：

1. Xcode 27.1 以上，從這一版開始有 iPhone Duo：到 [Apple 的下載頁](https://developer.apple.com/download/all/)下載 `.xip`，在那台 Mac 上打開，移到「應用程式」。
2. 它的 iOS 模擬器：在一台有網路、裝了同一版 Xcode 的 Mac 上執行 `xcodebuild -downloadPlatform iOS -exportPath ~/Downloads`，會得到一個 `.dmg`。

帶進去以後執行一次，做法照 [Apple 的說明](https://developer.apple.com/documentation/xcode/downloading-and-installing-additional-xcode-components)：

```text
sudo xcode-select -s /Applications/Xcode.app
sudo xcodebuild -license accept
xcodebuild -runFirstLaunch
xcodebuild -importPlatform <那個 .dmg>
```

少了哪一個，`record.sh` 一開始就會說。

上傳到 TestFlight 或 App Store 時，那台 Mac 要連得到 Apple。只有這一步需要網路。

## 沒有 Mac 的時候

這些做得到：

- 看每個元件在 iOS 上的樣子、深色、最大字級、尺寸和規格：`npm run ios:storybook`。圖跟著套件一起裝好，不需要網路。
- 寫計畫和程式，用 `npm run ios:check` 檢查。
- 看還沒錄影的流程：每個畫面做什麼、用哪些元件，每個元件都有圖。

做不到的是看自己的 app 長什麼樣子、確定 Xcode 建置得過，和上傳。也過不了 `npm run ios:check -- --release`。能公開的 app 可以借 GitHub 的 Mac，見 `ios-app/SKILL.md`。

## 封閉網路

網路裡連得到公司的 npm 鏡像，全部就都裝得起來，不需要 GitHub。鏡像要有哪些檔案，列在套件的 `npm-files.txt`，Linux、Windows 和 Mac 的都在裡面；會自己向 npmjs.com 拿的鏡像不用準備。檢查用的工具有幾個檔案是分電腦的，只要準備自己用到的那幾種。已經開好的產品，用這行列出它要的：

```text
jq -r '.packages[].resolved // empty' package-lock.json governance/*package-lock.json | sort -u
```

開新產品，先告訴 npm 鏡像在哪裡。要登入的鏡像才需要第二行：

```text
npm config set registry http://npm.example.com/
npm config set //npm.example.com/:_authToken <權杖>
npx @qijenchen/app-design-system init garden-club --closed-network
```

`init` 把鏡像的網址寫進產品的 `governance/npm-registry.json`，權杖留在自己的 `~/.npmrc`。`--closed-network` 是說這裡只連得到鏡像；少了哪些檢查，每次 `npm run setup:all` 都會列出來。加到已經有網頁的產品時，這個檔案已經在了。其他設定，例如檢查用的瀏覽器從哪裡下載，看產品 repo 的 `docs/01-first-time-setup.md`；沒有設定時，檢查用電腦上的 Chrome。

只用元件的 app 不需要鏡像，把一個檔案帶進去就好：`npm install ./qijenchen-app-design-system-<版號>.tgz`。

### 把做好的 Storybook 帶進去看

流程、每種裝置和 Dev Mode 都跟外面一樣。瀏覽器不讓直接打開的 `index.html` 讀旁邊的檔案，所以帶的是一個自己會開網址的檔案：

```text
npm run ios:build-storybook -- --package
```

app 資料夾的 `build/storybook-package/` 裡會有一個 `.tgz`。帶進去，用 `tar -xzf <檔案>` 解開，再執行一行。它會打開瀏覽器，不用裝任何東西，也不用網路：

| 電腦 | 執行 |
|---|---|
| Windows | `package\open.cmd`，或在檔案總管點兩下 |
| Mac | `bash package/open.command` |
| Linux，有 Node.js | `node package/serve.mjs` |

給很多人看，就把 `package/site` 放到公司內部的網站主機，或放上公司的 npm 鏡像：第一行加上 `--registry=<鏡像的網址> --name=@<公司>/<名稱>`，`npm publish <檔案>`，裡面的人執行 `npm exec --yes @<公司>/<名稱>`。沒有寫 `--registry` 的檔案發布不出去，寫 npmjs.com 也不行，因為還沒公開的產品會被所有人看到。

## 升級

- 只用元件：`npm install --save-exact @qijenchen/app-design-system@<版號>`，再建置。
- 用 `init` 或 `add` 開的產品：`npm exec --package=@qijenchen/app-design-system@<版號> -- app-design-system-update`，再 `npm run setup:all`。範本的檔案也更新，改過的只列出來。

只升了一個套件，或網頁升級設計系統後顏色變了，`npm run ios:check` 會說。

`npm run setup:all` 因為弱點（`GOV-DEPENDENCY-BOOTSTRAP-001`）失敗，是相依的工具有新的公告。先升級到元件庫的最新版；還沒有新版時，把 `package.json` 的 `overrides` 裡那個改成修好的版本，執行 `npm install --package-lock-only`，再 `npm run setup:all`。
