# Typography

哪一種文字用哪一級字。層級：**原生**，只用 iOS 的文字樣式。

## 用什麼

用 iOS 的文字樣式，不自己定字級、行高、字距（Typography：「Consider using the built-in text styles」「Using text styles with the system fonts also ensures support for Dynamic Type and larger accessibility type sizes」）。標題列、清單的列、分組的標題和說明已經有了；自己排的內容用：

| 用在 | 樣式 | 依據 |
|---|---|---|
| 段落 | `.body` | Typography：「the body text style uses values that support a comfortable reading experience over multiple lines of text」 |
| 內容裡的小標題 | `.headline` | Typography：「the headline style assigns a font size and weight that help distinguish a heading from surrounding content」 |
| 單獨一個大數字，和它的名稱 | `.title2` 粗體、`.callout` | Apple 的[圖表範例](https://developer.apple.com/documentation/charts/visualizing-your-app-s-data)，下載的程式裡 `LocationsDetails.swift` 的 `titleFont` 是 `.title2.bold()`、`preTitleFont` 是 `.callout` |

## 規則

- 要再分一層才加粗。Typography：「the bold trait adds weight to text, letting you create another level of hierarchy」。不用細體：「avoid Ultralight, Thin, and Light font weights」。
- 一頁有兩種語言時，每一段都說是哪一種；標題和按鈕跟著手機的語言，只寫一種。[Inclusion](https://developer.apple.com/design/human-interface-guidelines/inclusion)：「People expect to customize their device by choosing a language for text」。排版用 [`typesettingLanguage`](https://developer.apple.com/documentation/swiftui/view/typesettinglanguage(_:isenabled:))：「line height, line breaking and spacing will respect the script used for that language」；旁白用 [`accessibilitySpeechLanguage`](https://developer.apple.com/documentation/foundation/nsattributedstring/key/accessibilityspeechlanguage)：「the rules for the specified language govern how to pronounce that string」。
- 上下對齊的數字加 [`.monospacedDigit()`](https://developer.apple.com/documentation/swiftui/view/monospaceddigit())，每個數字一樣寬。

## 字放大的時候

- 換行，不縮小；別處看得到全文才截斷。置中的列截在哪裡、什麼時候選不截的，見 Layout「一列的排法」。Typography：「Avoid truncating text in scrollable regions unless people can open a separate view to read the rest of the content」。
- 並排的東西在最大的五種字級（輔助使用字級）改成上下排。Typography：「consider using a stacked layout where text appears above secondary items」。要互相比較的，比的那一項當小標題，每一個的值排在下面：「月費」下面一行「輕量方案：299元」，再一行「全家方案：599元」。[Layout](https://developer.apple.com/design/human-interface-guidelines/layout)：「Group related items to clearly express related information or functions.」
- 圖示用 SF Symbols，會一起放大。Typography：「When you use SF Symbols, you get icons that scale automatically with Dynamic Type size changes」。自己定的尺寸用 `@ScaledMetric`。

```swift
let layout = dynamicTypeSize.isAccessibilitySize
    ? AnyLayout(VStackLayout(alignment: .leading))
    : AnyLayout(HStackLayout())
```

## 不是 iOS 給的

全部是 iOS 給的。

## 無障礙

- 最大字級要整頁讀得完。Typography：「display as much useful text at the largest accessibility font size as you do at the largest standard font size」。
- 標題用 `navigationTitle` 和 `Section`，旁白才能逐個標題跳；自己排的小標題加 `.accessibilityAddTraits(.isHeader)`。[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)「use accurate section headings」。

## 參考

- Apple：[Typography](https://developer.apple.com/design/human-interface-guidelines/typography)
