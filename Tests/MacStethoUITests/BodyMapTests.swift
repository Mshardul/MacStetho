import MacStethoCore
import MacStethoScreens
import MacStethoUI
import Testing

private func parts(_ disk: PartState, access: Bool = false) -> [MapPart] {
    [Area.processor, .memory, .disk, .battery].map { area in
        area == .disk
            ? MapPart(area: area, state: disk, value: "98 GB free of 256", offersAccess: access)
            : MapPart(area: area, state: .notBuilt, value: "", offersAccess: false)
    }
}

@MainActor @Test func everyStateLooksDifferent() throws {
    let images = try PartState.allCases.map {
        try render(BodyMapView(parts: parts($0), chip: "Apple M1"), name: "map-\($0)")
    }
    #expect(Set(images).count == PartState.allCases.count)
}

@MainActor @Test func theAccessButtonIsDrawn() throws {
    let without = try render(BodyMapView(parts: parts(.couldNotCheck), chip: nil), name: "map-no-button")
    let with = try render(BodyMapView(parts: parts(.couldNotCheck, access: true), chip: nil), name: "map-button")
    #expect(without != with)
}
