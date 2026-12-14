import MacStethoScreens
import MacStethoUI
import Testing

@MainActor @Test func everyMoodLooksDifferent() throws {
    let images = try Mood.allCases.map { try render(DoctorView(mood: $0, size: 220), name: "doctor-\($0)") }
    #expect(Set(images).count == Mood.allCases.count)
}
