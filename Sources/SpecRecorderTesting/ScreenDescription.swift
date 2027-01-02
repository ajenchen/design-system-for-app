import XCTest

// How a recording says what is on the screen: one way for our screens and for those of Apple, so that the two can be
// compared.

public extension CGRect {
    /// Where it is and how large, as JSON has it. What is nowhere is infinitely far away, or almost: a thousand times that
    /// is, and JSON has no such number.
    var numbers: [Double] {
        [minX, minY, width, height].map { place in
            let rounded = (Double(place) * 1000).rounded() / 1000
            return rounded.isFinite ? rounded : 0
        }
    }
}

@MainActor
public extension XCUIElementSnapshot {
    /// What it is, where, and all that is in it.
    var described: [String: Any] {
        var result: [String: Any] = ["type": names[elementType] ?? "Other", "frame": frame.numbers]
        if !label.isEmpty { result["label"] = label }
        if !identifier.isEmpty { result["identifier"] = identifier }
        if let value = value as? String, !value.isEmpty { result["value"] = value }
        if isSelected { result["isSelected"] = true }
        if !isEnabled { result["isEnabled"] = false }
        // A keyboard has dozens of keys and none of them is a decision of ours.
        if elementType != .keyboard, !children.isEmpty { result["children"] = children.map { $0.described } }
        return result
    }
}

@MainActor private let names: [XCUIElement.ElementType: String] = [
    .application: "Application", .window: "Window", .sheet: "Sheet", .alert: "Alert", .button: "Button",
    .navigationBar: "NavigationBar", .tabBar: "TabBar", .toolbar: "Toolbar", .keyboard: "Keyboard",
    .staticText: "Text", .image: "Image", .cell: "Cell", .collectionView: "List", .table: "List",
    .scrollView: "ScrollView", .searchField: "SearchField", .textField: "TextField", .secureTextField: "SecureField",
    .textView: "TextEditor", .switch: "Toggle", .toggle: "Toggle", .slider: "Slider", .stepper: "Stepper",
    .datePicker: "DatePicker", .picker: "Picker", .pickerWheel: "Picker", .segmentedControl: "SegmentedControl",
    .menu: "Menu", .menuItem: "MenuItem", .popover: "Popover", .progressIndicator: "ProgressView",
    .activityIndicator: "ProgressView", .link: "Link", .pageIndicator: "PageControl",
]
