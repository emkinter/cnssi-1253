import Foundation

/// Cross-reference documentation generated from the CNSSI-1253 control table.
///
/// One Markdown page per code (`CH.md` … `AL.md`), an index (`README.md`) with the full control matrix, and a
/// JSON file for tools. Each page has a stable address, so an app can link a rule's `references.cnss.cnssi-1253`
/// codes with one template such as `<base>/{id}.md`. Every 800-53r5 control links to its Control Freak page.
/// The output has no timestamps, so regenerating an unchanged table changes nothing.
public nonisolated struct CNSSICrossReference: Sendable {
    public static let controlFreakTemplate = "https://controlfreak.risk-redux.io/controls/{paddedID}"
    public static let defaultBaseURL = "https://github.com/emkinter/macos_security_cnssi/blob/main/docs/cnssi-1253"
    public static let indexFilename = "README.md"
    public static let jsonFilename = "cnssi-1253-cross-reference.json"
    public static let referenceKey = "references.cnss.cnssi-1253"

    /// A file the pages link to, relative to the output folder, and its path in the repository for the JSON.
    public struct Source: Sendable {
        public var title: String
        public var relativePath: String
        public var repositoryPath: String

        public init(title: String, relativePath: String, repositoryPath: String) {
            self.title = title
            self.relativePath = relativePath
            self.repositoryPath = repositoryPath
        }
    }

    public var table: CNSSIMappingTable
    /// The edition as written in the data folder name, such as `2022.12.22`.
    public var edition: String?
    public var sources: [Source]
    /// Where the generated pages are published; `{id}.md` under it is a code's page.
    public var baseURL: String
    public var controlURLTemplate: String

    public init(table: CNSSIMappingTable, edition: String?, sources: [Source] = [],
                baseURL: String = defaultBaseURL, controlURLTemplate: String = controlFreakTemplate) {
        self.table = table
        self.edition = edition
        self.sources = sources
        self.baseURL = baseURL.hasSuffix("/") ? String(baseURL.dropLast()) : baseURL
        self.controlURLTemplate = controlURLTemplate
    }

    /// The edition from a data folder name such as `cnssi-1253_2022.12.22_csv`.
    public static func edition(fromDataFolder name: String) -> String? {
        name.firstMatch(of: /\d{4}\.\d{2}\.\d{2}/).map { String($0.output) }
    }

    // MARK: Links

    /// An 800-53 control or enhancement with two-digit numbers, as Control Freak writes it: AC-2(1) → AC-02(01).
    public static func paddedID(_ control: String) -> String? {
        guard let match = control.uppercased().wholeMatch(of: /([A-Z]{2})-(\d{1,2})(?:\((\d{1,2})\))?/),
              let number = Int(match.2) else { return nil }
        var id = "\(match.1)-\(String(format: "%02d", number))"
        if let enhancement = match.3, let value = Int(enhancement) { id += "(\(String(format: "%02d", value)))" }
        return id
    }

    /// The web page for a control, or `nil` when it isn't an 800-53 control.
    public func controlURL(_ control: String) -> String? {
        var address = controlURLTemplate
        if address.contains("{paddedID}") {
            guard let padded = Self.paddedID(control) else { return nil }
            address = address.replacingOccurrences(of: "{paddedID}", with: padded)
        }
        return address.replacingOccurrences(of: "{id}", with: control)
    }

    public static func pageFilename(for code: CNSSICode) -> String { "\(code.rawValue).md" }

    public var codeURLTemplate: String { "\(baseURL)/{id}.md" }
    public var indexURL: String { "\(baseURL)/\(Self.indexFilename)" }

    // MARK: Output

    /// Every generated file, by name inside the output folder.
    public func files() throws -> [String: String] {
        var files = [Self.indexFilename: indexMarkdown, Self.jsonFilename: try json]
        for code in CNSSICode.allCases { files[Self.pageFilename(for: code)] = page(for: code) }
        return files
    }

    var indexMarkdown: String {
        var lines = header(title: "CNSSI-1253 cross-reference")
        lines += [
            "CNSSI-1253\(editionPhrase) selects NIST SP 800-53 Rev. 5 controls and enhancements separately for each security objective (confidentiality, integrity, availability) and impact level (low, moderate, high). mSCP rules record a rule's selections as `\(Self.referenceKey)` codes, such as `CH` for confidentiality high.",
            "",
            "Each code has its own page listing its controls; every control links to its page on [Control Freak](https://controlfreak.risk-redux.io). [`\(Self.jsonFilename)`](\(Self.jsonFilename)) holds the same cross-reference for tools.",
            "",
            "## Codes",
            "",
            "| Code | Objective | Impact | Controls |",
            "| --- | --- | --- | ---: |",
        ]
        for code in CNSSICode.allCases {
            lines.append("| [\(code.rawValue)](\(Self.pageFilename(for: code))) | \(code.objective.rawValue.capitalized) | \(code.level.rawValue.capitalized) | \(table.controls(for: code).count) |")
        }
        lines += [
            "",
            "## Uniform baselines",
            "",
            "The `cnssi-1253_low`, `cnssi-1253_moderate` and `cnssi-1253_high` baselines and tags categorize all three objectives at the same level, so they select every control of their three codes.",
            "",
            "| Baseline | Codes | Controls |",
            "| --- | --- | ---: |",
        ]
        for level in ImpactLevel.allCases.reversed() {
            let codes = SecurityObjective.allCases.map { CNSSICode(objective: $0, level: level) }
            let union = Set(codes.flatMap { table.controls(for: $0) })
            lines.append("| `\(level.tag)` | \(codes.map(codeLink).joined(separator: ", ")) | \(union.count) |")
        }
        lines += [
            "",
            "## Linking from ComplianceKit",
            "",
            "ComplianceKit links each reference kind with one address, in which `{id}` is replaced with the reference. These pages give every CNSSI-1253 code and every 800-53r5 control a stable address:",
            "",
            "| Key | Address |",
            "| --- | --- |",
            "| `ReferenceLinks.reference.cnssi-1253` | `\(codeURLTemplate)` |",
            "| `ReferenceLinks.reference.800-53r5` | `\(controlURLTemplate)` |",
            "| `ReferenceLinks.tag.cnssi-1253` | `\(indexURL)` |",
            "",
            "`{paddedID}` is an 800-53 control with two-digit numbers, such as `AC-2(1)` as `AC-02(01)`. On a Mac, an administrator can set the same keys with `defaults`, for example:",
            "",
            "```sh",
            "defaults write com.emkinter.ComplianceKit \"ReferenceLinks.reference.cnssi-1253\" -string \"\(codeURLTemplate)\"",
            "```",
            "",
            "## Controls",
            "",
            "Every control CNSSI-1253 selects, and the codes that select it.",
        ]
        for (family, controls) in families(table.controls.keys.sorted(by: CNSSIMappingTable.controlOrder)) {
            lines += ["", "### \(familyTitle(family))", "",
                      "| 800-53r5 | " + CNSSICode.allCases.map(codeLink).joined(separator: " | ") + " |",
                      "| --- |" + String(repeating: " :---: |", count: CNSSICode.allCases.count)]
            for control in controls {
                let codes = table.controls[control] ?? []
                lines.append("| \(controlLink(control)) | " + CNSSICode.allCases.map { codes.contains($0) ? "✓" : "" }.joined(separator: " | ") + " |")
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    func page(for code: CNSSICode) -> String {
        let controls = table.controls(for: code)
        let objective = code.objective.rawValue, level = code.level.rawValue
        var lines = header(title: "CNSSI-1253 \(code.rawValue): \(objective.capitalized) \(level.capitalized)")
        let sameObjective = CNSSICode.allCases.filter { $0.objective == code.objective && $0 != code }
        let sameLevel = CNSSICode.allCases.filter { $0.level == code.level && $0 != code }
        lines += [
            "The \(controls.count) NIST SP 800-53 Rev. 5 controls and enhancements CNSSI-1253\(editionPhrase) selects for a \(level) \(objective) impact. Rules that implement one of them list `\(code.rawValue)` under `\(Self.referenceKey)`.",
            "",
            "Each control links to its page on [Control Freak](https://controlfreak.risk-redux.io). *Also selected by* lists the other codes that select it.",
            "",
            "[All codes](\(Self.indexFilename)) · Other \(objective) levels: \(sameObjective.map(codeLink).joined(separator: ", ")) · Other objectives at \(level): \(sameLevel.map(codeLink).joined(separator: ", "))",
        ]
        for (family, familyControls) in families(controls) {
            lines += ["", "## \(familyTitle(family))", "", "| 800-53r5 | Also selected by |", "| --- | --- |"]
            for control in familyControls {
                let others = CNSSICode.allCases.filter { $0 != code && (table.controls[control] ?? []).contains($0) }
                lines.append("| \(controlLink(control)) | \(others.isEmpty ? "None" : others.map(codeLink).joined(separator: ", ")) |")
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    var json: String {
        get throws {
            let document = Document(
                document: "CNSSI-1253",
                edition: edition,
                referenceKey: Self.referenceKey,
                sources: sources.map(\.repositoryPath),
                linkTemplates: ["cnssi-1253": codeURLTemplate, "800-53r5": controlURLTemplate],
                codes: CNSSICode.allCases.map {
                    .init(code: $0.rawValue, objective: $0.objective.rawValue, impact: $0.level.rawValue,
                          url: codeURLTemplate.replacingOccurrences(of: "{id}", with: $0.rawValue),
                          controls: table.controls(for: $0))
                },
                controls: table.controls.keys.sorted(by: CNSSIMappingTable.controlOrder).map { control in
                    .init(id: control, paddedID: Self.paddedID(control), url: controlURL(control),
                          codes: CNSSICode.allCases.filter { (table.controls[control] ?? []).contains($0) }.map(\.rawValue))
                })
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            return String(decoding: try encoder.encode(document), as: UTF8.self) + "\n"
        }
    }

    private struct Document: Encodable {
        struct Code: Encodable { var code, objective, impact, url: String; var controls: [String] }
        struct Control: Encodable { var id: String; var paddedID, url: String?; var codes: [String] }
        var document: String
        var edition: String?
        var referenceKey: String
        var sources: [String]
        var linkTemplates: [String: String]
        var codes: [Code]
        var controls: [Control]
    }

    // MARK: Helpers

    private var editionPhrase: String {
        guard let edition, let date = Self.editionParser.date(from: edition) else { return "" }
        return " (\(Self.editionFormatter.string(from: date)))"
    }

    private func header(title: String) -> [String] {
        let generated = sources.map { "[\($0.title)](\($0.relativePath))" }.joined(separator: " and ")
        return ["# \(title)", "",
                "<!-- Generated by `swift run cnssi data crossref --write`. Do not edit by hand. -->", "",
                generated.isEmpty ? nil : "Generated from \(generated).",
                generated.isEmpty ? nil : ""].compactMap { $0 }
    }

    private func codeLink(_ code: CNSSICode) -> String { "[\(code.rawValue)](\(Self.pageFilename(for: code)))" }

    private func controlLink(_ control: String) -> String {
        controlURL(control).map { "[\(control)](\($0))" } ?? control
    }

    /// Controls grouped by family, keeping their order.
    private func families(_ controls: [String]) -> [(String, [String])] {
        var groups: [(String, [String])] = []
        for control in controls {
            let family = String(control.prefix { $0 != "-" })
            if groups.last?.0 == family { groups[groups.count - 1].1.append(control) } else { groups.append((family, [control])) }
        }
        return groups
    }

    private func familyTitle(_ family: String) -> String {
        Self.familyNames[family].map { "\(family): \($0)" } ?? family
    }

    static let familyNames = [
        "AC": "Access Control", "AT": "Awareness and Training", "AU": "Audit and Accountability",
        "CA": "Assessment, Authorization, and Monitoring", "CM": "Configuration Management",
        "CP": "Contingency Planning", "IA": "Identification and Authentication", "IR": "Incident Response",
        "MA": "Maintenance", "MP": "Media Protection", "PE": "Physical and Environmental Protection",
        "PL": "Planning", "PM": "Program Management", "PS": "Personnel Security",
        "PT": "PII Processing and Transparency", "RA": "Risk Assessment",
        "SA": "System and Services Acquisition", "SC": "System and Communications Protection",
        "SI": "System and Information Integrity", "SR": "Supply Chain Risk Management",
    ]

    private static let editionParser: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy.MM.dd"
        return formatter
    }()

    private static let editionFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "MMMM d, yyyy"
        return formatter
    }()

    /// The path from one folder to a file, such as `../../data/x.csv`.
    public static func relativePath(from folder: URL, to file: URL) -> String {
        let from = folder.standardizedFileURL.pathComponents, to = file.standardizedFileURL.pathComponents
        let shared = zip(from, to).prefix { $0 == $1 }.count
        return (Array(repeating: "..", count: from.count - shared) + to.dropFirst(shared)).joined(separator: "/")
    }
}
