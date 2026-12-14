import SwiftUI

extension Path {
    /// A path written as in a drawing file, so the mockups' shapes can be used as they are.
    /// Knows M, L, H, V, C, S, Q, T, A and Z, absolute and relative.
    public init(svg: String) {
        var scanner = SVGScanner(svg)
        var builder = SVGBuilder()
        var command: Character?
        while true {
            if let next = scanner.command() {
                command = next
            } else if !scanner.hasMore {
                break
            }
            guard let active = command, builder.apply(active, &scanner) else { break }
            // Further pairs after a move are lines.
            if active == "M" { command = "L" }
            if active == "m" { command = "l" }
            if active == "Z" || active == "z" { command = nil }
        }
        self = builder.path
    }
}

/// Takes commands and numbers off the front of a path.
struct SVGScanner {
    private let characters: [Character]
    private var index = 0

    init(_ text: String) {
        characters = Array(text)
    }

    var hasMore: Bool {
        mutating get {
            skipSeparators()
            return index < characters.count
        }
    }

    private mutating func skipSeparators() {
        while index < characters.count, characters[index] == " " || characters[index] == "," { index += 1 }
    }

    mutating func command() -> Character? {
        guard hasMore, characters[index].isLetter else { return nil }
        defer { index += 1 }
        return characters[index]
    }

    mutating func number() -> CGFloat? {
        guard hasMore else { return nil }
        var text = ""
        if characters[index] == "-" || characters[index] == "+" { take(into: &text) }
        while index < characters.count, characters[index].isNumber { take(into: &text) }
        if index < characters.count, characters[index] == "." {
            take(into: &text)
            while index < characters.count, characters[index].isNumber { take(into: &text) }
        }
        return Double(text).map { CGFloat($0) }
    }

    /// The 0 or 1 of an arc, which may be written against the next number.
    mutating func flag() -> Bool? {
        guard hasMore, characters[index] == "0" || characters[index] == "1" else { return nil }
        defer { index += 1 }
        return characters[index] == "1"
    }

    mutating func point(from origin: CGPoint) -> CGPoint? {
        guard let across = number(), let down = number() else { return nil }
        return CGPoint(x: origin.x + across, y: origin.y + down)
    }

    private mutating func take(into text: inout String) {
        text.append(characters[index])
        index += 1
    }
}
