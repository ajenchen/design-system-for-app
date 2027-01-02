@testable import AppDesignSystem
import SwiftUI
import UIKit
import XCTest

/// Trial: what iOS does with a page below something else, without a part of the library on it, and what it takes back there.
@MainActor
final class UndoTrialTests: XCTestCase {
    private final class Probe: UIView {
        var updates = 0
        var windowChanges = 0
        var tints = 0
        private var link: UIUpdateLink?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            windowChanges += 1
            link = window == nil ? nil : UIUpdateLink(view: self) { [weak self] _, _ in self?.updates += 1 }
        }

        override func tintColorDidChange() {
            super.tintColorDidChange()
            tints += 1
        }
    }

    private struct ProbeView: UIViewRepresentable {
        func makeUIView(context: Context) -> Probe { Probe() }
        func updateUIView(_ view: Probe, context: Context) {}
    }

    @MainActor @Observable
    final class Model {
        var text = ""
        var above: UndoTests.Above?
        var disappeared = 0
    }

    /// Nothing but iOS.
    private struct Page: View {
        @Bindable var model: Model

        var body: some View {
            NavigationStack {
                List {
                    TextField("名稱", text: $model.text)
                        .popover(isPresented: shows(.popover)) { Text("借用規則").presentationCompactAdaptation(.popover) }
                }
                .navigationTitle("喜好項目")
                .background { ProbeView() }
                .onDisappear { model.disappeared += 1 }
            }
            .sheet(isPresented: shows(.sheet)) { Text("借用規則") }
            .fullScreenCover(isPresented: shows(.fullScreen)) { Text("借用規則") }
            .background {
                Color.clear.sheet(isPresented: shows(.sheetBesideThePage)) {
                    Text("借用規則").presentationDetents([.medium]).presentationBackgroundInteraction(.enabled)
                }
            }
        }

        private func shows(_ above: UndoTests.Above) -> Binding<Bool> {
            Binding { model.above == above } set: { if !$0 { model.above = nil } }
        }
    }

    private func firstResponder(in view: UIView) -> UIView? {
        view.isFirstResponder ? view : view.subviews.lazy.compactMap { self.firstResponder(in: $0) }.first
    }

    private func presented(below page: UIViewController?) -> [UIViewController] {
        var found: [UIViewController] = [], above = page?.presentedViewController
        while let one = above {
            found.append(one)
            above = one.presentedViewController
        }
        return found
    }

    private func name(_ thing: Any?) -> String { thing.map { String(String(describing: type(of: $0)).prefix(60)) } ?? "none" }

    private func tell(_ when: String, _ shown: Shown, _ probe: Probe, _ model: Model) {
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
        let first = windows.lazy.compactMap { self.firstResponder(in: $0) }.first
        let root = shown.window.rootViewController?.view
        print("WAYS undo-ios \(when): page in the window \(probe.window != nil), its alpha \(root?.alpha ?? -1),",
              "hidden \(root?.isHidden == true), dimmed \(probe.tintAdjustmentMode == .dimmed),",
              "first responder \(name(first)), its undo manager can undo \(first?.undoManager?.canUndo == true),",
              "that of the window \(shown.window.undoManager?.canUndo == true), text \(model.text),",
              "updates \(probe.updates), window changes \(probe.windowChanges), tint changes \(probe.tints),",
              "disappeared \(model.disappeared)")
        for one in presented(below: probe.controllerAround) {
            print("WAYS undo-ios \(when):   above it \(name(one)), style \(one.modalPresentationStyle.rawValue),",
                  "\(name(one.presentationController)), sheet \(one.sheetPresentationController != nil),",
                  "goes \(one.isBeingDismissed), its next responder \(name(one.next))")
        }
    }

    /// Who would take something back, as iOS looks for it from the first responder on.
    private func sendUndo() -> Bool {
        UIApplication.shared.sendAction(Selector(("undo:")), to: nil, from: nil, for: nil)
    }

    func testWhatIOSDoesBelowSomethingElse() throws {
        for above in UndoTests.Above.allCases {
            for isWriting in [true, false] {
                let model = Model(), shown = try Shown(Page(model: model))
                defer { shown.close() }
                let probe = try XCTUnwrap(shown.all(Probe.self).first)
                let field = try XCTUnwrap(shown.all(UITextField.self).first)
                let what = "\(above)\(isWriting ? ", writing" : "")"
                if isWriting {
                    XCTAssertTrue(field.becomeFirstResponder())
                    Shown.wait(1)
                    field.insertText("投影機")
                    Shown.wait(0.5)
                }
                tell("\(what), before", shown, probe, model)
                let before = probe.updates
                Shown.wait(1)
                print("WAYS undo-ios \(what): \(probe.updates - before) updates in a second of rest")
                model.above = above
                for time in [0.05, 0.1, 0.3, 1.5] {
                    Shown.wait(time)
                    tell("\(what), \(time) later", shown, probe, model)
                }
                print("WAYS undo-ios \(what): undo is sent, somebody takes it \(sendUndo())")
                Shown.wait(0.5)
                tell("\(what), after undo", shown, probe, model)
                model.above = nil
                for time in [0.05, 0.3, 1.5] {
                    Shown.wait(time)
                    tell("\(what), closed, \(time) later", shown, probe, model)
                }
                print("WAYS undo-ios \(what): closed, undo is sent, somebody takes it \(sendUndo())")
                Shown.wait(0.5)
                tell("\(what), closed, after undo", shown, probe, model)
            }
        }
    }

    /// The same undo on the page itself, to see that it is the one that ⌘Z sends.
    func testUndoOfIOSOnThePage() throws {
        let model = Model(), shown = try Shown(Page(model: model))
        defer { shown.close() }
        let field = try XCTUnwrap(shown.all(UITextField.self).first)
        XCTAssertTrue(field.becomeFirstResponder())
        Shown.wait(1)
        field.insertText("投影機")
        Shown.wait(0.5)
        print("WAYS undo-ios on the page: text \(model.text), undo is sent, somebody takes it \(sendUndo())")
        Shown.wait(0.5)
        print("WAYS undo-ios on the page: text \(model.text)")
    }
}
