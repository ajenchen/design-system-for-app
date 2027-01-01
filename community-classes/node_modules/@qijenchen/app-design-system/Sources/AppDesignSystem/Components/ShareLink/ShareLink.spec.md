# ShareLink

把一個連結、一張圖或一個檔案交給別的 app 或別人。層級：**原生**，直接用系統的 [`ShareLink`](https://developer.apple.com/documentation/swiftui/sharelink)。分享面板也是系統的。

## 怎麼用

```swift
.toolbar {
    ToolbarItem { ShareLink(item: workshop.link, message: Text("週五晚上一起去看星星？")) }
}

.contextMenu {
    ShareLink(item: item.link)
}

ShareLink(item: picture, preview: SharePreview("認識春天的星座", image: picture))
```

| 要決定的事 | 規則 | 依據 |
|---|---|---|
| 放哪裡 | 整頁的內容放標題列右邊；選了幾筆以後放下面的工具列；一列的內容放長按選單。離邊緣多遠由 `.toolbar`、`.contextMenu` 排 | Activity views：「People typically reveal a share sheet by choosing an Action button while viewing a page or document, or after they’ve selected an item.」；模擬器的畫面：`files-selected`、`files-hold` |
| 樣子 | 圖示和名稱都用系統給的，不換 | ShareLink：「The link typically uses a system-standard appearance; you only need to supply the content to share」；Activity views：「Avoid confusing people by providing an alternative way to do the same thing」 |
| 列印、拷貝、儲存照片 | 不另外做按鈕，分享面板裡都有 | Activity views：「Avoid creating duplicate versions of common actions that are already available in the activity view」 |
| 預覽 | 網址由系統自己抓標題和圖；圖片和檔案要給 `SharePreview` | ShareLink：「A preview isn’t required when sharing URLs or non-attributed strings」；SharePreview：「Use this type when sharing content that the system can’t preview automatically」 |
| 一頁有好幾個分享 | 名稱寫清楚分享什麼：「分享這張照片」 | VoiceOver：「you should provide more descriptive labels that convey your app’s functionality」 |

## 不是 iOS 給的

全部是 iOS 給的。

## 參考

- Apple：[Activity views](https://developer.apple.com/design/human-interface-guidelines/activity-views)、[ShareLink](https://developer.apple.com/documentation/swiftui/sharelink)、[SharePreview](https://developer.apple.com/documentation/swiftui/sharepreview)、[VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)
