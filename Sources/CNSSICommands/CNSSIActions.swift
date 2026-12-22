import Foundation
import ComplianceKitCore
import CNSSIWorkflow

/// Main-actor implementations behind the commands; the commands only parse arguments.
@MainActor enum CNSSIActions {
    static func makePlan(_ input: PlanningInput) async throws -> CNSSIPlan {
        await CKLogger.shared.setDestinations([])
        let curations = try input.curations.mapValues(CNSSICuration.load)
        for path in Set(input.curations.values.map { CNSSIBundleWriter.relativePath(from: input.project, to: $0) }).sorted() {
            print("Curation: \(path)")
        }
        return try await CNSSIWorkflow().plan(CNSSIPlanRequest(repositoryURL: input.repository, dataDirectory: input.data,
            targets: input.targets, profiles: input.profiles, targetCurations: curations))
    }

    /// - Parameter listControls: Print every unmatched control; otherwise only the counts.
    static func report(_ plan: CNSSIPlan, writer: CNSSIBundleWriter? = nil, parent: URL? = nil, listControls: Bool = true) {
        for baseline in plan.baselines {
            let generation = baseline.generation
            let unmatched = baseline.unmatchedControls
            let policy = unmatched.filter { $0.value == .policyAndProcedures }.keys.sorted(by: CNSSIMappingTable.controlOrder)
            let gaps = unmatched.filter { $0.value == .noRule }.keys.sorted(by: CNSSIMappingTable.controlOrder)
            print("\n\(baseline.baselineID): \(generation.baseline.rules.count) rules in \(generation.baseline.sections.count) sections")
            print("  Mapped controls: \(generation.coverage.controls.count); unmatched: \(unmatched.count) (\(policy.count) policy and procedures, \(gaps.count) without a rule)")
            if listControls, !gaps.isEmpty { print("  Without a rule: \(gaps.joined(separator: ", "))") }
            if !generation.manifest.exclusions.isEmpty {
                print("  Curated out: \(generation.manifest.exclusions.keys.sorted().joined(separator: ", "))")
            }
            if !baseline.organizationDefinedValues.isEmpty {
                print("  Organization-defined values: \(baseline.organizationDefinedValues.keys.sorted().joined(separator: ", "))")
            }
            for group in baseline.conflicts { print("  Curation required: \(group.joined(separator: ", "))") }
            if let writer {
                print("  Output: \(CNSSIBundleWriter.relativePath(from: writer.projectDirectory, to: writer.destination(for: baseline, parent: parent)))")
            }
        }
        if !plan.notices.isEmpty {
            print("\nAbout this repository:")
            for notice in plan.notices {
                let path = notice.path.hasPrefix("/") ? CNSSIBundleWriter.relativePath(from: plan.repositoryURL, to: URL(fileURLWithPath: notice.path)) : notice.path
                print("  \(path): \(notice.message)")
            }
        }
        if !plan.conflicts.isEmpty {
            print("\nAdd decisions for the conflicting variants to the curation file before writing.")
        }
    }

    /// Printed before and after a preview, so it can't be mistaken for edits that happened.
    static func previewBanner(_ repository: URL, flag: String) -> String {
        "PREVIEW: nothing in \(repository.path) is changed. Add \(flag) to make these edits."
    }

    static func report(_ edits: SourceEditPlan, relativeTo base: URL) {
        for change in edits.changes {
            let verb = change.original == nil ? "create" : "update"
            print("  \(verb) \(CNSSIBundleWriter.relativePath(from: base, to: change.url)) [\(change.fields.joined(separator: ", "))]")
        }
    }
}
