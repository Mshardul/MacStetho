import Foundation
import MacStethoCore

/// Parses `nettop` CSV into process ids and byte counts. Names are ignored. A line that is not UTF-8 is skipped.
enum NettopParser {
    /// Samples from one `nettop` run. Header and unreadable lines are left out.
    static func samples(from data: Data) -> [AppTrafficSample] {
        parse(data).samples
    }

    /// Samples and whether a `bytes_in` / `bytes_out` header was found.
    static func parse(_ data: Data) -> NettopParse {
        var header: Header?
        var samples: [AppTrafficSample] = []
        for line in lines(in: data) {
            guard let text = String(data: line, encoding: .utf8) else { continue }
            let columns = fields(in: text)
            guard !columns.isEmpty else { continue }
            if header == nil, let found = Header(columns: columns) {
                header = found
                continue
            }
            guard let header, let sample = sample(columns: columns, header: header) else { continue }
            samples.append(sample)
        }
        return NettopParse(samples: samples, recognisedHeader: header != nil)
    }

    /// Splits on newline bytes so a non-UTF-8 line can be skipped without losing the rest.
    private static func lines(in data: Data) -> [Data] {
        var lines: [Data] = []
        var start = data.startIndex
        for index in data.indices where data[index] == 0x0A {
            lines.append(Data(data[start..<index]))
            start = data.index(after: index)
        }
        if start < data.endIndex { lines.append(Data(data[start...])) }
        return lines
    }

    private static func fields(in text: String) -> [String] {
        // A comma inside double quotes belongs to the name, so it must not move the byte columns.
        var columns: [String] = []
        var current = ""
        var quoted = false
        for character in text.trimmingCharacters(in: .whitespacesAndNewlines) {
            if character == "\"" {
                quoted.toggle()
            } else if character == ",", !quoted {
                columns.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            } else {
                current.append(character)
            }
        }
        columns.append(current.trimmingCharacters(in: .whitespaces))
        return columns
    }

    private static func sample(columns: [String], header: Header) -> AppTrafficSample? {
        guard columns.count > max(header.pidColumn, header.bytesIn, header.bytesOut),
            let pid = pid(from: columns[header.pidColumn]),
            let received = UInt64(columns[header.bytesIn]),
            let sent = UInt64(columns[header.bytesOut])
        else { return nil }
        return AppTrafficSample(pid: pid, receivedBytes: received, sentBytes: sent)
    }

    /// The process id at the end of `name.pid`, or a bare pid. The name is not kept.
    private static func pid(from field: String) -> Int32? {
        if let value = Int32(field) { return value }
        guard let dot = field.lastIndex(of: ".") else { return nil }
        return Int32(field[field.index(after: dot)...])
    }
}

/// One parsed `nettop` run. No header means the text could not be read as a sample.
struct NettopParse {
    var samples: [AppTrafficSample]
    var recognisedHeader: Bool
}

/// Column positions from the `nettop` header. Names are not a kept column.
private struct Header {
    let pidColumn: Int
    let bytesIn: Int
    let bytesOut: Int

    init?(columns: [String]) {
        let lowered = columns.map { $0.lowercased() }
        guard let bytesIn = lowered.firstIndex(of: "bytes_in"),
            let bytesOut = lowered.firstIndex(of: "bytes_out")
        else { return nil }
        pidColumn = columns.firstIndex(of: "") ?? 0
        self.bytesIn = bytesIn
        self.bytesOut = bytesOut
    }
}
