# SignIn

請人登入的畫面。層級：**原生**。按鈕、欄位、自動填入都是系統的，第一個畫面是 `WelcomePage`。不做成一個元件：每個產品提供的登入方式不一樣。

## 什麼時候

| 情況 | 做法 | 依據 |
|---|---|---|
| 只是看看 | 不用登入 | Managing accounts：「let people enjoy your app or game without one」 |
| 要做的事一定要知道是誰：借器材、報名、留言 | 按下去才請他登入 | Managing accounts：「Delay sign-in for as long as possible」 |
| 再確認一次是本人：付款、看個人資料 | Face ID，不是重新登入 | Privacy：「use biometric identification like Face ID, Optic ID, or Touch ID」 |

## 選哪些方式

| 方式 | 怎麼做 | 依據 |
|---|---|---|
| Apple 帳號 | `SignInWithAppleButton(.signIn)`，在最上面 | Sign in with Apple：「Prominently display a Sign in with Apple button」；用了社群帳號登入時一定要另外給一種，App Review：「must also offer as an equivalent option another login service」 |
| 通行密鑰 | 沒有自己的按鈕：打開畫面時 iOS 問要不要用這台裝置上有的，點電子郵件那一格時再建議一次 | Supporting passkeys：「The sheet displays whatever credentials the device has for those types」；Supporting passkeys：「When the user taps the user name field, the system can suggest passkeys」 |
| 電子郵件加驗證碼 | 下面的兩個畫面 | 產品決定：沒有密碼的登入。Apple 只說不要只靠密碼，建議的是通行密鑰（上一列）。Privacy：「Avoid relying solely on passwords for authentication」 |

## 怎麼用

```swift
WelcomePage("登入後才能借器材", message: "…") {
    Button {} label: { email }   // 看不見，只給高度：放其他方式裡字最長的那一種
        .hidden()
        .overlay {
            SignInWithAppleButton(.signIn, onRequest: ask, onCompletion: finish)
                .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
                .clipShape(.capsule)
                .id(colorScheme)
        }
    NavigationLink(value: Step.email) { email }   // Label("使用電子郵件登入", systemImage: "envelope")
}
.task {   // 有通行密鑰或已經有的 Apple 帳號，就不用選
    try? await authorizationController.performRequests(requests, options: .preferImmediatelyAvailableCredentials)
}

TextField("電子郵件", text: $email).keyboardType(.emailAddress).textContentType(.username)
    .task { try? await authorizationController.performAutoFillAssistedRequest(passkey) }
TextField("6位數驗證碼", text: $code).keyboardType(.numberPad).textContentType(.oneTimeCode)
```

| 要決定的事 | 規則 | 依據 |
|---|---|---|
| 標題 | 說為什麼要登入：「登入後才能借器材」 | Managing accounts：「write a brief, friendly description of the reasons for the requirement and its benefits. Display this message in your sign-in view」 |
| Apple 按鈕 | 淺色用黑的、深色用白的 | Sign in with Apple：「don’t use it on black or dark backgrounds」 |
| 登入方式放在哪裡 | 緊接在說明下面，一種一行，左右跟標題對齊。離多遠見「從 iOS 拿的」 | 「設定」裡登入 Apple 帳號的那一頁；模擬器的畫面：`signin-account`；實測：signin-ways-width、signin-message-way、signin-way-way |
| 其他按鈕 | 寫「使用⋯登入」；`WelcomePage` 給它們 `.bordered` 和跟 Apple 的一樣大 | Managing accounts：「Always identify the authentication method you offer」 |
| 註冊和登入 | 不分開 | Sign in with Apple：「lets people use the Apple Account they already have to sign in or sign up」 |
| 多問的資料 | 只問這件事需要的 | Sign in with Apple：「it’s essential to minimize your requests for data as people set up an account」 |
| 送出的按鈕 | 標題列右邊，`role: .confirm`；還沒填好時停用 | Entering data：「make the button available only after people enter the data you require」 |
| 先不登入 | 面板左上角「關閉」 | Modality：「Always give people an obvious way to dismiss a modal view」 |
| 登入後 | 面板關掉，接著做本來要做的事 | Sign in with Apple：「don’t delay the experience by asking for information that isn’t required」 |

## 各種情況

