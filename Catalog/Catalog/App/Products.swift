import AppDesignSystem
import SwiftUI

/// The products made with the library. The name is what the UI tests ask for. A second name can start the same product
/// in another state, such as `team-work/offline`.
@MainActor
enum Products {
    static let all: [(name: String, title: String)] = [
        ("equipment-loan", "器材借用"),
        ("team-work", "團隊工作"),
    ]

    static func view(_ name: String) -> AnyView? {
        switch name {
        case "equipment-loan": AnyView(EquipmentLoanApp())
        case "team-work", "team-work/list": AnyView(WorkApp())
        case "team-work/detail": AnyView(WorkApp(selection: "MEM-128"))
        case "team-work/older-fails": AnyView(WorkApp(store: WorkStore(olderFails: 1)))
        case "team-work/rate": AnyView(WorkApp(selection: "MEM-121"))
        case "team-work/read-only": AnyView(WorkApp(store: WorkStore(canEdit: false), selection: "MEM-128"))
        case "team-work/loading": AnyView(WorkApp(store: WorkStore([], loading: .loading)))
        case "team-work/empty": AnyView(WorkApp(store: WorkStore([], hasOlder: false)))
        case "team-work/failed": AnyView(WorkApp(store: WorkStore([], loading: .failed)))
        case "team-work/offline": AnyView(WorkApp(store: WorkStore(loading: .offline)))
        case "team-work/forbidden": AnyView(WorkApp(project: WorkData.project("DAT")))
        case "team-work/closed": AnyView(WorkClosed())
        case "team-work/item-forbidden": item("MEM-128", problem: .forbidden)
        case "team-work/item-failed": item("MEM-128", problem: .failed)
        case "team-work/item-missing": item("MEM-404")
        // Nobody has said or changed anything yet.
        case "team-work/item-new": item("MEM-127")
        case let name where name.hasPrefix("trial/"): trial(name)
        default: nil
        }
    }

    /// An item that people come to with a link, and that is not there.
    private static func item(_ id: WorkItem.ID, problem: WorkDetail.Problem? = nil) -> AnyView {
        AnyView(NavigationStack { WorkDetail(id: id, problem: problem) }.workStore(WorkStore()))
    }

    /// `trial/old/…` is the same page with the library as it was.
    private static func trial(_ whole: String) -> AnyView? {
        TrialLog.isOld = whole.hasPrefix("trial/old/")
        let name = whole.replacingOccurrences(of: "trial/old/", with: "trial/")
        let page: AnyView? = switch name {
        case "trial/app": AnyView(WorkApp(selection: "MEM-128"))
        case "trial/app-low": AnyView(WorkApp(selection: "MEM-121"))
        case "trial/read-only": AnyView(WorkApp(store: WorkStore(canEdit: false), selection: "MEM-128"))
        case "trial/edit": AnyView(TrialEdit())
        case "trial/reports": AnyView(CatalogScene("List/reports"))
        case let name where name.hasPrefix("trial/marks-"): AnyView(TrialMarks(style: String(name.dropFirst(12))))
        case let name where name.hasPrefix("trial/split"):
            AnyView(TrialSplit(Set(name.split(separator: "-").dropFirst().map(String.init))))
        case let name where name.hasPrefix("trial/bar-"): AnyView(TrialBar(bar: String(name.dropFirst(10))))
        default: nil
        }
        return page.map { page in AnyView(page.task { await TrialProbe.watch() }) }
    }
}
