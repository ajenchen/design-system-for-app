import SpecRecorderTesting
import XCTest

/// The words of ours are those that iOS itself uses for the same thing: each stands in a string table of iOS.
@MainActor
final class SystemWordTests: XCTestCase {
    func testWordsOfLoadMoreRow() throws {
        try check(["正在載入項目", "再試一次"], in: "LoadMoreRow", "loadmorerow-failed")
    }

    func testWordsOfLabeledContent() throws {
        try check(["未設定"], in: "LabeledContent", "labeledcontent-values")
    }

    func testWordsOfItemRow() throws { try check(["未讀", "重要性", "低", "中", "高"], in: "ItemRow", "itemrow-states") }

    func testWordsOfContentState() throws {
        try check(["沒有網際網路連線", "再試一次", "沒有結果"], in: "ContentState", "contentstate-failed")
    }

    /// What a smart list of Reminders offers for the date.
    func testWordsOfRelativeDatePicker() throws {
        try check([
            "關閉", "今天", "於日期", "早於日期", "晚於日期", "指定範圍", "相對範圍", "沒有日期", "未來", "過去",
        ], in: "RelativeDatePicker", "relativedatepicker-menu")
    }

    func testWordsOfDatePicker() throws {
        try check(["昨天", "今天", "明天"], in: "DatePicker", "datepicker-optional")
    }

    func testWordsOfComment() throws {
        try check(
            [
                "尚未送達", "再試一次", "傳送中", "已編輯", "隱藏編輯", "回覆", "傳送回覆", "取消編輯", "傳送編輯項目",
            ],
            in: "Comment", "comment-states"
        )
    }

    func testWordsOfChangeHistory() throws {
        try check(
            ["未設定", "要將所有交易記錄從%@改為%@嗎？", "將%@從「喜好項目」中移除"], in: "ChangeHistory", "changehistory-fields"
        )
    }

    func testWordsOfAttachment() throws {
        try check(["等待中⋯", "無法上傳", "取消下載"], in: "Attachment", "attachment-uploading")
    }

    func testWordsOfPhoto() throws {
        try check(["正在載入照片", "沒有照片", "無法載入照片", "再試一次"], in: "Photo", "photo-states")
    }

    func testWordsOfPhotosPicker() throws {
        try check(["無法取用相機", "你可以在「設定」中啟用相機取用權限。", "前往「設定」"], in: "PhotosPicker", "photospicker-menu")
    }

    /// The words in the specification of Writing, and how iOS writes 「⋯」 and 「 · 」.
    func testWordsOfWriting() throws {
        try check([
            "拷貝", "複製", "移除", "刪除", "還原", "此動作無法還原。", "再試一次", "無法載入", "搬移⋯", "登入", "登出",
            "過濾條件", "移除過濾條件", "排序方式", "回復預設值", "喜好項目", "加入喜好項目", "從喜好項目中移除",
            "標示為已完成", "標示為已讀", "傳送", "送出", "送出中", "無法傳送", "尚未送達",
            "捨棄所作更動", "確定要捨棄更動嗎？", "最近搜尋項目", "清除最近的搜尋項目", "混合", "前往「設定」",
            "沒有網際網路連線", "登入中⋯", "%1$@ · %2$@",
        ], in: "Writing", "writing-buttons")
    }

    func testWordsOfSelectionList() throws {
        try check(
            ["正在載入項目", "無法載入", "沒有項目", "建議"], in: "SelectionList", "selectionlist-several"
        )
    }

    func testWordsOfFilterEditor() throws {
        try check([
            "過濾條件", "任何", "是", "不是", "否", "包含", "不包含", "大於", "大於或等於", "小於", "小於或等於",
            "沒有重要性", "刪除",
        ], in: "FilterEditor", "filtereditor-conditions")
    }

