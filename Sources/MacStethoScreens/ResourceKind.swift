import MacStethoCore

/// The two areas that have a page of their own and a list of processes.
enum ResourceKind {
    case processor, memory

    var checkID: String { self == .processor ? "processor" : "memory" }
    var area: Area { self == .processor ? .processor : .memory }
    var noun: String { checkID }
}
