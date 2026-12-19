import MacStethoScreens
import SwiftUI

/// A line of saved checkups, with its values down the left, its times along the bottom and, when it has no line,
/// a message over the faded frame.
struct TrendGraphView: View {
    let graph: TrendGraph

    private let plotHeight: CGFloat = 92
    private let labelWidth: CGFloat = 48
    private let spacePerTime: CGFloat = 90

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.small) {
            Text(graph.title).type(.display, 14, 700).foregroundStyle(Theme.Palette.textBright)
            HStack(alignment: .top, spacing: Theme.Space.small) {
                values
                VStack(spacing: Theme.Space.xsmall) {
                    plot
                    times
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(graph.title)
        .accessibilityValue(graph.emptyMessage ?? "\(graph.dots.count) checkups drawn")
    }

    private var isEmpty: Bool { graph.emptyMessage != nil }

    /// The numbers beside the grid lines.
    private var values: some View {
        ZStack(alignment: .topTrailing) {
            ForEach(Array(graph.yLabels.enumerated()), id: \.offset) { index, label in
                Text(label)
                    .type(.body, 12)
                    .foregroundStyle(Theme.Palette.textMute)
                    .offset(y: step(index) - 7)
            }
        }
        .frame(width: labelWidth, height: plotHeight, alignment: .topTrailing)
        .opacity(isEmpty ? 0.5 : 1)
    }

    private func step(_ index: Int) -> CGFloat {
        graph.yLabels.count > 1 ? plotHeight * CGFloat(index) / CGFloat(graph.yLabels.count - 1) : 0
    }

    private var plot: some View {
        ZStack {
            GeometryReader { proxy in
                grid(width: proxy.size.width).opacity(isEmpty ? 0.3 : 1)
                line(width: proxy.size.width)
            }
            if let message = graph.emptyMessage {
                Text(message)
                    .type(.body, 13, 600)
                    .foregroundStyle(Theme.Palette.textBright)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, Theme.Space.large)
            }
        }
        .frame(height: plotHeight)
    }

    private func grid(width: CGFloat) -> some View {
        Path { path in
            for index in graph.yLabels.indices {
                path.move(to: CGPoint(x: 0, y: step(index)))
                path.addLine(to: CGPoint(x: width, y: step(index)))
            }
        }
        .stroke(Theme.Palette.lineSoft)
    }

    @ViewBuilder private func line(width: CGFloat) -> some View {
        let points = place(graph.dots, width: width)
        if points.count > 1 {
            Path { path in
                path.move(to: points[0])
                for point in points.dropFirst() { path.addLine(to: point) }
            }
            .stroke(Theme.Palette.healthy, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        }
        ForEach(Array(points.enumerated()), id: \.offset) { _, point in
            Circle().fill(Theme.Palette.healthy).frame(width: 6, height: 6).position(point)
        }
    }

    /// Where each dot goes: along the width by its date, up the height by its fraction.
    private func place(_ dots: [TrendGraph.Dot], width: CGFloat) -> [CGPoint] {
        guard let first = dots.first?.date, let last = dots.last?.date else { return [] }
        let span = last.timeIntervalSince(first)
        return dots.map { dot in
            let across = span > 0 ? CGFloat(dot.date.timeIntervalSince(first) / span) : 0.5
            return CGPoint(x: across * width, y: plotHeight * (1 - CGFloat(min(max(dot.fraction, 0), 1))))
        }
    }

    /// Times along the bottom, about one for every 90 points of width, so a wide window shows more.
    private var times: some View {
        GeometryReader { proxy in
            let labels = graph.timeLabels(count: max(Int(proxy.size.width / spacePerTime), 1))
            HStack(spacing: 0) {
                ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
                    if index > 0 { Spacer(minLength: 0) }
                    Text(label).type(.body, 12).foregroundStyle(Theme.Palette.textMute)
                }
            }
        }
        .frame(height: 16)
    }
}
