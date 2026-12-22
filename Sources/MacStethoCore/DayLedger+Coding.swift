import Foundation

extension DayLedger: Codable {
    private enum CodingKeys: String, CodingKey {
        case processReadInterval
        case calendarIdentifier
        case timeZoneIdentifier
        case dayStart
        case processes
        case interfaceReceivedBaseline
        case interfaceSentBaseline
        case interfaceReceivedToday
        case interfaceSentToday
        case sawInterfaceSample
        case appSampleTimes
        case pauses
        case recordingOff
    }

    /// Restores a ledger saved by `DayLedgerFile`.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let interval = try values.decode(Duration.self, forKey: .processReadInterval)
        self.init(processReadInterval: interval, calendar: try Self.calendar(from: values))
        dayStart = try values.decodeIfPresent(Date.self, forKey: .dayStart)
        processes = try values.decode([ProcessKey: ProcessTally].self, forKey: .processes)
        interfaceReceivedBaseline = try values.decodeIfPresent(UInt64.self, forKey: .interfaceReceivedBaseline)
        interfaceSentBaseline = try values.decodeIfPresent(UInt64.self, forKey: .interfaceSentBaseline)
        interfaceReceivedToday = try values.decode(UInt64.self, forKey: .interfaceReceivedToday)
        interfaceSentToday = try values.decode(UInt64.self, forKey: .interfaceSentToday)
        sawInterfaceSample = try values.decode(Bool.self, forKey: .sawInterfaceSample)
        appSampleTimes = try values.decode([Date].self, forKey: .appSampleTimes)
        pauses = try values.decode([ClosedRange<Date>].self, forKey: .pauses)
        recordingOff = try values.decode([ClosedRange<Date>].self, forKey: .recordingOff)
    }

    /// Writes the ledger for `DayLedgerFile`. Names stay in this private file.
    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(processReadInterval, forKey: .processReadInterval)
        try values.encode(calendar.identifier, forKey: .calendarIdentifier)
        try values.encode(calendar.timeZone.identifier, forKey: .timeZoneIdentifier)
        try values.encodeIfPresent(dayStart, forKey: .dayStart)
        try values.encode(processes, forKey: .processes)
        try values.encodeIfPresent(interfaceReceivedBaseline, forKey: .interfaceReceivedBaseline)
        try values.encodeIfPresent(interfaceSentBaseline, forKey: .interfaceSentBaseline)
        try values.encode(interfaceReceivedToday, forKey: .interfaceReceivedToday)
        try values.encode(interfaceSentToday, forKey: .interfaceSentToday)
        try values.encode(sawInterfaceSample, forKey: .sawInterfaceSample)
        try values.encode(appSampleTimes, forKey: .appSampleTimes)
        try values.encode(pauses, forKey: .pauses)
        try values.encode(recordingOff, forKey: .recordingOff)
    }

    private static func calendar(from values: KeyedDecodingContainer<CodingKeys>) throws -> Calendar {
        let identifier = try values.decode(Calendar.Identifier.self, forKey: .calendarIdentifier)
        var calendar = Calendar(identifier: identifier)
        let zone = try values.decode(String.self, forKey: .timeZoneIdentifier)
        calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
        return calendar
    }
}
