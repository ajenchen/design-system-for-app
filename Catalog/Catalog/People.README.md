# 人像

`Assets.xcassets/People` 裡的人像，只給這個範例 app 用。npm 套件和 Storybook 裡沒有這些檔案，只有錄到的畫面上看得到。名字都是編的，跟照片裡的人無關。

每一張從哪裡來、誰拍的、什麼授權，寫在 [THIRD_PARTY_NOTICES.md](../../THIRD_PARTY_NOTICES.md)。誰是哪一張，只寫在 `App/SampleData.swift` 的 `faces`。

加新的人：

- 一位成人、臉在中間、放得進圓形、沒有文字和標誌，而且沒有別人用過。
- 攝影者自己放照片的那一頁打得開，是同一張，寫著可以怎麼用。只有轉貼的網站說可以，不算。
- 在 `THIRD_PARTY_NOTICES.md` 加一列。少了它，或換了一張圖沒有改，`npm run ios:convert` 會失敗。
