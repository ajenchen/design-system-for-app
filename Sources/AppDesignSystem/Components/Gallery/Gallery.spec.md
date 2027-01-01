# Gallery

一頁裡的好幾張圖片，點一張來看。層級：**原生**：`LazyVGrid` 裡放 `Photo`，用系統的[快速查看](https://developer.apple.com/documentation/swiftui/view/quicklookpreview(_:in:))打開。沒有自己的元件。

## 怎麼用

```swift
LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 5 / 3)], spacing: 5 / 3) {
    ForEach(photos) { photo in
        Button { shown = photo.file } label: {
            Photo(photo.description, url: photo.file, aspectRatio: 1, isRounded: false).photoInButton()
        }
    }
}
.quickLookPreview($shown, in: photos.map(\.file))
```

- 快速查看[只收裝置裡的檔案](https://developer.apple.com/documentation/quicklook/qlpreviewitem/previewitemurl)。網路上的照片先用 `URLSession` 的 `download(from:)` 存成檔案，存好的那幾張才放進 `in:`。
- 檔名會變成[畫面上的標題](https://developer.apple.com/documentation/quicklook/qlpreviewitem/previewitemtitle)，所以用看得懂的名字存檔。

## 規則

- 照片是一樣大的正方形，直角，靠到螢幕邊，用[一般的格子](https://developer.apple.com/design/human-interface-guidelines/collections)。寬的畫面自己多排幾張。
- 放大、左右滑、分享、往下滑關閉都由[快速查看](https://developer.apple.com/documentation/quicklook)決定，不另外做看圖的畫面。
- 照片很多時不用[頁數的點](https://developer.apple.com/design/human-interface-guidelines/page-controls)：超過十個很難數，Apple 建議改用格子。

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `grid` | 看一件東西的全部照片 | 「照片」的圖庫（`photos-library`） | 格子 | 系統的 `photosPicker`（選照片，不是看照片） |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| 格子 | iPhone 一排三張，每張寬132.9，相隔1.67 | 有：`LazyVGrid` 要自己說多寬，預設相隔 8 | 使用者認得這是照片 | 從 iOS 推導：「照片」的圖庫，一排三張、直角、靠到螢幕邊，上下左右都相隔5個像素，就是1.67（`photos-library`）；最小寬120，375到440寬的 iPhone 都剛好是三張，左邊寫的是402寬的；實測：gallery-photo-width、gallery-photo-gap；位置：跟「照片」的圖庫一樣，從左上開始，左右都靠到螢幕邊（`photos-library`） |

## 無障礙

- 每張都要[有說明](https://developer.apple.com/design/human-interface-guidelines/voiceover)：它是按鈕的名稱。

## 參考

- Apple：[Collections](https://developer.apple.com/design/human-interface-guidelines/collections)、[Quick Look](https://developer.apple.com/documentation/quicklook)、[Page controls](https://developer.apple.com/design/human-interface-guidelines/page-controls)
