import Darwin
import Foundation

package enum InterfaceLanguage: String, Codable, CaseIterable, Sendable {
    case system, chinese, english

    package var isChinese: Bool {
        switch self {
        case .chinese: true
        case .english: false
        case .system:
            Locale.preferredLanguages.lazy.compactMap { language -> Bool? in
                if language.hasPrefix("zh-Hans") || language == "zh" || language.hasPrefix("zh-CN") { return true }
                if language.hasPrefix("en") { return false }
                return nil
            }.first ?? false
        }
    }

    package func text(_ zh: String, _ en: String) -> String { isChinese ? zh : en }
}

package enum FileTemplate: String, CaseIterable, Codable, Sendable {
    case txt, rtf, json, md, html, docx, xlsx, pptx, pages, numbers, key, wps, et, dps

    package var enabledByDefault: Bool { [.txt, .md, .docx, .xlsx, .pptx].contains(self) }

    package func title(_ language: InterfaceLanguage) -> String {
        switch self {
        case .txt: language.text("纯文本", "Plain Text")
        case .rtf: language.text("富文本", "Rich Text")
        case .json: "JSON"
        case .md: "Markdown"
        case .html: "HTML"
        case .docx: "Word"
        case .xlsx: "Excel"
        case .pptx: "PowerPoint"
        case .pages: "Pages"
        case .numbers: "Numbers"
        case .key: "Keynote"
        case .wps: language.text("WPS 文档", "WPS Writer")
        case .et: language.text("WPS 表格", "WPS Spreadsheets")
        case .dps: language.text("WPS 演示", "WPS Presentation")
        }
    }
}

package struct FinderTemplatePreference: Codable, Equatable, Sendable {
    package let type: FileTemplate
    package var name = ""
    package var enabled: Bool
    package var topLevel = false

    package init(type: FileTemplate) {
        self.type = type
        enabled = type.enabledByDefault
    }

    package func title(_ language: InterfaceLanguage) -> String { name.isEmpty ? type.title(language) : name }
}

package enum TerminalChoice: String, CaseIterable, Codable, Sendable {
    case terminal, iterm, kitty, warp, warpPreview, ghostty, prompt

    package var title: String {
        switch self {
        case .terminal: "Terminal"
        case .iterm: "iTerm"
        case .kitty: "kitty"
        case .warp: "Warp"
        case .warpPreview: "Warp Preview"
        case .ghostty: "Ghostty"
        case .prompt: "Prompt"
        }
    }

    package var bundleIdentifier: String {
        switch self {
        case .terminal: "com.apple.Terminal"
        case .iterm: "com.googlecode.iterm2"
        case .kitty: "net.kovidgoyal.kitty"
        case .warp: "dev.warp.Warp-Stable"
        case .warpPreview: "dev.warp.Warp-Preview"
        case .ghostty: "com.mitchellh.ghostty"
        case .prompt: "com.panic.PromptMac"
        }
    }
}

package enum FinderMenuEntry: String, CaseIterable, Codable, Sendable {
    case copyPath, openTerminal, newFile
}

