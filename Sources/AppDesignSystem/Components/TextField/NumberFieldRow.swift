import SpecRecorder
import SwiftUI

/// A named field for a number, with its unit behind it. A number outside of the limits stays as it was typed, and the
/// row says what is possible. Rules: TextField.spec.md.
public struct NumberFieldRow: View {
    private enum Value {
        case whole(Binding<Int?>)
        case fraction(Binding<Decimal?>)
    }

    private let title: String
    private let value: Value
    private let limits: ClosedRange<Decimal>?
    private let unit: String?
    private let prompt: String?

    @FocusState private var isFocused: Bool
    @Environment(\.dynamicTypeSize.isAccessibilitySize) private var isStacked
    @Environment(\.locale) private var locale
    @Environment(\.hasFieldError) private var hasFieldError

    /// For whole numbers.
    /// - Parameters:
    ///   - limits: What is possible. Too much is said at once, too little when the person leaves the field. Only with
    ///     limits that begin below zero do the keys have a minus.
    ///   - unit: Stands behind the number as it is written here: 「人」, or 「 GB」 with its space.
    ///   - prompt: Shown while there is no number: 「必填」, 「選填」.
    public init(
        _ title: LocalizedStringResource,
        value: Binding<Int?>,
        in limits: ClosedRange<Int>? = nil,
        unit: LocalizedStringResource? = nil,
        prompt: LocalizedStringResource? = nil
    ) {
        self.init(
            String(localized: title), value: value, in: limits, unit: unit.map { String(localized: $0) },
            prompt: prompt.map { String(localized: $0) }
        )
    }

    @_disfavoredOverload
    public init(
        _ title: String,
        value: Binding<Int?>,
        in limits: ClosedRange<Int>? = nil,
        unit: String? = nil,
        prompt: String? = nil
    ) {
        self.title = title
        self.value = .whole(value)
        self.limits = limits.map { Decimal($0.lowerBound)...Decimal($0.upperBound) }
        self.unit = unit
        self.prompt = prompt
    }

    /// For numbers with decimals, such as a weight.
    public init(
        _ title: LocalizedStringResource,
        value: Binding<Decimal?>,
        in limits: ClosedRange<Decimal>? = nil,
        unit: LocalizedStringResource? = nil,
        prompt: LocalizedStringResource? = nil
    ) {
        self.init(
            String(localized: title), value: value, in: limits, unit: unit.map { String(localized: $0) },
            prompt: prompt.map { String(localized: $0) }
        )
    }

    @_disfavoredOverload
    public init(
        _ title: String,
        value: Binding<Decimal?>,
        in limits: ClosedRange<Decimal>? = nil,
        unit: String? = nil,
        prompt: String? = nil
    ) {
        self.title = title
        self.value = .fraction(value)
        self.limits = limits
        self.unit = unit
        self.prompt = prompt
    }

    public var body: some View {
        row
            .spec("NumberFieldRow", label: title, tokens: [.font(.body)], usage: usage)
            .fieldError(hasFieldError ? nil : problem)
    }

    /// At the largest text iOS puts the name above the field, `textfield-ios`, but not in the label of a `Stepper`: there
    /// the first digit of the number was gone. So this does it everywhere: `testWholeNumberIsSeenAtTheLargestText`.
    private var row: some View {
        LabeledContent(title) {
            // Above the field the name is no longer in the `LabeledContent` that gives it to the field.
            field.focused($isFocused).accessibilityLabel(Text(title), isEnabled: isStacked)
        }
        .labeledContentStyle(NumberFieldStyle(nameAbove: isStacked ? title : nil))
    }

    @ViewBuilder
    private var field: some View {
        let prompt = prompt.map { Text($0) }
        let canBeNegative = (limits?.lowerBound ?? 0) < 0
        switch value {
        case .whole(let value):
            let format = NumberWithUnit(number: IntegerFormatStyle<Int>(), unit: unit)
            TextField(title, value: value, format: format, prompt: prompt)
                .numberKeys(.numberPad, canBeNegative: canBeNegative)
        case .fraction(let value):
            let format = NumberWithUnit(number: Decimal.FormatStyle(), unit: unit)
            TextField(title, value: value, format: format, prompt: prompt)
                .numberKeys(.decimalPad, canBeNegative: canBeNegative)
        }
    }

    private var amount: Decimal? {
        switch value {
        case .whole(let value): value.wrappedValue.map { Decimal($0) }
        case .fraction(let value): value.wrappedValue
        }
    }

    private var problem: String? {
        guard let amount, let limits else { return nil }
        if amount > limits.upperBound { return word("最多\(text(limits.upperBound))。", in: "TextField") }
        // The first digit of 12 is not yet too little.
        if amount < limits.lowerBound, !isFocused {
            return word("至少要\(text(limits.lowerBound))。", in: "TextField")
        }
        return nil
    }

    private func text(_ limit: Decimal) -> String {
        NumberWithUnit(number: Decimal.FormatStyle(locale: locale), unit: unit).format(limit)
    }

    private var usage: String {
        let limits = limits.map { ", in: \($0.lowerBound)...\($0.upperBound)" } ?? ""
        return "NumberFieldRow(\"\(title)\", value: $value\(limits)\(unit.map { ", unit: \"\($0)\"" } ?? ""))"
    }
}

/// Still a `LabeledContent`, so that VoiceOver says the name once: for the field, and for the buttons of a `Stepper`.
/// Only the name goes to another place. The field stays the same view and keeps its keyboard.
private struct NumberFieldStyle: LabeledContentStyle {
    let nameAbove: String?

    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: RowMetrics.titleToNote) {
            if let nameAbove {
                // The field says it. Only hidden, a `Stepper` still says it in front of the field. Only without words,
                // VoiceOver stops at it everywhere else and says nothing.
                Text(nameAbove).accessibilityLabel(Text(verbatim: "")).accessibilityHidden(true)
            }
            LabeledContent {
                configuration.content
            } label: {
                if nameAbove == nil { configuration.label }
            }
            // As in `TextFieldRow`.
            .labeledContentStyle(.automatic)
        }
    }
}

extension View {
    /// The number keys of iOS have no minus. Those for numbers and punctuation have one.
    func numberKeys(_ keys: UIKeyboardType, canBeNegative: Bool) -> some View {
        keyboardType(canBeNegative ? .numbersAndPunctuation : keys)
    }
}

/// Writes the unit behind the number, as `.percent` does with its sign.
struct NumberWithUnit<Number: ParseableFormatStyle>: ParseableFormatStyle where Number.FormatOutput == String {
    struct Strategy: ParseStrategy {
        let number: Number.Strategy
        let unit: String?

        /// Somebody may have deleted the unit, or typed behind it.
        func parse(_ text: String) throws -> Number.FormatInput {
            try number.parse(unit.map { text.replacing($0, with: "") } ?? text)
        }
    }

    let number: Number
    let unit: String?

    var parseStrategy: Strategy { Strategy(number: number.parseStrategy, unit: unit) }

    func format(_ value: Number.FormatInput) -> String {
        number.format(value) + (unit ?? "")
    }

    func locale(_ locale: Locale) -> Self { Self(number: number.locale(locale), unit: unit) }
}
