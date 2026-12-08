public enum ExternalAudioConfiguration {
    public static let fallbackOutputName = "QuietFacet Display Audio"
    public static let driverBundleID = "local.quietfacet.audio.driver"
    public static let deviceUID = "local.quietfacet.audio.device"
    public static let legacyTransferSelector: UInt32 = 0x71667433 // 'qft3'
    public static let namedTransferSelector: UInt32 = 0x71667434 // 'qft4'

    public static func virtualOutputName(for physicalName: String) -> String {
        physicalName.isEmpty ? fallbackOutputName : "\(physicalName) (QFacet)"
    }

    public static func targetUID(candidates: [String], systemOutput: String?, saved: String?) -> String? {
        if let systemOutput, candidates.contains(systemOutput) { return systemOutput }
        if let saved, candidates.contains(saved) { return saved }
        return candidates.count == 1 ? candidates.first : nil
    }
}
