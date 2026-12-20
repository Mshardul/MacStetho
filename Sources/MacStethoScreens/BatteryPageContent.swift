import Foundation
import MacStethoCore

/// What the Battery page shows.
public struct BatteryPageContent: Equatable, Sendable {
    /// Where the page is.
    public enum State: Equatable, Sendable {
        case ready
        case checking
    }

    /// One tile.
    public struct Tile: Equatable, Sendable {
        /// The tile's name.
        public let label: String
        /// The figure, or why there is none.
        public let value: String
        /// The line under the figure.
        public let note: String
        /// How the figure is coloured.
        public let tone: ResourcePageContent.Tone
        /// A tile.
        public init(label: String, value: String, note: String, tone: ResourcePageContent.Tone = .normal) {
            self.label = label
            self.value = value
            self.note = note
            self.tone = tone
        }
    }

    /// One energy row.
    public struct EnergyRow: Equatable, Sendable, Identifiable {
        /// The owning app or executable name.
        public let id: String
        /// The name shown.
        public let name: String
        /// The line under the name.
        public let note: String
        /// High, Medium or Low.
        public let rank: String
        /// Share of the top app, from 0 to 100.
        public let percent: Double
        /// How the row is coloured.
        public let tone: ResourcePageContent.Tone
        /// An energy row.
        public init(
            id: String, name: String, note: String, rank: String, percent: Double,
            tone: ResourcePageContent.Tone = .normal
        ) {
            self.id = id
            self.name = name
            self.note = note
            self.rank = rank
            self.percent = percent
            self.tone = tone
        }
    }

    /// Where the page is.
    public let state: State
    /// The window title.
    public let title: String
    /// The line under the title.
    public let subtitle: String
    /// Capacity, cycles and charge limit.
    public let tiles: [Tile]
    /// The capacity graph.
    public let capacityGraph: TrendGraph
    /// Today's charge graph.
    public let chargeGraph: TrendGraph
    /// Whether the graphs are shown.
    public let showGraphs: Bool
    /// Whether Today's charge is the graph on show.
    public let showingCharge: Bool
    /// Apps using the most energy.
    public let energy: [EnergyRow]
    /// A note about energy that could not be read.
    public let energyNotice: String?
    /// Apps keeping the Mac awake.
    public let sleep: [ResourcePageContent.Fact]
    /// The empty or failed sleep line.
    public let sleepEmpty: String?
    /// Bluetooth device batteries.
    public let devices: [ResourcePageContent.Fact]
    /// The empty or failed Bluetooth line.
    public let devicesEmpty: String?
    /// The doctor's advice.
    public let advice: ResourcePageContent.Advice
    /// The picked energy row.
    public let selected: String?
    /// The panel for the picked row.
    public let detail: ResourcePageContent.Detail?
    /// Why health could not be checked.
    public let healthFailed: String?
    /// The doctor's face.
    public let mood: Mood
    /// Whether a checkup is still needed for the health tiles.
    public let needsCheck: Bool

    /// The page from its parts.
    public init(
        state: State, title: String, subtitle: String, tiles: [Tile], capacityGraph: TrendGraph,
        chargeGraph: TrendGraph, showGraphs: Bool, showingCharge: Bool, energy: [EnergyRow],
        energyNotice: String?, sleep: [ResourcePageContent.Fact], sleepEmpty: String?,
        devices: [ResourcePageContent.Fact], devicesEmpty: String?, advice: ResourcePageContent.Advice,
        selected: String?, detail: ResourcePageContent.Detail?, healthFailed: String?, mood: Mood = .content,
        needsCheck: Bool = false
    ) {
        self.state = state
        self.title = title
        self.subtitle = subtitle
        self.tiles = tiles
        self.capacityGraph = capacityGraph
        self.chargeGraph = chargeGraph
        self.showGraphs = showGraphs
        self.showingCharge = showingCharge
        self.energy = energy
        self.energyNotice = energyNotice
        self.sleep = sleep
        self.sleepEmpty = sleepEmpty
        self.devices = devices
        self.devicesEmpty = devicesEmpty
        self.advice = advice
        self.selected = selected
        self.detail = detail
        self.healthFailed = healthFailed
        self.mood = mood
        self.needsCheck = needsCheck
    }

    /// Before anything is known.
    public static let empty = BatteryPageContent(
        state: .ready, title: "Battery", subtitle: "", tiles: [],
        capacityGraph: TrendGraph(
            title: "", yLabels: [], dots: [], emptyMessage: nil),
        chargeGraph: TrendGraph(title: "", yLabels: [], dots: [], emptyMessage: nil), showGraphs: false,
        showingCharge: false, energy: [], energyNotice: nil, sleep: [], sleepEmpty: nil, devices: [],
        devicesEmpty: nil, advice: ResourcePageContent.Advice(title: "Battery", text: ""), selected: nil,
        detail: nil, healthFailed: nil, mood: .content, needsCheck: true)
}
