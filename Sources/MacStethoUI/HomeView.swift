import MacStethoScreens
import SwiftUI

/// The picture of the Mac, the doctor and what the doctor says.
struct HomeView: View {
    let home: HomeContent
    let chip: String?
    let notices: [String]
    let allowAccess: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            BodyMapView(parts: home.parts, chip: chip, allowAccess: allowAccess)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(alignment: .bottomLeading) {
                    if !notices.isEmpty { NoticeView(lines: notices) }
                }
            HStack(spacing: Theme.Space.xlarge) {
                DoctorView(mood: home.mood, size: 180)
                speech
            }
            .frame(height: 184)
        }
    }

    private var speech: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
            Text(home.speech.headline).type(.display, 17, 700)
            Text(home.speech.body).type(.body, 14)
        }
        .foregroundStyle(Theme.Palette.textOnLight)
        .padding(.horizontal, Theme.Space.xlarge)
        .padding(.vertical, Theme.Space.large)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.Palette.text, in: RoundedRectangle(cornerRadius: Theme.Radius.xlarge))
        .accessibilityElement(children: .combine)
    }
}
