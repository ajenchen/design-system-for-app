import CoreGraphics

/// What has a name on a screen, and where it stands.
struct Thing {
    let label: String
    let frame: CGRect

    /// As large, and as far from the sides.
    func isLike(_ other: CGRect) -> Bool {
        abs(frame.minX - other.minX) < 1 && abs(frame.width - other.width) < 1 && abs(frame.height - other.height) < 1
    }

    func isOn(_ screen: CGRect) -> Bool { screen.contains(CGPoint(x: frame.midX, y: frame.midY)) }

    /// Everything with a name in what `XCUIElementSnapshot.described` says.
    static func all(in node: [String: Any]) -> [Thing] {
        let inside = (node["children"] as? [[String: Any]] ?? []).flatMap(all)
        guard let label = node["label"] as? String, let place = node["frame"] as? [Double], place.count == 4 else { return inside }
        return [Thing(label: label, frame: CGRect(x: place[0], y: place[1], width: place[2], height: place[3]))] + inside
    }

    /// Something that stands elsewhere than in the picture of the screen, and how far it has to go back. Nil when everything
    /// stands there.
    ///
    /// What stands there several times, such as the mark of each row, does not count: nobody knows which of them has come from
    /// where. And one of them can have come where there was another, so what most things in a list say is right.
    static func moved(from picture: [Thing], to now: [Thing], on screen: CGRect) -> (thing: Thing, way: CGFloat)? {
        func only(_ thing: Thing, in all: [Thing]) -> Thing? {
            let same = all.filter { $0.label == thing.label && $0.isLike(thing.frame) }
            return Set(same.map(\.frame.minY)).count == 1 ? same.first : nil
        }
        let moved = now.filter { $0.isOn(screen) && only($0, in: now) != nil }.compactMap { thing in
            only(thing, in: picture).map { (thing: thing, way: $0.frame.minY - thing.frame.minY) }
        }.filter { abs($0.way) > 4 }
        func votes(_ way: CGFloat) -> Int { moved.filter { abs($0.way - way) < 1 }.count }
        return moved.max { votes($0.way) < votes($1.way) }
    }
}
