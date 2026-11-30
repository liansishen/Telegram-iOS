import Foundation

public let FALLBACK_BASE_BUNDLE_ID: String = "app.swiftgram.ios"
private let FALLBACK_APP_GROUP_SUBDIRECTORY: String = "SwiftgramAppGroup"

public struct SGAppGroupContainer: Sendable {
    public let url: URL
    public let appGroupIdentifier: String?
    public let isFallback: Bool

    public init(url: URL, appGroupIdentifier: String?, isFallback: Bool) {
        self.url = url
        self.appGroupIdentifier = appGroupIdentifier
        self.isFallback = isFallback
    }
}

public func sgBaseBundleIdentifier() -> String {
    let baseBundleId: String
    if let bundleId: String = Bundle.main.bundleIdentifier {
        if Bundle.main.bundlePath.hasSuffix(".appex") {
            if let lastDotRange: Range<String.Index> = bundleId.range(of: ".", options: [.backwards]) {
                baseBundleId = String(bundleId[..<lastDotRange.lowerBound])
            } else {
                baseBundleId = FALLBACK_BASE_BUNDLE_ID
            }
        } else {
            baseBundleId = bundleId
        }
    } else {
        baseBundleId = FALLBACK_BASE_BUNDLE_ID
    }
    return baseBundleId
}

public func sgAppGroupIdentifier() -> String {
    let result: String = "group.\(sgBaseBundleIdentifier())"
    
    #if DEBUG
    print("APP_GROUP_IDENTIFIER: \(result)")
    #endif
    
    return result
}

public func sgResolveAppGroupContainer(allowSandboxFallback: Bool = true) -> SGAppGroupContainer? {
    let fileManager = FileManager.default
    let primaryGroup = "group.\(sgBaseBundleIdentifier())"
    if let url = fileManager.containerURL(forSecurityApplicationGroupIdentifier: primaryGroup) {
        return SGAppGroupContainer(url: url, appGroupIdentifier: primaryGroup, isFallback: false)
    }
    if allowSandboxFallback && !Bundle.main.bundlePath.hasSuffix(".appex"),
       let appSupportUrl = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
        let fallbackUrl = appSupportUrl.appendingPathComponent(FALLBACK_APP_GROUP_SUBDIRECTORY, isDirectory: true)
        do {
            try fileManager.createDirectory(at: fallbackUrl, withIntermediateDirectories: true, attributes: nil)
            return SGAppGroupContainer(url: fallbackUrl, appGroupIdentifier: nil, isFallback: true)
        } catch {
            NSLog("[SG.Launch] Failed to create sandbox fallback container: \(error)")
        }
    }
    return nil
}
