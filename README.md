# iOS 元件庫

用 SwiftUI 做的 iOS app 元件庫，支援 iPhone、iPad、iPhone Duo，最低 iOS 26。iOS 有的直接用原生，缺的才做；品牌色、狀態色、分類色來自 [`@qijenchen/design-system`](https://github.com/ajenchen/design-system)。

| 想做的事 | 看哪裡 |
|---|---|
| 看元件、流程和設計規格（Dev Mode） | Storybook，下面三行指令就能開 |
| 在 app 裡用這些元件 | [docs/ios-use.md](docs/ios-use.md) |
| 改元件、加元件、做示範產品 | [governance/overlay.md](governance/overlay.md)，再看 [docs/ios-component.md](docs/ios-component.md) |
| 發布到 npm | [docs/ios-release.md](docs/ios-release.md) |

```text
npm run setup:all         # 第一次才需要
npm run ios:recordings    # 拿雲端 Mac 錄好的畫面，不用自己有 Mac；要先 gh auth login
npm run storybook
```

有 Mac 和 Xcode 27.1 以上的話，開 `Catalog/Catalog.xcodeproj` 就能在模擬器或手機上操作每個元件和示範產品。

| 資料夾 | 內容 |
|---|---|
| `Sources/AppDesignSystem/` | 元件和它們的規格（`*.spec.md`） |
| `Catalog/` | 展示用的 app：每個元件的範例，和一個虛構的產品 |
| `Sources/SpecRecorder*/` | 錄下畫面、尺寸和 token，給 Storybook 用 |
| `apps/template/src/ios/` | Storybook 上的頁面和流程畫布 |
| `packaging/`、`scripts/ios/` | npm 套件，和錄影、顏色、檢查用的程式 |

## 設定

### Local, cloud, and container setup

自己的電腦：安裝 `scripts/.node-version` 寫的 Node.js，在這個資料夾執行 `npm run setup:all`。Windows 要用 WSL2 或 dev container；dev container 會自己執行。

雲端的 AI 工作階段：Setup script 貼這一行，網路要能連到 npm、`nodejs.org`、`cdn.playwright.dev` 和 `tuf-repo-cdn.sigstore.dev`。

```bash
cd design-system-for-app 2>/dev/null; [ ! -f scripts/cloud-setup.sh ] || exec bash scripts/cloud-setup.sh
```

代理伺服器、快取和怎麼確認裝好了，看 [docs/01-first-time-setup.md](docs/01-first-time-setup.md)。

### Company npm registry mirror

只連得到公司的 npm 鏡像時，提交 `governance/npm-registry.json`。怎麼寫、封閉網路少了哪些檢查，看 [docs/01-first-time-setup.md](docs/01-first-time-setup.md)。這是給這個 repo 用的；app 怎麼在封閉網路安裝元件庫，看 [docs/ios-use.md](docs/ios-use.md)。

## 設計系統帶來的部分

這個 repo 用設計系統的產品範本開的。跟 iOS 無關的只留下面這些，都有原因：

| 留著的 | 為什麼 |
|---|---|
| `governance/`、`.claude/`、`.agents/`、`.codex/`、`.devcontainer/`、`.npmrc`、`scripts/` 裡 `ios/` 以外的程式、兩個 workflow（`audit.yml`、`sync-design-system.yml`） | 設計系統產生的，升級時會更新；`npm run governance:check` 逐一比對，改了就失敗 |
| `docs/01`、`docs/04`、`docs/05` | 上面那些檔案的訊息和規則指到這三份 |
| `apps/template/index.html` | `Verify consumer` 至少要量到一個網頁，沒有就失敗 |

合併前要過的檢查只有 `Verify consumer`，在自己的電腦上是 `npm run verify:consumer`。設計系統升級看 [docs/04-ds-upgrade.md](docs/04-ds-upgrade.md)。

授權：MIT，見 [LICENSE](LICENSE)。圖片從哪裡來、哪些屬於 Apple，見 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
