import AppDesignSystem
import SwiftUI

// Only a trial. Each page asks iOS one question, and TrialTests writes down the answer.

/// Is a field still one in a row that begins at the top, and who keeps the keyboard when the text gets larger?
struct TrialRows: View {
    @State private var words: [String: String] = [:]
    @State private var old: Int?
    @State private var new: Int?
    @State private var isLargest = false

    private func text(_ name: String) -> Binding<String> {
        Binding { words[name] ?? "" } set: { words[name] = $0 }
    }

    var body: some View {
        Form {
            Section {
                LabeledContent("手寫") { TextField("手寫", text: text("手寫")) }
                LabeledContent("密碼") { SecureField("密碼", text: text("密碼")) }
            }
            .rows(.fromTop)
            Section {
                LabeledContent("系統") { TextField("系統", text: text("系統")) }
                OldNumberRow(title: "舊的", value: $old)
                NumberFieldRow("新的", value: $new)
            }
        }
        .toolbar { Button("換字級") { isLargest.toggle() } }
        .dynamicTypeSize(isLargest ? .accessibility5 : .large)
    }
}

/// As `NumberFieldRow` was.
private struct OldNumberRow: View {
    let title: String
    @Binding var value: Int?
    @Environment(\.dynamicTypeSize.isAccessibilitySize) private var isStacked

    private struct NameAbove: LabeledContentStyle {
        func makeBody(configuration: Configuration) -> some View {
            VStack(alignment: .leading) {
                configuration.label
                configuration.content
            }
        }
    }

    var body: some View {
        let row = LabeledContent(title) { TextField(title, value: $value, format: .number) }
        if isStacked { row.labeledContentStyle(NameAbove()) } else { row }
    }
}

/// Can a menu have both grounds of a filter and stay the same menu? The first has one style and two tints, the second
/// waits with the other style until it is closed.
struct TrialMenus: View {
    @State private var chosen: [String: Set<String>] = [:]
    @State private var isOn = false
    @State private var events: [String] = []
    @State private var waits = false

    private func toggles(_ menu: String) -> some View {
        ForEach(["天文", "木工"], id: \.self) { one in
            Toggle("\(menu)\(one)", isOn: Binding { chosen[menu]?.contains(one) == true } set: { isOn in
                if isOn { chosen[menu, default: []].insert(one) } else { chosen[menu]?.remove(one) }
            })
        }
        .menuActionDismissBehavior(.disabled)
    }

    private func value(_ menu: String) -> String? {
        guard let count = chosen[menu]?.count, count > 0 else { return nil }
        return "\(menu)\(count)個"
    }

    var body: some View {
        Form {
            ForEach([false, true], id: \.self) { isDisabled in
                HStack {
                    ForEach([false, true], id: \.self) { isOn in
                        Button {} label: { TrialWords(isOn: isOn, text: isOn ? "開舊" : "關舊") }
                            .modifier(OldGround(isOn: isOn))
                        Button {} label: { TrialWords(isOn: isOn, text: isOn ? "開新" : "關新") }
                            .modifier(TintedGround(isOn: isOn))
                    }
                }
                .disabled(isDisabled)
            }
            Text(events.joined(separator: "，")).accessibilityIdentifier("events")
        }
        .filterBar {
            FilterMenu("元件", value: value("元件")) { toggles("元件") }
            Menu { toggles("甲") } label: { TrialWords(isOn: value("甲") != nil, text: value("甲") ?? "甲") }
                .modifier(TintedGround(isOn: value("甲") != nil))
                .accessibilityLabel("甲")
            Menu {
                toggles("乙")
                    .onAppear {
                        waits = value("乙") != nil
                        events.append("開")
                    }
                    .onDisappear { events.append("關") }
            } label: {
                TrialWords(isOn: value("乙") != nil, text: value("乙") ?? "乙")
            }
            .modifier(OldGround(isOn: waits))
            .accessibilityLabel("乙")
            Toggle("丙", isOn: $isOn)
        }
    }
}

private struct TrialWords: View {
    let isOn: Bool
    let text: String
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        if !isOn, isEnabled { Text(text).foregroundStyle(Color.primary) } else { Text(text) }
    }
}

/// As `FilterBar` is.
private struct OldGround: ViewModifier {
    let isOn: Bool
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        if isOn {
            content.buttonStyle(.borderedProminent)
        } else {
            content.buttonStyle(.bordered).tint(scheme == .dark ? nil : Color.secondary)
        }
    }
}

private struct TintedGround: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        content.buttonStyle(.borderedProminent).tint(isOn ? nil : Color(.secondarySystemFill))
    }
}

/// Whose time zone does iOS take: that of `calendar` or `timeZone`?
struct TrialZones: View {
    @State private var date = SampleData.today
    private let zones = ["日曆": ("America/New_York", nil), "時區": (nil, "America/New_York"), "都有": ("America/New_York", "Asia/Tokyo")]
        as [String: (String?, String?)]

    private func calendar(_ name: String) -> Calendar {
        var calendar = Calendar.current
        if let zone = zones[name]?.0.flatMap(TimeZone.init(identifier:)) { calendar.timeZone = zone }
        return calendar
    }

