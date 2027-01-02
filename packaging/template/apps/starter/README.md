# Starter

iPhone、iPad、iPhone Duo 用的 app，最低 iOS 26，用 `@qijenchen/app-design-system` 做。

## 第一次

在 repo 的根目錄執行 `npm run setup:all`，再用 Xcode 27.1 以上開 `apps/starter/Starter.xcodeproj`，選一個模擬器執行。`node_modules` 不進 git，沒有先安裝，Xcode 會說找不到套件。

## 改畫面

順序在 `node_modules/@qijenchen/app-design-system/skills/ios-app/SKILL.md`，規則在根目錄的 `governance/overlay.md`。元件和規格從 `node_modules/@qijenchen/app-design-system/llms.txt` 找。

| 東西 | 在哪裡 |
|---|---|
| 一個流程：它的畫面，和有哪些畫面、怎麼走 | `Starter/*/`、`Starter/*/*.flow.json` |
| 每個流程都用的 | `Starter/` |
| 走一遍流程的測試，錄影用的也是它 | `StarterUITests/` |

有兩個檔要自己寫，也放在這個資料夾：

- `plan.md`：有哪些功能，每個畫面照 iOS 的哪裡。開始做之前先寫，格式在 `ios-app/plan-format.md`。
- `custom.json`：使用者要求跟 iOS 不同的地方。他要求了才寫，格式在 `ios-app/SKILL.md` 的第 5 步。

改完執行 `npm run ios:check`。

## 錄影，看流程和 Dev Mode

錄影要在有 Xcode 27.1 以上的 Mac 上，那台 Mac 不需要網路。程式放在別的電腦，或沒有 Mac，照 `ios-app/SKILL.md` 的「指令」。程式就在 Mac 上，從 repo 的根目錄執行：

```text
npm run ios:record       # 每一種裝置走一遍流程，錄下每個畫面。加 -- --changed 只錄改過的
npm run ios:convert      # 轉成 Storybook 看的格式
npm run ios:storybook    # 看流程、深色、最大字級和 Dev Mode
```

錄影在這個資料夾的 `build/recordings`，不進 git。還沒錄的流程，Storybook 先列出每個畫面用的元件。
