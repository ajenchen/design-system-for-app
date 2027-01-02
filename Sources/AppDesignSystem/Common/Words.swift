import Foundation

/// A word that a component brings along. What several components say has its home in `Common.xcstrings`; the rest is in
/// the file with the name of the component: `word("未讀", in: "ItemRow")`.
func word(_ key: String.LocalizationValue, in table: String = "Common") -> String {
    String(localized: key, table: table, bundle: .module)
}
