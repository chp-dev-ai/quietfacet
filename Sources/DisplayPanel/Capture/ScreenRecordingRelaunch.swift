import AppKit
import Carbon

@MainActor
enum ScreenRecordingRelaunch {
    static let parentArgument = "--screen-recording-relaunch-parent"

    static func isPrivacySettingsQuit(_ event: NSAppleEventDescriptor?) -> Bool {
        guard let event, event.eventClass == AEEventClass(kCoreEventClass),
              event.eventID == AEEventID(kAEQuitApplication),
              event.paramDescriptor(forKeyword: AEKeyword(kAEQuitReason)) == nil,
              let pid = event.attributeDescriptor(forKeyword: AEKeyword(keySenderPIDAttr))?.int32Value,
              pid > 0 else { return false }
        var path = [CChar](repeating: 0, count: 4096)
        guard proc_pidpath(pid, &path, UInt32(path.count)) > 0 else { return false }
        return isPrivacySettingsExecutable(String(decoding: path.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self))
    }

    static func isPrivacySettingsExecutable(_ path: String) -> Bool {
        switch path {
        case "/System/Applications/System Settings.app/Contents/MacOS/System Settings",
             "/System/Library/ExtensionKit/Extensions/SecurityPrivacyExtension.appex/Contents/MacOS/SecurityPrivacyExtension",
             "/System/Library/CoreServices/CoreServicesUIAgent.app/Contents/MacOS/CoreServicesUIAgent":
            true
        default:
            false
        }
    }

    static func predecessor(arguments: [String] = CommandLine.arguments) -> NSRunningApplication? {
        guard let index = arguments.firstIndex(of: parentArgument), arguments.indices.contains(index + 1),
              let pid = pid_t(arguments[index + 1]), pid > 0, pid != getpid(),
              let app = NSRunningApplication(processIdentifier: pid),
              app.bundleURL?.standardizedFileURL == Bundle.main.bundleURL.standardizedFileURL else { return nil }
        return app
    }

    static func launchSuccessor() async throws {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        configuration.createsNewApplicationInstance = true
        configuration.arguments = [parentArgument, String(getpid())]
        _ = try await NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration)
    }
}
