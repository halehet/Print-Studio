import Foundation

/// Reads capabilities from the installed Epson PPD without changing the printer configuration.
struct P700Driver {
    let isCompatible: Bool
    private let choices: [String: Set<String>]

    init(contents: String) {
        isCompatible = contents.contains("*ModelName: \"EPSON SC-P700 Series\"")
            && contents.contains("*EPIJ_CMat 3/")
            && contents.contains("*EPIJ_Medi ")
        var parsed: [String: Set<String>] = [:]
        for line in contents.split(separator: "\n") where line.hasPrefix("*") {
            guard let space = line.firstIndex(of: " ") else { continue }
            let key = String(line[line.index(after: line.startIndex)..<space])
            guard key == "PageSize" || key.hasPrefix("EPIJ_") else { continue }
            let remainder = line[line.index(after: space)...]
            let value = String(remainder.prefix { $0 != "/" && $0 != ":" && !$0.isWhitespace })
            if !value.isEmpty { parsed[key, default: []].insert(value) }
        }
        choices = parsed
    }

    static func load(queue: String) -> P700Driver? {
        guard !queue.isEmpty, !queue.contains("/") else { return nil }
        let url = URL(fileURLWithPath: "/etc/cups/ppd").appendingPathComponent(queue + ".ppd")
        guard let contents = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        return P700Driver(contents: contents)
    }

    func supports(option: String, value: String) -> Bool {
        choices[option]?.contains(value) == true
    }

    func validate(options: [(String, String)]) throws {
        guard isCompatible else {
            throw PipelineError.failed("The selected queue needs the Epson P700 driver.")
        }
        for (key, value) in options where key != "print-scaling" {
            guard supports(option: key, value: value) else {
                throw PipelineError.failed("The installed P700 driver does not support \(key)=\(value). Check the paper and print settings.")
            }
        }
    }
}
