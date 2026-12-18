import Foundation
import ComplianceKitCore

/// Merges rule overlays from bundles into the mSCP rule files, for the deprecated `cnssi-merge`.
///
/// Like the original `cnssi-merge.py`, overlays for rules the checkout does not have are reported
/// and skipped instead of stopping the merge.
public struct CNSSIOverlayMerge {
    public init() {}

    public func plan(repositoryURL: URL, overlaysDirectory: URL) async throws -> CNSSIOverlayMergePlan {
        let files = try Self.overlayFiles(in: overlaysDirectory)
        let known = Set(try await ComplianceKit(repositoryPath: repositoryURL).loadAllRules().map(\.id))
        let (kept, missing) = files.reduce(into: ([URL](), [URL]())) { result, file in
            if known.contains(Self.ruleID(of: file)) { result.0.append(file) } else { result.1.append(file) }
        }
        guard !kept.isEmpty else { return CNSSIOverlayMergePlan(overlays: nil, missing: missing) }

        // Stage the overlays to merge, keeping their order and file names, which carry the rule IDs.
        let staging = FileManager.default.temporaryDirectory.appendingPathComponent("cnssi-merge-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: staging) }
        for (index, file) in kept.enumerated() {
            let folder = staging.appendingPathComponent("rules").appendingPathComponent(String(format: "%06d", index))
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: file, to: folder.appendingPathComponent(file.lastPathComponent))
        }
        let overlays = try await OverlayWorkflow().plan(repositoryURL: repositoryURL, overlaysDirectory: staging)
        return CNSSIOverlayMergePlan(overlays: overlays, missing: missing)
    }

    /// Rule overlay files, found the same way as ComplianceKit's `OverlayWorkflow`.
    static func overlayFiles(in directory: URL) throws -> [URL] {
        guard let enumerator = FileManager.default.enumerator(at: directory,
            includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles]) else {
            throw CNSSIError.invalidRequest("Overlay directory \(directory.path) does not exist")
        }
        var files: [URL] = []
        while let url = enumerator.nextObject() as? URL {
            if ["yaml", "yml"].contains(url.pathExtension), url.pathComponents.contains("rules") { files.append(url) }
        }
        guard !files.isEmpty else { throw CNSSIError.invalidRequest("No rule overlays were found in \(directory.path)") }
        return files.sorted { $0.path < $1.path }
    }

    nonisolated static func ruleID(of file: URL) -> String { file.deletingPathExtension().lastPathComponent }
}

public struct CNSSIOverlayMergePlan: Sendable {
    /// Validated edits to the mSCP rule files, or `nil` when every overlay's rule is missing.
    var overlays: OverlayApplicationPlan?
    /// Overlay files whose rule the mSCP checkout does not have. They are not merged.
    public var missing: [URL]

    /// The rule files that change.
    public var changes: [RuleFileChange] { overlays?.changes ?? [] }

    /// Writes every change, or none if a file changed since planning.
    public func apply() throws { try overlays?.apply() }

    public var missingRuleIDs: [String] { Array(Set(missing.map(CNSSIOverlayMerge.ruleID))).sorted() }
}
