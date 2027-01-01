# Color

用在哪裡用什麼顏色。層級：**原生**。背景、文字、分隔線、玻璃都用 iOS 的系統色。自己的只有三種：主色、狀態色、分類色，數值由程式從設計系統讀，不手抄。

## 系統的顏色

系統的顏色照它的名字用：Apple 的 [UI element colors](https://developer.apple.com/documentation/uikit/ui-element-colors) 說，名字就是用途。

| 用在 | 顏色 |
|---|---|
| 標題、名稱、內文 | `Color(.label)`，不指定就是它 |
| 名稱下面的說明 | `.secondary` |
| 名稱旁邊的值和時間、頁面上的說明 | `Color(.secondaryLabel)` |
| 輸入框的提示字 | `Color(.placeholderText)`，系統自己畫 |
| 清單和表單的背景 | `.systemGroupedBackground` 一套，`List`、`Form` 自己畫 |
| 其他畫面的背景 | `.systemBackground`，裡面的區塊 `.secondarySystemBackground` |
| 分隔線 | `Color(.separator)`，`List` 和 `Divider()` 自己畫 |
| 沒有分類色的標籤 | [`Color(.secondarySystemFill)`](https://developer.apple.com/documentation/uikit/uicolor/secondarysystemfill) |
| 沒有分類色的頭像 | [`Color(.tertiarySystemFill)`](https://developer.apple.com/documentation/uikit/uicolor/tertiarysystemfill) |

## 我們的顏色

2026-12-31 的原話：「主色是可以客製化成我們設計系統藍的」、「除了分類色和狀態色，其餘都應該盡可能跟iOS原生一樣」（使用者：主色、狀態色、分類色）。

| 用在 | 顏色 |
|---|---|
| 主要動作、選到的東西、文字按鈕 | 主色，來自 app 圖檔目錄裡的 `AccentColor`，系統自己套用；要自己指定時寫 `Color.accentColor` |
| 單獨一個狀態符號、進度條 | `ColorToken.error`、`.warning`、`.success`、`.info` |
| 有顏色的字，`LabeledContent` 的值不上色 | `ColorToken.errorText`、`.warningText`、`.successText`、`.infoText` |
| 分類（標籤、頭像） | `Hue`，淡底配深字。和網頁共用的檔案寫設計系統的名字，用 `Hue(rawValue:)` 讀 |

## 規則

Apple 的 [Color](https://developer.apple.com/design/human-interface-guidelines/color)：

- 同一個顏色不表示兩種意思。分類色只表示「哪一類」，好壞用狀態色。主色也算：它跟頁面上表示漲跌、錯誤或刪除的顏色一樣時，那一頁的按鈕和選到的東西不用它。
- 不能只靠顏色：旁邊一定有字或符號。`.warning` 的符號在白底上只有 1.5:1，跟系統的黃一樣，意思要靠旁邊的字。
- 不把系統色的數值抄出來，Apple 會調整；也不拿分隔線的顏色當文字用。
- 玻璃上的字和符號保持系統的單色，顏色只放在主要動作的底上。

刪除用 `role: .destructive`，[紅色由系統給](https://developer.apple.com/design/human-interface-guidelines/buttons)，不用 `ColorToken.error`。

## 怎麼用

```swift
Text(place.hours).foregroundStyle(Color(.secondaryLabel))
Image(systemName: "checkmark.circle").foregroundStyle(ColorToken.success)
Text("逾期兩天").foregroundStyle(ColorToken.errorText)
Tag("天文", hue: .indigo)
```

- **產品換主色**：在 Xcode 改 app 的 [`AccentColor`](https://developer.apple.com/documentation/xcode/specifying-your-apps-color-scheme)，深淺各一個，「增強對比」再各一個，元件會跟著換；所以 `ColorToken` 裡沒有主色。品牌色先算過才用，淺色和深色都算：17點以下的字和它的底要 4.5:1，18點以上或粗體 3:1（[Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility) 的表）。不到的，拿同一個色系深一點的給使用者選，淡的那個放在內容裡。「增強對比」時才到，只能是真的做不到時的最低要求；iOS 的藍底白字平常是 3.5:1，就是這樣。
- **元件庫換顏色**：設計系統換版本後，在元件庫的 repo 跑 `npm run ios:colors`。`ColorToken+Generated.swift` 和 `AccentColor` 都由它寫，不手改。
- 最外層不加 [`.tint(…)`](https://developer.apple.com/documentation/swiftui/view/tint(_:))：iOS 會連工具列的圖示和玻璃按鈕的字一起染色。

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 主色 | 設計系統的藍。每個 app 可以換 | 沒有。iOS 要每個 app 自己設 `AccentColor` | 新的 app 一開始就有主色 | 使用者：主色 |
| 錯誤、警告、成功、資訊的顏色 | 設計系統的，符號、字各一個 | 有：系統的紅、橙、綠、藍，各一個 | 系統的沒有給字用的，綠和橙當字在白底上只有 2.2:1（我們的是 4.1 和 2.6） | 使用者：狀態色 |
| 分類色 | 設計系統的 12 個，淡底配深字 | 有：系統的 12 個 | 系統的只有一種深淺，不能淡底配深字 | 使用者：分類色 |
| 狀態色和分類色在「增強對比」時 | 同一條色階上第一個到 4.5:1 的 | 沒有。系統色會自己變，自訂的要自己準備 | 平常不到 4.5:1 的，這時一定要到 | Apple 規範：[Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)「ensure it at least provides a higher contrast color scheme when the system setting Increase Contrast is turned on」；測試：testIncreasedContrastIsEnough |

## 無障礙

- 使用者開啟「增強對比」時，系統色自己會變。我們的由 `npm run ios:colors` 算好另一份：跟它真正放在一起的底或字比，不到 [4.5:1](https://developer.apple.com/design/human-interface-guidelines/accessibility) 的，換成同一條色階上第一個達到的。
  - 有幾個分類色的淡底配字平常不到 4.5:1，黃、萊姆、琥珀最低，開啟「增強對比」才到。
  - 主色跟系統的藍一樣，開啟「增強對比」時在深色模式變亮。按鈕上的白字因此從 3.6:1 變成 2.1:1；系統的藍是 2.2:1。

## 參考

- Apple：[Color](https://developer.apple.com/design/human-interface-guidelines/color)
