import SwiftUI

/// What this version checks, over a darkened window.
struct CheckListDialog: View {
    let close: () -> Void

    var body: some View {
        ZStack {
            Theme.Palette.scrim
                .contentShape(Rectangle())
                .onTapGesture(perform: close)
            dialog
        }
    }

    private var dialog: some View {
        VStack(alignment: .leading, spacing: Theme.Space.medium) {
            HStack(spacing: Theme.Space.large) {
                DoctorView(mood: .content, size: 76)
                Text("What gets checked").type(.display, 21, 700).foregroundStyle(Theme.Palette.textBright)
            }
            Text("This version checks three things: free space on the startup disk, processor use and memory.")
                .type(.body, 14)
                .foregroundStyle(Theme.Palette.textMute)
            Button("Close", action: close)
                .buttonStyle(StethoButtonStyle())
                .keyboardShortcut(.cancelAction)
                .padding(.top, Theme.Space.medium)
        }
        .padding(Theme.Space.xlarge)
        .frame(width: 500, alignment: .leading)
        .background(Theme.Palette.surfaceRaised, in: RoundedRectangle(cornerRadius: Theme.Radius.xlarge))
        .overlay { RoundedRectangle(cornerRadius: Theme.Radius.xlarge).strokeBorder(Theme.Palette.lineStrong) }
        .shadow(color: Color(hex: 0x3D8FC4, opacity: 0.6), radius: 30)
        .accessibilityAddTraits(.isModal)
    }
}
