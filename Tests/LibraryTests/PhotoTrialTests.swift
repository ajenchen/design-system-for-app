@testable import AppDesignSystem
import os
import SwiftUI
import UIKit
import XCTest

/// Trial: how often a photo is asked for that failed and comes back, in iOS alone and in ours, another page and scrolling.
@MainActor
final class PhotoTrialTests: XCTestCase {
    private let url = URL(string: "https://photos.example/person.png")

    func testTrialPhotosThatComeBack() throws {
        for code in [URLError.Code.timedOut, .cancelled] {
            for (name, view) in [
                ("iOS", AnyView(AsyncImage(url: url) { Text($0.error == nil ? "there or coming" : "failed") })),
                ("Avatar", AnyView(Avatar(.url(url, name: "林怡君")))),
                ("Photo", AnyView(Photo("觀星營", url: url, aspectRatio: 1))),
            ] {
                let photo = view.frame(width: 100, height: 100).asksServer()
                let rows = ForEach(0..<60) { Text("\($0)").frame(height: 60) }
                try scroll(ScrollView { LazyVStack { photo; rows } }, "\(name) \(code.rawValue), a stack", code)
                try scroll(List { photo; rows }, "\(name) \(code.rawValue), a list", code)
            }
        }
    }

    private func scroll(_ page: some View, _ name: String, _ code: URLError.Code) throws {
        Server.fail(with: code)
        let shown = try Shown(page)
        defer { shown.close() }
        Shown.wait(1)
        let first = Server.asked
        let scroll = try XCTUnwrap(shown.all(UIScrollView.self).first, name), top = scroll.contentOffset
        scroll.setContentOffset(CGPoint(x: 0, y: 2_500), animated: false)
        Shown.wait(0.7)
        let away = Server.asked
        scroll.setContentOffset(top, animated: false)
        Shown.wait(1.2)
        print("WAYS photo back \(name): asked \(first), away \(away), back \(Server.asked)")
    }
}
