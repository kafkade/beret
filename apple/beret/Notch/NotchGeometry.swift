import AppKit

/// A display's menu bar and notch (data-model.md `DisplayGeometry`). AppKit's global
/// coordinates: origin at the bottom left of the main screen.
struct DisplayGeometry: Equatable, Sendable {
    var displayID: CGDirectDisplayID
    var screenFrame: CGRect
    var menuBarRect: CGRect
    /// The camera housing; nil on displays without a notch.
    var notchRect: CGRect?
    /// Room for status items: right of the notch, or the menu bar's width without one.
    var statusAreaWidth: CGFloat
}

/// Notch geometry from `NSScreen` (research R10). Recomputed on screen changes only.
enum NotchGeometry {
    /// Menu bar height when the menu bar is hidden (auto-hide, full screen) and the
    /// screen reports no inset: the height measured on macOS 27.3. `NSStatusBar`'s
    /// `thickness` (22) is not the bar's height.
    static let fallbackMenuBarHeight: CGFloat = 33

    static func compute(
        displayID: CGDirectDisplayID,
        screenFrame: CGRect,
        visibleFrame: CGRect,
        safeAreaTop: CGFloat,
        auxiliaryTopLeft: CGRect?,
        auxiliaryTopRight: CGRect?
    ) -> DisplayGeometry {
        // Never less than the notch's reserved band; the measured height when both are absent.
        var height = max(screenFrame.maxY - visibleFrame.maxY, safeAreaTop)
        if height <= 0 { height = fallbackMenuBarHeight }
        let menuBar = CGRect(x: screenFrame.minX, y: screenFrame.maxY - height, width: screenFrame.width, height: height)

        var notch: CGRect?
        var statusWidth = screenFrame.width
        if safeAreaTop > 0, let left = auxiliaryTopLeft, let right = auxiliaryTopRight,
            usable(left, on: screenFrame), usable(right, on: screenFrame)
        {
            if right.minX > left.maxX {
                notch = CGRect(x: left.maxX, y: menuBar.minY, width: right.minX - left.maxX, height: menuBar.height)
                statusWidth = right.width
            }
        }
        return DisplayGeometry(
            displayID: displayID, screenFrame: screenFrame, menuBarRect: menuBar, notchRect: notch,
            statusAreaWidth: statusWidth)
    }

    /// The auxiliary areas are in global coordinates on macOS 27.3. An empty area, or one
    /// outside its screen, means no notch rather than a guess.
    private static func usable(_ area: CGRect, on screen: CGRect) -> Bool {
        !area.isEmpty && screen.contains(area)
    }

    @MainActor
    static func geometry(of screen: NSScreen) -> DisplayGeometry {
        let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
        return compute(
            displayID: id, screenFrame: screen.frame, visibleFrame: screen.visibleFrame,
            safeAreaTop: screen.safeAreaInsets.top, auxiliaryTopLeft: screen.auxiliaryTopLeftArea,
            auxiliaryTopRight: screen.auxiliaryTopRightArea)
    }

    /// The screen under the pointer, or the main screen.
    @MainActor
    static func screenWithPointer() -> NSScreen? {
        let pointer = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(pointer, $0.frame, false) } ?? NSScreen.main
    }
}
