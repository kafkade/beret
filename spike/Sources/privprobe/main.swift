import Foundation

// Read-only: calls static String getters in a private framework to learn service names and required entitlements.
// No XPC connection is opened.
typealias StringGetter = @convention(thin) () -> String
let h = dlopen("/System/Library/PrivateFrameworks/MenuBarClientCore.framework/Versions/A/MenuBarClientCore", RTLD_NOW)
print("dlopen:", h != nil)
for (label, sym) in [
    ("MBMenuBarItemService.serviceName", "$s17MenuBarClientCore06MBMenuB21ItemServiceDefinitionV11serviceNameSSvgZ"),
    ("MBUtilitiesService.serviceName", "$s17MenuBarClientCore28MBUtilitiesServiceDefinitionV11serviceNameSSvgZ"),
    ("MBUtilitiesService.entitlement", "$s17MenuBarClientCore28MBUtilitiesServiceDefinitionV11entitlementSSvgZ"),
    ("MBHideAttachedAVModuleService.serviceName", "$s17MenuBarClientCore39MBHideAttachedAVModuleServiceDefinitionV11serviceNameSSvgZ"),
    ("MBHideAttachedAVModuleService.entitlement", "$s17MenuBarClientCore39MBHideAttachedAVModuleServiceDefinitionV11entitlementSSvgZ"),
    ("MBVisibilityRestrictionService.serviceName", "$s17MenuBarClientCore40MBVisibilityRestrictionServiceDefinitionV11serviceNameSSvgZ"),
] {
    guard let p = dlsym(h, sym) else { print(label, "missing"); continue }
    let f = unsafeBitCast(p, to: StringGetter.self)
    print(label, "=", f())
}
