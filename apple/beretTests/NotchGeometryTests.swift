import CoreGraphics
import Testing

@testable import beret

@Suite struct NotchGeometryTests {
    @Test func aNotchedBuiltInDisplay() {
        // Measured on a 14-inch MacBook Pro with macOS 27.3.
        let geometry = NotchGeometry.compute(
            displayID: 1,
            screenFrame: CGRect(x: 0, y: 0, width: 1728, height: 1117),
            visibleFrame: CGRect(x: 0, y: 0, width: 1728, height: 1084),
            safeAreaTop: 32,
            auxiliaryTopLeft: CGRect(x: 0, y: 1085, width: 771.5, height: 32),
            auxiliaryTopRight: CGRect(x: 956.5, y: 1085, width: 771.5, height: 32))

        #expect(geometry.menuBarRect == CGRect(x: 0, y: 1084, width: 1728, height: 33))
        #expect(geometry.notchRect == CGRect(x: 771.5, y: 1084, width: 185, height: 33))
        #expect(geometry.statusAreaWidth == 771.5)
    }

    @Test func aNotchlessExternalDisplayAboveTheMainOne() {
        let geometry = NotchGeometry.compute(
            displayID: 2,
            screenFrame: CGRect(x: -200, y: 1117, width: 2560, height: 1440),
            visibleFrame: CGRect(x: -200, y: 1117, width: 2560, height: 1407),
            safeAreaTop: 0, auxiliaryTopLeft: nil, auxiliaryTopRight: nil)

        #expect(geometry.notchRect == nil)
        #expect(geometry.menuBarRect == CGRect(x: -200, y: 2524, width: 2560, height: 33))
        #expect(geometry.statusAreaWidth == 2560)
    }

    @Test func neverLessThanTheNotchsBandAndOffScreenAreasMeanNoNotch() {
        let geometry = NotchGeometry.compute(
            displayID: 1, screenFrame: CGRect(x: 0, y: 0, width: 1728, height: 1117),
            visibleFrame: CGRect(x: 0, y: 0, width: 1728, height: 1097), safeAreaTop: 32,
            auxiliaryTopLeft: CGRect(x: 0, y: 1085, width: 771.5, height: 32),
            auxiliaryTopRight: CGRect(x: 2956.5, y: 1085, width: 771.5, height: 32))
        #expect(geometry.menuBarRect.height == 32)
        #expect(geometry.notchRect == nil)
    }

    @Test func aHiddenMenuBarFallsBackToTheInsetOrTheMeasuredHeight() {
        let notched = NotchGeometry.compute(
            displayID: 1, screenFrame: CGRect(x: 0, y: 0, width: 1728, height: 1117),
            visibleFrame: CGRect(x: 0, y: 0, width: 1728, height: 1117), safeAreaTop: 32,
            auxiliaryTopLeft: nil, auxiliaryTopRight: nil)
        let plain = NotchGeometry.compute(
            displayID: 2, screenFrame: CGRect(x: 0, y: 0, width: 1920, height: 1080),
            visibleFrame: CGRect(x: 0, y: 0, width: 1920, height: 1080), safeAreaTop: 0,
            auxiliaryTopLeft: nil, auxiliaryTopRight: nil)

        #expect(notched.menuBarRect.height == 32)
        #expect(plain.menuBarRect.height == NotchGeometry.fallbackMenuBarHeight)
    }
}
