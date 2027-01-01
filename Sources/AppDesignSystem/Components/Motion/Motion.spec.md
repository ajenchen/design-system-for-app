# Motion

什麼會動、什麼時候震動。層級：**原生**。換頁、面板、選單、開關和玻璃按鈕由 iOS 動，不改也不重做。

## 什麼時候動

- 為了說明變化才動，不是為了好看。Motion：「Don’t add motion for the sake of adding motion」。
- 常常做的事不加。Motion：「generally avoid adding motion to UI interactions that occur frequently」。
- 動到一半也能按下一步。Motion：「don’t make people wait for an animation to complete before they can do anything」。

## 用哪一種

| 發生什麼事 | 寫法 | 依據 |
|---|---|---|
| 列加進來、拿掉、換順序，區塊打開 | `withAnimation { … }`；控制項改的值用 `$值.animation()`。快慢由 iOS 決定 | [withAnimation](https://developer.apple.com/documentation/swiftui/withanimation(_:_:))：沒寫就是 `.default`；[animation](https://developer.apple.com/documentation/swiftui/binding/animation(_:))「Specifies an animation to perform when the binding value changes」 |
| 一塊內容換成另一塊（載入好了） | 同上，會淡入淡出 | [Animating views and transitions](https://developer.apple.com/tutorials/swiftui/animating-views-and-transitions)「By default, views transition on- and offscreen by fading in and out」 |
| 同一個符號換樣子 | `.contentTransition(.symbolEffect(.replace))` | [SF Symbols](https://developer.apple.com/design/human-interface-guidelines/sf-symbols)「Replaces one symbol with another」 |
| 數字變了 | `.contentTransition(.numericText())` | [numericText](https://developer.apple.com/documentation/swiftui/contenttransition/numerictext(countsdown:))「intended to be used with Text views displaying numeric text」 |
| 浮在內容上的玻璃出現、消失 | `.glassEffectTransition(.materialize)`，放在 `GlassEffectContainer` 裡 | [materialize](https://developer.apple.com/documentation/swiftui/glasseffecttransition/materialize)「fade in content and animate in or out the glass material」 |
| 點照片打開大圖 | `.navigationTransition(.zoom(sourceID:in:))` | [zoom](https://developer.apple.com/documentation/swiftui/navigationtransition/zoom(sourceid:in:))「zooms the appearing view from a given source view」 |

## 震動

用 `.sensoryFeedback(_:trigger:)`，每一種只用在 Apple 寫的意思（[SensoryFeedback](https://developer.apple.com/documentation/swiftui/sensoryfeedback)）。Playing haptics：「Use system-provided haptic patterns according to their documented meanings」：

| 什麼時候 | 用 |
|---|---|
| 選到的值變了 | `.selection` |
| 一件事做完了 | `.success` |
| 有要注意的事 | `.warning` |
| 出錯了 | `.error` |
| 拖著的東西對齊了 | `.alignment` |
| 東西碰在一起 | `.impact` |

- 開關、滑桿、滾輪選單本來就會震，不再加。Playing haptics：「components like switches, sliders, and pickers automatically play haptic feedback」。
- 偶爾發生的才震。一直重複的，例如一箱一箱掃，先問使用者要不要震。Playing haptics：「Sometimes a haptic can feel just right when it happens occasionally, but become tiresome when it plays frequently」。

## 減少動態效果

iOS 的元件自己會換（Motion：「System components might also adjust their motion in response to factors like accessibility settings」）。自己寫的滑入和放大換成淡入，Accessibility：「Replacing transitions in x-, y-, and z-axes with fades to avoid motion」。

```swift
@Environment(\.accessibilityReduceMotion) private var reduceMotion
.transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
```

## 不是 iOS 給的

全部是 iOS 給的。

## 參考

- Apple：[Motion](https://developer.apple.com/design/human-interface-guidelines/motion)、[Playing haptics](https://developer.apple.com/design/human-interface-guidelines/playing-haptics)、[Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)
