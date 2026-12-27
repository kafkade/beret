import SwiftUI

/// The safe-mode notice (contracts/ui-surfaces.md, "Notices"). A plain window, not a
/// modal alert: a modal run loop would stop beret reading the bar, and with it the
/// recovery that closes this notice again.
struct SafeModeNoticeView: View {
    var report: () -> Void
    var dismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("beret can't read this version of the menu bar yet")
                .font(.title2.weight(.semibold))
            Text("So it's showing every icon and changing nothing. An update will fix it.")
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Report It…", action: report)
                Button("OK", action: dismiss)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 440)
    }
}
