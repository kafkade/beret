import SwiftUI

/// The panel's content (FR-009, FR-010, FR-013). The look is a neutral placeholder until
/// the maintainer chooses from mockups.
struct PanelView: View {
    @Bindable var state: PanelState
    var activate: (PanelEntry, Bool) -> Void

    static let rowHeight: CGFloat = 34
    static let width: CGFloat = 320

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if state.entries.isEmpty {
                Text("Everything is in the menu bar.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 14)
            } else {
                ScrollViewReader { scroller in
                    ScrollView {
                        VStack(spacing: 2) {
                            ForEach(Array(state.entries.enumerated()), id: \.element.id) { index, entry in
                                row(entry, selected: index == state.selection)
                                    .id(index)
                                    .onTapGesture { activate(entry, false) }
                            }
                        }
                    }
                    .scrollIndicators(.never)
                    // Keep the keyboard selection in view when the list is taller than the panel.
                    .onChange(of: state.selection) { _, selection in scroller.scrollTo(selection) }
                }
            }
            if let message = state.message {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 4)
            }
        }
        .padding(6)
        .frame(width: Self.width)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Menu bar items out of reach")
    }

    private func row(_ entry: PanelEntry, selected: Bool) -> some View {
        HStack(spacing: 10) {
            Image(nsImage: ItemIcon.image(for: entry.item))
                .resizable()
                .scaledToFit()
                .frame(width: 18, height: 18)
            VStack(alignment: .leading, spacing: 0) {
                Text(entry.appName).lineLimit(1)
                if let detail = entry.detail {
                    Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if entry.kind == .overflowed {
                Text("overflowed").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: Self.rowHeight)
        .background(
            selected ? AnyShapeStyle(.selection) : AnyShapeStyle(.clear),
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.accessibilityLabel)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { activate(entry, false) }
        .accessibilityAction(named: "Show secondary menu") { activate(entry, true) }
    }
}
