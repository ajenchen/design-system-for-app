# Starter

用 `@qijenchen/app-design-system` 做的 iOS app，支援 iPhone、iPad、iPhone Duo，最低 iOS 26。

| 想做的事 | 看哪裡 |
|---|---|
| 操作 app | 用 Xcode 27.1 以上開 `apps/starter/Starter.xcodeproj`，在模擬器或手機上執行 |
| 看流程、每個元件的樣子和設計規格（Dev Mode） | iOS app 自己的 Storybook，下面的指令就能開 |
| 改畫面、加流程 | `node_modules/@qijenchen/app-design-system/skills/ios-app/SKILL.md` |
| 升級元件庫 | `node_modules/@qijenchen/app-design-system/` 裡的 `README.md`，「升級」那一節 |
| 哪些規則一定要守 | [governance/overlay.md](governance/overlay.md)，AI 開啟這個 repo 就會讀到 |
| 找元件和它的規格 | `node_modules/@qijenchen/app-design-system/llms.txt` |

```text
npm run setup:all         # 第一次才需要
npm run ios:check         # 檢查程式和計畫
npm run ios:storybook     # 看流程、元件和 Dev Mode
npm run ios:record        # 錄影
```

前三個在 Linux 上就能做，不需要 GitHub。錄影和上傳需要有 Xcode 27.1 以上的 Mac；沒有 Mac 怎麼錄，和每一步怎麼做，寫在 `ios-app/SKILL.md`。

以下是設計系統的產品範本，規則、GitHub 設定和檢查都適用。