| 情況 | 怎麼顯示 | 依據 |
|---|---|---|
| 正在傳送、正在登入 | 按鈕上轉圈，見 `Button.spec.md` | Buttons：「Configure a button to display an activity indicator when you need to provide feedback about an action that doesn’t instantly complete」 |
| 登入服務沒有回應 | `.alert`：說原因，也說可以先用別的方式 | Feedback：「Show people when a command can’t be carried out and help them understand why」 |
| 人自己取消 | 什麼都不顯示 | Alerts：「Avoid using an alert merely to provide information」 |
| 電子郵件寫錯、驗證碼不對 | 那一格下面用 `.fieldError`，見 `TextField.spec.md` | Writing：「Show errors right next to the field」 |
| 傳送了新的驗證碼 | 下面那一行換成「新的驗證碼已傳送到⋯」，上一個的數字和錯誤清掉 | Feedback：「When status feedback is available near the items it describes, people get important information without having to take action」 |

## 在 iOS 哪裡做同一件事

| 範例 | 這裡的人在做什麼 | iOS 裡做同一件事的地方 | 從那裡拿的 | 也找過 |
|---|---|---|---|---|
| `ways` | 選一種方式登入 | 「設定」裡登入 Apple 帳號的那一頁（`signin-account`） | 第一個畫面的標題、說明和左右；登入方式的寬；一種登入方式到下一種；說明到第一種登入方式 | — |

## 從 iOS 拿的

| 東西 | iOS 的來源 | 值 |
|---|---|---|
| 第一個畫面的標題、說明和左右 | 「設定」裡登入 Apple 帳號的那一頁；實測：signin-side、signin-title-height、signin-title-message | 跟歡迎畫面一樣，所以用同一個 `WelcomePage` |
| 登入方式的寬 | 同一頁；實測：signin-ways-width | 跟標題一樣寬 |
| 一種登入方式到下一種 | 同一頁；實測：signin-way-way | 17 |
| 說明到第一種登入方式 | 「行事曆的新功能」。那裡沒有：登入 Apple 帳號的那一頁中間還有一行連結；實測：signin-message-way | 26 |

## 不是 iOS 給的

| 項目 | 我們的 | iOS | 為什麼 | 依據 |
|---|---|---|---|---|
| Apple 按鈕的高度 | 跟其他方式裡字最長的那一顆一樣，字很大、折成幾行時也是 | 沒有：給多高就多高 | Apple 的不能比其他的小 | Apple 規範：[Sign in with Apple](https://developer.apple.com/design/human-interface-guidelines/sign-in-with-apple)「Make a Sign in with Apple button no smaller than other sign-in buttons」；實測：signin-apple-height；測試：testAppleButtonIsAsLargeAtTheLargestText |
| Apple 按鈕的圓角 | 跟下面的大按鈕一樣，兩端是半圓（`.clipShape(.capsule)`） | 有：小圓角 | 圓角要跟 app 的其他按鈕一樣，SwiftUI 的這顆不能設 | Apple 規範：[Sign in with Apple](https://developer.apple.com/design/human-interface-guidelines/sign-in-with-apple)「Adjust the corner radius to match the appearance of other buttons in your app」；實測：signin-apple-corner |
| 換成深色模式時 | 重新做一顆 Apple 按鈕（`.id(colorScheme)`） | 有：`SignInWithAppleButton`，但是停在原來的顏色 | 深色的面板上是一顆黑色的按鈕，看不見 | iOS 壞掉：iosfaults-apple-button |

## 參考

- Apple：[Managing accounts](https://developer.apple.com/design/human-interface-guidelines/managing-accounts)、[Privacy](https://developer.apple.com/design/human-interface-guidelines/privacy)、[Sign in with Apple](https://developer.apple.com/design/human-interface-guidelines/sign-in-with-apple)、[App Review](https://developer.apple.com/app-store/review/guidelines/)、[Supporting passkeys](https://developer.apple.com/documentation/authenticationservices/supporting-passkeys)、[Entering data](https://developer.apple.com/design/human-interface-guidelines/entering-data)、[Modality](https://developer.apple.com/design/human-interface-guidelines/modality)、[Buttons](https://developer.apple.com/design/human-interface-guidelines/buttons)、[Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback)、[Alerts](https://developer.apple.com/design/human-interface-guidelines/alerts)、[Writing](https://developer.apple.com/design/human-interface-guidelines/writing)、[AuthorizationController](https://developer.apple.com/documentation/authenticationservices/authorizationcontroller)
