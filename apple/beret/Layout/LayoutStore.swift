/// beret's settings (data-model.md `Settings`).
struct BeretSettings: Equatable, Sendable {
    /// data-model.md `Settings.hotkey`: nil until the person confirms one (D3).
    var hotkey: KeyCombo?
    /// data-model.md `Settings.launch_at_login`.
    var launchAtLogin = false
    /// data-model.md `Settings.secondary_click_opt_in`: off by default (FR-012).
    var secondaryClickOptIn = false
}

/// Where beret keeps what it saves (research R14). Everything beret saves is encrypted
/// at rest through kafkade-core; until kafkade-core's encrypted storage is available,
/// only `MemoryLayoutStore` exists and nothing is written to disk. (Where macOS keeps
/// beret's own status items is macOS's business: their autosave names, not beret data.)
/// Layout members join with spec 001 task T048.
@MainActor
protocol LayoutStore: AnyObject {
    var settings: BeretSettings { get set }
}

/// Keeps everything in memory for the life of the process. A development build forgets
/// its settings on quit, so the hotkey is confirmed again on each launch.
@MainActor
final class MemoryLayoutStore: LayoutStore {
    var settings = BeretSettings()
}
