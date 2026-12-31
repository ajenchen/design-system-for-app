import SwiftUI
import UIKit

/// The distance between two things in a row, where iOS has one and a stack of SwiftUI does not know it. Each name is
/// one pair and says nothing about any other two things. The numbers are those of a list cell and are read from iOS;
/// they do not grow with the text. Everywhere else write no number: `VStack`, `HStack`, `Grid` and `RowStack`
/// ask iOS. `npm run ios:not-native` compares the places that use them with the table in Layout.spec.md.
enum RowMetrics {
    /// From a picture or a symbol to the text beside it.
    static let pictureToText = UIListContentConfiguration.cell().imageToTextPadding
    /// From a title down to the smaller line below it.
    static let titleToNote = UIListContentConfiguration.cell().textToSecondaryTextVerticalPadding
    /// From a name to its value beside it.
    static let nameToValue = UIListContentConfiguration.cell().textToSecondaryTextHorizontalPadding
}