    /// The symbols in the specification of Icon whose meaning is the name that iOS gives them. The page says what VoiceOver
    /// gets. The table with the names is not that: it has none for the arrow of 回覆, and a longer one for `list.bullet`.
    func testNamesOfSymbols() throws {
        try skipUnlessWanted("icon-more-actions", in: "Icon")
        let app = try ScreenRecorder("icon-names-test", scene: "Icon/more-actions").app
        for (symbol, name) in [
            // Our words beside this one are 分享、輸出: the names are those of iOS, and not the words of the row.
            ("square.and.arrow.up", "分享"),
            ("star", "喜好項目"), ("star.slash", "移除喜好項目"), ("bell", "通知"), ("bell.slash", "關閉通知"),
            ("arrowshape.turn.up.backward", "回覆"), ("person.crop.circle", "帳號"), ("link", "連結"),
            ("list.bullet", "列表"), ("envelope.open", "標示為已讀"),
        ] {
            let image = app.images.matching(NSPredicate(format: "identifier == %@", symbol)).firstMatch
            XCTAssertTrue(image.waitForExistence(timeout: 10), "\(symbol): \(app.debugDescription)")
            XCTAssertEqual(image.label, name, symbol)
        }
    }

    /// Prints where iOS has them, and what it says in English there.
    private func check(_ words: [String], in component: String, _ recording: String) throws {
        try skipUnlessWanted(recording, in: component)
        var places = Dictionary(uniqueKeysWithValues: words.map { ($0, [String]()) })
        var tables = 0
        for file in Self.tables {
            guard let data = try? Data(contentsOf: file, options: .mappedIfSafe) else { continue }
            tables += 1
            // A property list keeps Chinese as UTF-16. Reading only the ones that have the word is much faster.
            let found = words.filter { word in
                word.data(using: .utf16BigEndian).map { data.range(of: $0) != nil } ?? false
            }
            guard !found.isEmpty else { continue }
            let list = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
            // One table for all languages, or one for each in a folder of its own.
            let isOfAllLanguages = file.pathExtension == "loctable"
            let content = isOfAllLanguages ? list?["zh_TW"] as? [String: Any] : list
            let english = isOfAllLanguages ? list?["en"] as? [String: Any] : Self.english(beside: file)
            for (key, value) in content ?? [:] {
                guard let value = value as? String, found.contains(value) else { continue }
                let place = file.pathComponents.suffix(3).joined(separator: "/")
                places[value]?.append("\(place) \(key): \(english?[key] ?? "")")
            }
        }
        print("WORDS \(component): \(tables) tables")
        XCTAssertGreaterThan(tables, 100, "The string tables of iOS are there")
        for word in words {
            let there = places[word] ?? []
            print("WORD \(word): \(there.count)\n" + there.prefix(30).map { "    \($0)\n" }.joined())
            XCTAssertFalse(there.isEmpty, "iOS says \(word)")
        }
    }

    private static func english(beside file: URL) -> [String: Any]? {
        let folder = file.deletingLastPathComponent().deletingLastPathComponent()
        let table = folder.appending(path: "en.lproj").appending(path: file.lastPathComponent)
        return (try? Data(contentsOf: table)).flatMap {
            try? PropertyListSerialization.propertyList(from: $0, format: nil) as? [String: Any]
        }
    }

    /// Every string table of iOS. Where iOS is, the simulator says in different ways; what each of them has is printed.
    static let tables: [URL] = {
        let environment = ProcessInfo.processInfo.environment
        let library = Bundle(for: UIView.self).bundlePath.components(separatedBy: "/System/Library").first
        let roots = [environment["SIMULATOR_ROOT"], environment["IPHONE_SIMULATOR_ROOT"], library].compactMap { $0 }
        for root in roots {
            var tables: [URL] = []
            for folder in ["Applications", "System/Library"] {
                let place = URL(filePath: root).appending(path: folder).resolvingSymlinksInPath()
                var count = 0
                var errors: [String] = []
                let files = FileManager.default.enumerator(at: place, includingPropertiesForKeys: nil) { url, error in
                    errors.append("\(url.lastPathComponent): \(error.localizedDescription)")
                    return true
                }
                while let file = files?.nextObject() as? URL {
                    count += 1
                    let isTable = file.pathExtension == "strings"
                        && file.deletingLastPathComponent().lastPathComponent == "zh_TW.lproj"
                    if isTable || file.pathExtension == "loctable" { tables.append(file) }
                }
                let exists = FileManager.default.fileExists(atPath: place.path)
                print("IOS \(place.path): exists \(exists), \(count) files, \(errors.count) errors \(errors.prefix(3))")
            }
            print("IOS \(root): \(tables.count) tables")
            if !tables.isEmpty { return tables }
        }
        return []
    }()
}
