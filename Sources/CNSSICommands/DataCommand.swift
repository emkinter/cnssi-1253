import Foundation
import ArgumentParser
import CNSSIWorkflow

struct DataCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "data",
        abstract: "Keep the canonical CNSSI-1253 control table, the nine per-objective CSVs and the cross-reference in step.",
        subcommands: [ConsolidateCommand.self, SplitCommand.self, CrossReferenceCommand.self])

    struct ConsolidateCommand: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "consolidate",
            abstract: "Create \(CNSSIMappingTable.canonicalFilename) from the nine per-objective CSVs.")

        @Option(name: .customLong("data"), help: "Mapping directory.")
        var data: String = "data/cnssi-1253_2022.12.22_csv"

        @Flag(name: .customLong("write"), help: "Write the file. Without it, only a preview is shown.")
        var write = false

        func run() async throws { try await Self.perform(directory: PlanningOptions.url(data), write: write) }

        @MainActor static func perform(directory: URL, write: Bool) throws {
            let table = try CNSSIMappingTable.loadObjectiveFiles(in: directory)
            let url = directory.appendingPathComponent(CNSSIMappingTable.canonicalFilename)
            DataCommand.summarize(table)
            guard write else { print("Preview only. Add --write to create \(url.lastPathComponent)."); return }
            guard !FileManager.default.fileExists(atPath: url.path) else { throw ValidationError("\(url.path) already exists") }
            try Data(table.canonicalCSV.utf8).write(to: url, options: .atomic)
            print("Wrote \(url.path)")
        }
    }

    struct SplitCommand: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "split",
            abstract: "Regenerate the nine per-objective CSVs (for mSCP's generate_mapping.py) from \(CNSSIMappingTable.canonicalFilename).")

        @Option(name: .customLong("data"), help: "Mapping directory.")
        var data: String = "data/cnssi-1253_2022.12.22_csv"

        @Flag(name: .customLong("write"), help: "Write the files. Without it, only a preview is shown.")
        var write = false

        func run() async throws { try await Self.perform(directory: PlanningOptions.url(data), write: write) }

        @MainActor static func perform(directory: URL, write: Bool) throws {
            let url = directory.appendingPathComponent(CNSSIMappingTable.canonicalFilename)
            let table = try CNSSIMappingTable(canonicalCSV: String(contentsOf: url, encoding: .utf8))
            DataCommand.summarize(table)
            // Compare content, not bytes: row order and line endings in hand-made CSVs are irrelevant.
            let existing = try? CNSSIMappingTable.loadObjectiveFiles(in: directory)
            var changed: [(URL, String)] = []
            for code in CNSSICode.allCases {
                let file = directory.appendingPathComponent(CNSSIMappingTable.objectiveFilename(for: code))
                if existing.map({ Set($0.controls(for: code)) }) != Set(table.controls(for: code)) {
                    changed.append((file, table.objectiveCSV(for: code)))
                }
            }
            changed.forEach { print("  update \($0.0.lastPathComponent)") }
            guard !changed.isEmpty else { print("The per-objective CSVs already match."); return }
            guard write else { print("Preview only. Add --write to update them."); return }
            for (file, text) in changed { try Data(text.utf8).write(to: file, options: .atomic) }
            print("Updated \(changed.count) files")
        }
    }

    struct CrossReferenceCommand: AsyncParsableCommand {
        static let configuration = CommandConfiguration(
            commandName: "crossref",
            abstract: "Generate the CNSSI-1253 cross-reference pages: one per code, an index and JSON, linking 800-53r5 controls to Control Freak.",
            discussion: """
            ComplianceKit can link a rule's references.cnss.cnssi-1253 codes to these pages with
            ReferenceLinks.reference.cnssi-1253 set to <base-url>/{id}.md.
            """)

        @Option(name: .customLong("data"), help: "Mapping directory.")
        var data: String = "data/cnssi-1253_2022.12.22_csv"

        @Option(name: .customLong("output"), help: "Folder for the generated pages.")
        var output: String = "docs/cnssi-1253"

        @Option(name: .customLong("base-url"), help: "Where the output folder is published.")
        var baseURL: String = CNSSICrossReference.defaultBaseURL

        @Flag(name: .customLong("write"), help: "Write the files. Without it, only a preview is shown.")
        var write = false

        func run() async throws {
            try await Self.perform(directory: PlanningOptions.url(data), output: PlanningOptions.url(output),
                                   baseURL: baseURL, write: write)
        }

        @MainActor static func perform(directory: URL, output: URL, baseURL: String, write: Bool) throws {
            let table = try CNSSIMappingTable.load(directory: directory)
            let root = PlanningOptions.url(".")
            var sources: [CNSSICrossReference.Source] = []
            let csv = directory.appendingPathComponent(CNSSIMappingTable.canonicalFilename)
            if FileManager.default.fileExists(atPath: csv.path) {
                sources.append(.init(title: "the control table", relativePath: CNSSICrossReference.relativePath(from: output, to: csv),
                                     repositoryPath: CNSSICrossReference.relativePath(from: root, to: csv)))
            }
            let pdfFolder = directory.deletingLastPathComponent()
                .appendingPathComponent(directory.lastPathComponent.replacingOccurrences(of: "_csv", with: "_pdf"))
            if let pdf = try? FileManager.default.contentsOfDirectory(at: pdfFolder, includingPropertiesForKeys: nil)
                .filter({ $0.pathExtension.lowercased() == "pdf" }).sorted(by: { $0.path < $1.path }).first {
                sources.append(.init(title: "the CNSSI-1253 PDF", relativePath: CNSSICrossReference.relativePath(from: output, to: pdf),
                                     repositoryPath: CNSSICrossReference.relativePath(from: root, to: pdf)))
            }
            let crossReference = CNSSICrossReference(
                table: table, edition: CNSSICrossReference.edition(fromDataFolder: directory.lastPathComponent),
                sources: sources, baseURL: baseURL)
            DataCommand.summarize(table)
            var changed: [(URL, String)] = []
            for (name, text) in try crossReference.files().sorted(by: { $0.key < $1.key }) {
                let file = output.appendingPathComponent(name)
                let existing = try? String(contentsOf: file, encoding: .utf8)
                guard existing != text else { continue }
                print("  \(existing == nil ? "create" : "update") \(CNSSICrossReference.relativePath(from: root, to: file))")
                changed.append((file, text))
            }
            print("Link template: \(crossReference.codeURLTemplate)")
            guard !changed.isEmpty else { print("The cross-reference is up to date."); return }
            guard write else { print("Preview only. Add --write to write them."); return }
            try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
            for (file, text) in changed { try Data(text.utf8).write(to: file, options: .atomic) }
            print("Wrote \(changed.count) files")
        }
    }

    @MainActor static func summarize(_ table: CNSSIMappingTable) {
        print("\(table.controls.count) controls")
        for code in CNSSICode.allCases { print("  \(code.rawValue): \(table.controls(for: code).count)") }
    }
}