package struct FinderPreferences: Codable, Equatable, Sendable {
    package var enabled = true
    private var disabledMenuEntries: Set<FinderMenuEntry>?
    package var hideMainIcons = false
    package var hideSubmenuIcons = false
    package var openAfterCreation = false
    package var playSound = false
    package var externalVolumes = false
    package var windowEntry = false
    package var terminal: TerminalChoice = .terminal
    package var terminalTab = false
    package var terminalSymbol = false
    package var localDirectories: [URL] = []
    package var files = FileTemplate.allCases.map(FinderTemplatePreference.init)

    package init() {}

    package func shows(_ entry: FinderMenuEntry) -> Bool {
        disabledMenuEntries?.contains(entry) != true
    }

    package mutating func setVisibility(_ visible: Bool, for entry: FinderMenuEntry) {
        var disabled = disabledMenuEntries ?? []
        if visible { disabled.remove(entry) } else { disabled.insert(entry) }
        disabledMenuEntries = disabled
    }

    private static func mountedExternalVolumeRoots() -> Set<URL> {
        let volumes = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: [.volumeIsInternalKey, .volumeIsLocalKey],
            options: [.skipHiddenVolumes]
        ) ?? []
        return Set(volumes.filter {
            let info = try? $0.resourceValues(forKeys: [.volumeIsInternalKey, .volumeIsLocalKey])
            return info?.volumeIsInternal == false && info?.volumeIsLocal == true
        }.map(\.standardizedFileURL))
    }

    private static func mountedNonRootVolumeRoots() -> Set<URL> {
        let volumes = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: [.volumeIsRootFileSystemKey],
            options: []
        ) ?? []
        return Set(volumes.filter {
            let info = try? $0.resourceValues(forKeys: [.volumeIsRootFileSystemKey])
            return info?.volumeIsRootFileSystem == false
        }.map(\.standardizedFileURL))
    }

    private var localMonitoredDirectories: Set<URL> {
        guard let home = accountHomeDirectory() else { return Set(localDirectories.map(\.standardizedFileURL)) }
        var directories = Set(localDirectories.map(\.standardizedFileURL))
        directories.insert(home.appending(path: "Desktop", directoryHint: .isDirectory))
        directories.insert(home.appending(path: "Documents", directoryHint: .isDirectory))
        return directories
    }

    package var monitoredDirectories: Set<URL> {
        var directories = localMonitoredDirectories
        if externalVolumes {
            directories.formUnion(Self.mountedExternalVolumeRoots())
        }
        return directories
    }

    package static func volumeSubdirectoriesToObserve(for preferences: FinderPreferences) -> [URL] {
        guard preferences.enabled, FinderMenuEntry.allCases.contains(where: preferences.shows) else { return [] }
        let nonRootVolumes = mountedNonRootVolumeRoots()
        let nonRootPaths = Set(nonRootVolumes.map { $0.resolvingSymlinksInPath().standardizedFileURL.path })
        var targets = Set<URL>()
        for directory in preferences.localDirectories {
            let path = directory.resolvingSymlinksInPath().standardizedFileURL.path
            if nonRootPaths.contains(path) { targets.insert(directory.standardizedFileURL) }
        }
        if preferences.externalVolumes {
            targets.formUnion(mountedExternalVolumeRoots())
        }
        var subdirectories: Set<URL> = []
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey]
        for volume in targets {
            guard let children = try? FileManager.default.contentsOfDirectory(
                at: volume, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles]
            ) else { continue }
            for child in children {
                let values = try? child.resourceValues(forKeys: keys)
                if values?.isDirectory == true, values?.isSymbolicLink != true {
                    subdirectories.insert(child.standardizedFileURL)
                }
            }
        }
        return subdirectories.sorted { $0.path < $1.path }
    }

    package var observationDirectories: Set<URL> {
        guard enabled, FinderMenuEntry.allCases.contains(where: shows) else { return [] }
        // Finder can route the desktop background menu through the root volume, and registering
        // any non-root volume replaces its sidebar icon with the extension host app icon.
        // Observation does not authorize operations outside the configured folders.
        let volumePaths = Set(Self.mountedNonRootVolumeRoots().map { $0.resolvingSymlinksInPath().standardizedFileURL.path })
        let filtered = localMonitoredDirectories.filter {
            !volumePaths.contains($0.resolvingSymlinksInPath().standardizedFileURL.path)
        }
        return filtered.union([URL(filePath: "/", directoryHint: .isDirectory)])
    }

    package func observationDirectories(volumeSubdirectories: [URL]) -> Set<URL> {
        guard enabled, FinderMenuEntry.allCases.contains(where: shows) else { return [] }
        return observationDirectories.union(volumeSubdirectories.map(\.standardizedFileURL))
    }

    package func permitsMenu(at url: URL) -> Bool {
        guard url.isFileURL else { return false }
        let path = url.resolvingSymlinksInPath().standardizedFileURL.path
        return monitoredDirectories.contains { directory in
            let root = directory.resolvingSymlinksInPath().standardizedFileURL.path
            return path == root || path.hasPrefix(root == "/" ? "/" : root + "/")
        }
    }
}

private func accountHomeDirectory() -> URL? {
    // Finder monitors the account's folders, while Foundation's home APIs resolve to an app sandbox.
    let sizeHint = sysconf(_SC_GETPW_R_SIZE_MAX)
    let capacity = max(4096, sizeHint)
    var buffer = [CChar](repeating: 0, count: capacity)
    var account = passwd()
    var record: UnsafeMutablePointer<passwd>?
    return buffer.withUnsafeMutableBufferPointer { storage in
        guard getpwuid_r(getuid(), &account, storage.baseAddress, storage.count, &record) == 0,
              let path = record?.pointee.pw_dir else { return nil }
        let home = String(cString: path)
        guard home.hasPrefix("/") else { return nil }
        return URL(fileURLWithPath: home, isDirectory: true)
    }
}

package struct FinderSettingsSnapshot: Codable, Sendable {
    package let schemaVersion: Int
    package let revision: UUID
    package let language: InterfaceLanguage
    package let preferences: FinderPreferences
    package let availableTemplates: Set<FileTemplate>
    package let terminalReady: Bool?
    package let observedVolumeDirectories: [URL]?

    package init(language: InterfaceLanguage, preferences: FinderPreferences, availableTemplates: Set<FileTemplate>,
                 terminalReady: Bool? = nil, observedVolumeDirectories: [URL]? = nil) {
        schemaVersion = 1
        revision = UUID()
        self.language = language
        self.preferences = preferences
        self.availableTemplates = availableTemplates
        self.terminalReady = terminalReady
        self.observedVolumeDirectories = observedVolumeDirectories
    }
}

