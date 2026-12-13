import CoreGraphics

enum OnlineDisplays {
    // NSScreen can omit the physical target of a mirrored display.
    static var ids: [CGDirectDisplayID]? {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success else { return nil }
        guard count > 0 else { return [] }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetOnlineDisplayList(count, &displays, &count) == .success else { return nil }
        return Array(displays.prefix(Int(count)))
    }

    static var hasExternal: Bool? {
        ids?.contains { id in
            // Exclude QuietFacet's virtual HiDPI source. Its physical target is also online.
            CGDisplayIsBuiltin(id) == 0 && CGDisplayVendorNumber(id) != 0x5171
        }
    }
}
