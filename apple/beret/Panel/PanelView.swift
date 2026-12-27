import AppKit
import SwiftUI

/// The panel's content (FR-009, FR-010, FR-013), in the look the maintainer chose on
/// 2026-12-27: mockup A with the brand accent (specs/001-v1-in-reach/mockups/panel).
struct PanelView: View {
    @Bindable var state: PanelState
    var activate: (PanelEntry, Bool) -> Void
    /// The panel handles the arrow keys itself, so VoiceOver's cursor follows the
    /// selection explicitly; otherwise nothing is spoken as the person moves.
    @AccessibilityFocusState private var voiceOverFocus: Int?

    static let width: CGFloat = 320
    static let rowHeight: CGFloat = 30
    static let headerHeight: CGFloat = 22
    static let hintHeight: CGFloat = 31
    static let padding: CGFloat = 6
    static let emptyHeight: CGFloat = 46

    /// The height that shows every entry without scrolling; the panel caps it.
    static func height(for entries: [PanelEntry]) -> CGFloat {
        guard !entries.isEmpty else { return emptyHeight + 2 * padding }
        let sections = Set(entries.map(\.kind)).count
        return CGFloat(sections) * headerHeight + CGFloat(entries.count) * rowHeight + hintHeight + 2 * padding
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if state.entries.isEmpty {
                Text("Everything is in the menu bar.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: Self.emptyHeight)
            } else {
                ScrollViewReader { scroller in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(state.entries.enumerated()), id: \.element.id) { index, entry in
                                if index == 0 || state.entries[index - 1].kind != entry.kind {
                                    header(entry.kind)
                                }
                                row(entry, selected: index == state.selection)
                                    .id(index)
                                    .accessibilityFocused($voiceOverFocus, equals: index)
                                    .onTapGesture { activate(entry, false) }
                            }
                        }
                    }
                    .scrollIndicators(.never)
                    // Keep the keyboard selection in view when the list is taller than the panel.
                    .onChange(of: state.selection) { _, selection in
                        scroller.scrollTo(selection)
                        voiceOverFocus = selection
                    }
                    .onChange(of: state.opened) { voiceOverFocus = state.selection }
                    .onAppear { voiceOverFocus = state.selection }
                }
                hints
            }
            if let message = state.message {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
            }
        }
        .padding(Self.padding)
        .frame(width: Self.width)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Menu bar items out of reach")
        .onChange(of: state.message) { _, message in
            // Notes appear without moving focus, so VoiceOver is told explicitly.
            if let message {
                AccessibilityNotification.Announcement(message).post()
            }
        }
    }

    private func header(_ kind: PanelEntry.Kind) -> some View {
        Text(kind == .hidden ? "Hidden" : "Overflowed")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.top, 6)
            .frame(height: Self.headerHeight, alignment: .bottomLeading)
            .accessibilityAddTraits(.isHeader)
    }

    private func row(_ entry: PanelEntry, selected: Bool) -> some View {
        HStack(spacing: 10) {
            Image(nsImage: ItemIcon.image(for: entry.item))
                .resizable()
                .scaledToFit()
                .frame(width: 16, height: 16)
            HStack(spacing: 0) {
                Text(entry.appName).layoutPriority(1)
                if let detail = entry.detail {
                    Text(" · \(detail)")
                        .font(.system(size: 12))
                        .foregroundStyle(selected ? AnyShapeStyle(Color.beretPaper.opacity(0.8)) : AnyShapeStyle(.secondary))
                }
            }
            .lineLimit(1)
            Spacer(minLength: 4)
            if entry.kind == .overflowed {
                // The ember dot: the icon the notch was covering, now in reach.
                Circle()
                    .fill(Color.beretEmber)
                    .frame(width: 6, height: 6)
                    .opacity(selected ? 0.8 : 1)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: Self.rowHeight)
        .foregroundStyle(selected ? AnyShapeStyle(Color.beretPaper) : AnyShapeStyle(.primary))
        .background(
            selected ? AnyShapeStyle(Color.beretSelection) : AnyShapeStyle(.clear),
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(entry.accessibilityLabel)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { activate(entry, false) }
        .accessibilityAction(named: "Show secondary menu") { activate(entry, true) }
    }

    private var hints: some View {
        VStack(spacing: 0) {
            Divider().padding(.horizontal, 8).padding(.vertical, 4)
            HStack(spacing: 14) {
                Text("↑↓ choose")
                Text("⏎ open")
                Text("⌥⏎ menu")
                Text("esc close")
            }
            .font(.system(size: 11))
            .foregroundStyle(.tertiary)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: Self.hintHeight - 9, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Arrow keys choose, Return opens, Option-Return opens the secondary menu, Escape closes")
    }
}

/// beret's brand colours (brand/brand-guidelines.md), used only for the panel's selection
/// and the overflow dot.
extension Color {
    /// Velvet `#6B1B2D`, lifted to `#7E2338` in dark so it reads on a dark panel.
    static let beretSelection = Color(nsColor: NSColor(name: "beretSelection") { appearance in
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? NSColor(srgbRed: 0x7E / 255, green: 0x23 / 255, blue: 0x38 / 255, alpha: 1)
            : NSColor(srgbRed: 0x6B / 255, green: 0x1B / 255, blue: 0x2D / 255, alpha: 1)
    })
    /// Paper `#FFFCF0`: text on velvet (11.2 : 1).
    static let beretPaper = Color(.sRGB, red: 0xFF / 255, green: 0xFC / 255, blue: 0xF0 / 255)
    /// Bright ember `#D14D41`.
    static let beretEmber = Color(.sRGB, red: 0xD1 / 255, green: 0x4D / 255, blue: 0x41 / 255)
}