package enum FinderAction: String, Codable, Sendable {
    case create, createWindow, terminal
}

package struct FinderActionRequest: Codable, Sendable {
    package let requestID: UUID
    package let action: FinderAction
    package let directory: URL
    package let type: FileTemplate?
    package let createdAt: Date

    package init(action: FinderAction, directory: URL, type: FileTemplate? = nil, createdAt: Date = .now) {
        requestID = UUID()
        self.action = action
        self.directory = directory
        self.type = type
        self.createdAt = createdAt
    }
}

package struct FinderTarget: Sendable {
    package let path: URL
    package let terminalDirectory: URL
    package let creationDirectory: URL?

    package init?(container: URL?, selection: URL?, selectionIsDirectory: Bool) {
        if let selection, selection.isFileURL {
            path = selection
            terminalDirectory = selectionIsDirectory ? selection : selection.deletingLastPathComponent()
            creationDirectory = selectionIsDirectory ? selection : nil
        } else if let container, container.isFileURL {
            path = container
            terminalDirectory = container
            creationDirectory = container
        } else {
            return nil
        }
    }
}

package struct FinderSnapshotStore: Sendable {
    private let directory: URL
    package static let urlScheme = "quietfacet-finder"

    package init(bundle: Bundle) throws {
        if let identifier = bundle.object(forInfoDictionaryKey: "QuietFacetAppGroup") as? String {
            guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) else {
                throw FinderGroupError.groupUnavailable
            }
            self.init(container: container)
        } else if bundle.object(forInfoDictionaryKey: "QuietFacetLocalFinderChannel") as? Bool == true,
                  let home = accountHomeDirectory() {
            self.init(directory: home.appending(path: "Library/Application Support/QuietFacet/FinderLocal",
                                                 directoryHint: .isDirectory))
        } else {
            throw FinderGroupError.groupUnavailable
        }
    }

    package init(container: URL) {
        self.init(directory: container.appending(path: "Finder", directoryHint: .isDirectory))
    }

    private init(directory: URL) {
        self.directory = directory
    }

    package func publish(_ snapshot: FinderSettingsSnapshot) throws {
        try prepare()
        try JSONEncoder().encode(snapshot).write(to: directory.appending(path: "settings.json"), options: .atomic)
    }

    package func read() throws -> FinderSettingsSnapshot {
        let settings = try JSONDecoder().decode(FinderSettingsSnapshot.self, from: Data(contentsOf: directory.appending(path: "settings.json")))
        guard settings.schemaVersion == 1 else { throw FinderGroupError.invalidMessage }
        return settings
    }

    package func enqueue(_ request: FinderActionRequest) throws -> URL {
        try prepare()
        try JSONEncoder().encode(request).write(to: requestURL(request.requestID), options: .atomic)
        var components = URLComponents()
        components.scheme = Self.urlScheme
        components.host = "request"
        components.path = "/" + request.requestID.uuidString
        guard let url = components.url else { throw FinderGroupError.invalidMessage }
        return url
    }

    package func claim(_ id: UUID) throws -> FinderActionRequest {
        let file = requestURL(id)
        let claimed = file.deletingPathExtension().appendingPathExtension("claimed")
        let result = file.withUnsafeFileSystemRepresentation { from in
            claimed.withUnsafeFileSystemRepresentation { to in
                guard let from, let to else { return Int32(EINVAL) }
                return renamex_np(from, to, UInt32(RENAME_EXCL)) == 0 ? Int32(0) : errno
            }
        }
        guard result == 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(result)) }
        defer { try? FileManager.default.removeItem(at: claimed) }
        let request = try JSONDecoder().decode(FinderActionRequest.self, from: Data(contentsOf: claimed))
        let age = Date().timeIntervalSince(request.createdAt)
        guard request.requestID == id, request.directory.isFileURL,
              request.directory.path.hasPrefix("/"), age >= -5, age < 300,
              (request.action == .create) == (request.type != nil) else {
            throw FinderGroupError.invalidMessage
        }
        return request
    }

    private func requestURL(_ id: UUID) -> URL {
        directory.appending(path: "Requests", directoryHint: .isDirectory)
            .appending(path: id.uuidString).appendingPathExtension("json")
    }

    private func prepare() throws {
        let attributes: [FileAttributeKey: Any] = [.posixPermissions: 0o700]
        try FileManager.default.createDirectory(at: directory.appending(path: "Requests", directoryHint: .isDirectory),
                                                withIntermediateDirectories: true, attributes: attributes)
    }
}