    var body: some View {
        Form {
            ForEach(["都沒有", "日曆", "時區", "都有"], id: \.self) { name in
                Section(name) {
                    DatePicker(name, selection: $date)
                    Text(date, style: .time).accessibilityIdentifier("\(name) style")
                    Text(date, format: .dateTime.day().hour().minute()).accessibilityIdentifier("\(name) format")
                    AttachmentRow("\(name).pdf", date: date)
                }
                .environment(\.calendar, calendar(name))
                .environment(\.timeZone, zones[name]?.1.flatMap(TimeZone.init(identifier:)) ?? .current)
            }
        }
    }
}

/// Photos that somebody scrolls away from before they are there.
struct TrialPhotos: View {
    let isList: Bool

    private func row(_ number: Int) -> some View {
        HStack {
            Photo("我們\(number)", url: URL(string: "https://slow.example.com/\(number).png"), aspectRatio: 1)
                .frame(width: 64)
            AsyncImage(url: URL(string: "https://slow.example.com/alone\(number).png")) { phase in
                let code = (phase.error as? URLError).map { "\($0.code.rawValue)" } ?? "\(type(of: phase.error))"
                Text(verbatim: "系統\(number) \(phase.image != nil ? "來了" : phase.error != nil ? "沒有 \(code)" : "等")")
            }
        }
    }

    var body: some View {
        Group {
            if isList {
                List(0..<60, id: \.self) { row($0) }
            } else {
                ScrollView { LazyVStack { ForEach(0..<60, id: \.self) { row($0) } } }
            }
        }
        .loadingSlowly()
    }
}

private extension View {
    @ViewBuilder
    func loadingSlowly() -> some View {
        if #available(iOS 27, *) { asyncImageURLSession(SlowServer.session) } else { self }
    }
}

/// Answers after six seconds.
private final class SlowServer: URLProtocol {
    private static let picture = "iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAFElEQVR4nGM02HCcARtgwio6aCUATaoBt2A1TncAAAAASUVORK5CYII="
    static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SlowServer.self]
        return URLSession(configuration: configuration)
    }()

    override class func canInit(with request: URLRequest) -> Bool { request.url?.scheme == "https" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() { perform(#selector(reply), with: nil, afterDelay: 6) }
    override func stopLoading() { NSObject.cancelPreviousPerformRequests(withTarget: self) }

    @objc private func reply() {
        guard
            let url = request.url, let picture = Data(base64Encoded: Self.picture),
            let answer = HTTPURLResponse(
                url: url, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "image/png"]
            )
        else { return }
        client?.urlProtocol(self, didReceive: answer, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: picture)
        client?.urlProtocolDidFinishLoading(self)
    }
}

/// Is what reads `today` drawn again after midnight? The second one reads the same clock in its body.
struct TrialMidnight: View {
    private struct FromEnvironment: View {
        @Environment(\.today) private var today
        var body: some View {
            Text(today.formatted(date: .omitted, time: .standard)).accessibilityIdentifier("environment")
        }
    }

    private struct InBody: View {
        var body: some View {
            Text(TrialClock.shared.now.formatted(date: .omitted, time: .standard)).accessibilityIdentifier("body")
        }
    }

    var body: some View {
        Form {
            // Without the day of the examples.
            FromEnvironment().environment(\.self, EnvironmentValues())
            InBody()
            Button("午夜") {
                NotificationCenter.default.post(name: UIApplication.significantTimeChangeNotification, object: nil)
            }
        }
    }
}

/// As in `Today.swift`.
private final class TrialClock: Observable, Sendable {
    static let shared = TrialClock()

    private let registrar = ObservationRegistrar()

    var now: Date {
        registrar.access(self, keyPath: \.now)
        return .now
    }

    private init() {
        NotificationCenter.default.addObserver(
            forName: UIApplication.significantTimeChangeNotification, object: nil, queue: .main
        ) { _ in
            self.registrar.withMutation(of: self, keyPath: \.now) {}
        }
    }
}

/// What does a field do that is emptied while the letters in it are no character yet?
struct TrialZhuyin: View {
    /// Only what iOS has. The second one ends the writing before it sends.
    private let ways = ["甲", "乙"]
    @State private var texts: [String: String] = [:]
    @State private var draft = ""
    @State private var log: [String] = []

    var body: some View {
        Form {
            ForEach(ways, id: \.self) { way in
                HStack {
                    TextField(way, text: Binding { texts[way] ?? "" } set: {
                        log.append("\(way)寫「\($0)」")
                        texts[way] = $0
                    }, axis: .vertical)
                    Button("送出\(way)") {
                        if way == "乙" {
                            UIApplication.shared.sendAction(#selector(UIResponder.trialEndsWriting), to: nil, from: nil, for: nil)
                        }
                        log.append("\(way)送「\(texts[way] ?? "")」")
                        texts[way] = ""
                    }
                    .buttonStyle(.bordered)
                }
            }
            Text(log.joined(separator: "，")).accessibilityIdentifier("log")
        }
        .safeAreaBar(edge: .bottom) {
            CommentComposer(text: Binding { draft } set: {
                log.append("元件寫「\($0)」")
                draft = $0
            }) {
                log.append("元件送「\(draft)」")
                draft = ""
            }
        }
    }
}

private extension UIResponder {
    @objc func trialEndsWriting() { (self as? any UITextInput)?.unmarkText() }
}
