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

- 同一個顏色不表示兩種意思。標籤和頭像用分類色，一類一個顏色，標籤寫狀態時也是；其他說好壞的字和符號用狀態色。主色整個 app 只有一個，所以會跟漲跌、錯誤、刪除的顏色撞到的 app，主色換一個，換成哪一個問使用者。
- 不能只靠顏色：字或符號也要跟著變，例如「借出中」變成「逾期」。`.warning` 的符號在白底上只有 1.5:1，跟系統的黃一樣，旁邊一定要有字。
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

- **產品換主色**：在 Xcode 改 app 的 [`AccentColor`](https://developer.apple.com/documentation/xcode/specifying-your-apps-color-scheme)，一共四個：淺色、深色，和它們各自的「增加對比」。元件會跟著換，所以 `ColorToken` 裡沒有主色。
- **品牌色先算過才用**，四個都算。[Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility) 的表：17點以下的字 4.5:1；18點以上，或粗體，不管多大，3:1。iOS 按鈕的字是17點，不是粗體。
  - 淺色的兩個：按鈕上的白字 4.5:1。當字寫在白卡片上是同一個數字。
  - 深色的兩個：當字寫在深色卡片上 4.5:1；按鈕上的白字 3:1，字要加粗。兩樣不能都到 4.5:1：白字要它深，卡片上的字要它淺。
  - 不到的，拿同一個色系裡到得了的給使用者選，原來的淡色只放在內容裡，例如插圖。他還是要用淡的，就只放在平常的兩個，「增加對比」的兩個用到得了的。
- **元件庫換顏色**：設計系統換版本後，在元件庫的 repo 跑 `npm run ios:colors`。`ColorToken+Generated.swift` 和 `AccentColor` 都由它寫，不手改。
- 深色和淺色都要做，不固定一種。只有讓人專心看影片、照片的 app 可以一直是深色（[Dark Mode](https://developer.apple.com/design/human-interface-guidelines/dark-mode)「it can make sense for an app that supports immersive media viewing to use a permanently dark appearance」）：先問使用者，再在 Info 寫 [`UIUserInterfaceStyle`](https://developer.apple.com/documentation/bundleresources/information-property-list/uiuserinterfacestyle)。
- 最外層不加 [`.tint(…)`](https://developer.apple.com/documentation/swiftui/view/tint(_:))：iOS 會連工具列的圖示和玻璃按鈕的字一起染色。

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 主色 | 設計系統的藍。每個 app 可以換 | 沒有。iOS 要每個 app 自己設 `AccentColor` | 新的 app 一開始就有主色 | 使用者：主色 |
| 錯誤、警告、成功、資訊的顏色 | 設計系統的，符號、字各一個 | 有：系統的紅、橙、綠、藍，各一個 | 系統的沒有給字用的，綠和橙當字在白底上只有 2.2:1（我們的是 4.1 和 2.6） | 使用者：狀態色 |
| 分類色 | 設計系統的 12 個，淡底配深字 | 有：系統的 12 個 | 系統的只有一種深淺，不能淡底配深字 | 使用者：分類色 |
| 狀態色和分類色在「增加對比」時 | 元件自己換成同一條色階上第一個到 4.5:1 的 | 沒有。系統色會自己變，自訂的要自己準備 | 平常不到 4.5:1 的，這時一定要到 | Apple 規範：[Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)「ensure it at least provides a higher contrast color scheme when the system setting Increase Contrast is turned on」；測試：testIncreasedContrastIsEnough |

## 無障礙

- 元件庫的藍是使用者選的（使用者：主色），按鈕上的白字：淺色 5.3:1；深色 3.6:1，iOS 的藍是 3.2:1。「增加對比」時淺色到 8:1；深色只剩 2.1:1，因為跟著 iOS 的藍變亮（它是 2.2:1，[Color](https://developer.apple.com/design/human-interface-guidelines/color) 的表），卡片上的字才更清楚。只有這個藍跟著 iOS，品牌色照上面算。
