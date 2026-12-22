/// One line of the shareable report: a label and what follows it.
///
/// Its texts are `StaticString`, so the compiler refuses anything built while the app runs,
/// and no private name can get into a line.
public struct ReportLine: Equatable, Sendable {
    /// One piece of a line, after the label.
    public enum Part: Equatable, Sendable {
        /// Words typed into the code.
        case words(StaticString)
        /// A number of bytes, said as whole gigabytes rounded this way.
        case gigabytes(Double, FloatingPointRoundingRule)
        /// A percent, said as a whole number.
        case percent(Double)
        /// A count, said in digits.
        case count(Int)
        /// A number of bytes of memory, said as whole gigabytes of 1,073,741,824 bytes.
        case memoryGigabytes(Double, FloatingPointRoundingRule)
        /// A number of bytes, said as gigabytes with one decimal, counted as 1,000,000,000 bytes.
        case decimalGigabytes(Double)
        /// A rate in bytes per second, said as megabytes per second with one decimal, counted as 1,000,000 bytes.
        case megabytesPerSecond(Double)

        /// Whether two parts say the same.
        public static func == (lhs: Part, rhs: Part) -> Bool {
            switch (lhs, rhs) {
            case (.words(let left), .words(let right)):
                "\(left)" == "\(right)"
            case (.gigabytes(let left, let leftRule), .gigabytes(let right, let rightRule)):
                left == right && leftRule == rightRule
            case (.percent(let left), .percent(let right)):
                left == right
            case (.count(let left), .count(let right)):
                left == right
            case (.memoryGigabytes(let left, let leftRule), .memoryGigabytes(let right, let rightRule)):
                left == right && leftRule == rightRule
            case (.decimalGigabytes(let left), .decimalGigabytes(let right)):
                left == right
            case (.megabytesPerSecond(let left), .megabytesPerSecond(let right)):
                left == right
            default:
                false
            }
        }
    }

    /// What the line is about.
    public let label: StaticString
    /// What it says, in order.
    public let parts: [Part]

    /// A line from its label and parts.
    public init(label: StaticString, parts: [Part]) {
        self.label = label
        self.parts = parts
    }

    /// Whether two lines say the same.
    public static func == (lhs: ReportLine, rhs: ReportLine) -> Bool {
        "\(lhs.label)" == "\(rhs.label)" && lhs.parts == rhs.parts
    }
}
