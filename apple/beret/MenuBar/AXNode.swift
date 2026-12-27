import CoreGraphics

/// The live element behind a node: equal across reads for the same element and
/// different for any other (verified on the live 27.3 bar, 2026-12-26). It lets a press
/// act on exactly the element the panel showed. Opaque; fixtures use strings.
struct ElementToken: Hashable, @unchecked Sendable {
    let value: AnyHashable
}

/// One Accessibility element, copied out of the live tree so the rest of beret works
/// on plain values. Fixtures use the same shape (anonymised; never a real bar).
struct AXNode: Codable, Equatable, Sendable {
    var role: String
    var subrole: String?
    var identifier: String?
    var title: String?
    var description: String?
    var help: String?
    /// The owning process and its bundle identifier, resolved by the source.
    var pid: Int32
    var bundleID: String?
    var frame: CGRect?
    var actions: [String] = []
    var children: [AXNode] = []
    /// Not part of fixtures.
    var token: ElementToken?

    private enum CodingKeys: String, CodingKey {
        case role, subrole, identifier, title, description, help, pid, bundleID, frame, actions, children
    }
}

extension AXNode {
    /// Fixtures may leave out empty `actions` and `children`.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        role = try container.decode(String.self, forKey: .role)
        subrole = try container.decodeIfPresent(String.self, forKey: .subrole)
        identifier = try container.decodeIfPresent(String.self, forKey: .identifier)
        title = try container.decodeIfPresent(String.self, forKey: .title)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        help = try container.decodeIfPresent(String.self, forKey: .help)
        pid = try container.decode(Int32.self, forKey: .pid)
        bundleID = try container.decodeIfPresent(String.self, forKey: .bundleID)
        frame = try container.decodeIfPresent(CGRect.self, forKey: .frame)
        actions = try container.decodeIfPresent([String].self, forKey: .actions) ?? []
        children = try container.decodeIfPresent([AXNode].self, forKey: .children) ?? []
    }
}

/// Why the menu bar couldn't be read or acted on.
enum AXReadError: Error, Equatable, Sendable {
    case agentNotRunning
    case noWindow
    /// Accessibility access is off: the caller re-checks trust (research R7).
    case apiDisabled
    case failed(code: Int32)
}

/// One read of MenuBarAgent's tree that keeps the live elements, so an action is
/// performed on exactly the element that was located in it. Used on one queue only.
protocol AXActionRead {
    var root: AXNode { get }
    /// Performs `action` on the element at `path` (child indices from the window).
    func perform(_ action: String, at path: [Int]) -> AXActionResult
}

/// What an Accessibility action returned.
enum AXActionResult: Equatable, Sendable {
    case done
    /// The app didn't answer in time; its menu may or may not be open. Never retried.
    case uncertain
    case apiDisabled
    case failed(code: Int32)
}

/// Where beret reads MenuBarAgent's tree from: the live Accessibility API, or a
/// fixture in tests.
protocol AXTreeSource: Sendable {
    /// MenuBarAgent's status window, with its items up to three levels deep.
    func readAgentWindow() throws(AXReadError) -> AXNode

    /// The same read, keeping the elements for one action.
    func readForAction() throws(AXReadError) -> any AXActionRead
}

extension String {
    /// Byte-exact equality, as Rust compares strings. Swift's `==` treats canonically
    /// equivalent Unicode (composed and decomposed "é") as equal.
    func sameBytes(as other: String) -> Bool {
        utf8.elementsEqual(other.utf8)
    }
}

extension Optional where Wrapped == String {
    func sameBytes(as other: String?) -> Bool {
        switch (self, other) {
        case (nil, nil): true
        case (let lhs?, let rhs?): lhs.sameBytes(as: rhs)
        default: false
        }
    }
}
