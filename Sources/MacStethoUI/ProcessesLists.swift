import MacStethoScreens
import SwiftUI

/// The list of the view chosen, under its column names. Rows only pick; nothing here acts on a process.
struct ProcessesList: View {
    let content: ProcessesPageContent
    let send: (Command) -> Void

    var body: some View {
        VStack(spacing: Theme.Space.small) {
            if let message = content.emptyMessage {
                Text(message)
                    .type(.body, 14)
                    .foregroundStyle(Theme.Palette.textMute)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, Theme.Space.xlarge)
            } else {
                header
                Scrolling { rows }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .card()
    }

    // MARK: Column names

    @ViewBuilder private var header: some View {
        switch content.view {
        case .byApp:
            HStack(spacing: Theme.Space.medium) {
                columnName(.name, width: nil, label: "App")
                columnName(.processor, width: Column.processor)
                columnName(.memory, width: Column.memory)
            }
        case .all:
            HStack(spacing: Theme.Space.medium) {
                columnName(.name, width: nil)
                columnName(.processor, width: Column.processor)
                columnName(.memory, width: Column.memory)
                columnName(.since, width: Column.since)
            }
        case .ports:
            HStack(spacing: Theme.Space.medium) {
                headerText("Port", width: Column.port)
                headerText("Process", width: nil)
                headerText("Running since", width: Column.since)
            }
        }
    }

    private func columnName(_ sort: ProcessesSort, width: CGFloat?, label: String? = nil) -> some View {
        let isOn = content.sort == sort
        return Button {
            send(.processesSort(sort))
        } label: {
            headerText(label ?? sort.rawValue, width: width, isOn: isOn)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Sort by \(sort.rawValue)")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func headerText(_ text: String, width: CGFloat?, isOn: Bool = false) -> some View {
        Text(text)
            .type(.body, 12, isOn ? 700 : 500)
            .foregroundStyle(isOn ? Theme.Palette.textBright : Theme.Palette.textMute)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: width == nil ? .leading : .trailing)
            .frame(width: width, alignment: .trailing)
    }

    // MARK: Rows

    @ViewBuilder private var rows: some View {
        switch content.view {
        case .byApp:
            VStack(spacing: 0) {
                ForEach(content.groups) { group in groupRows(group) }
            }
        case .all:
            VStack(spacing: 0) {
                ForEach(content.rows) { row in processLine(row, indent: false) }
            }
        case .ports:
            VStack(spacing: 0) {
                ForEach(content.ports) { port in
                    PortLine(row: port, isSelected: port.processKey == content.selected) {
                        send(.processesPick(port.processKey))
                    }
                }
            }
        }
    }

    @ViewBuilder private func groupRows(_ group: ProcessesPageContent.Group) -> some View {
        GroupLine(group: group) { send(.toggleProcessGroup(group.id)) }
        if group.isOpen {
            ForEach(group.children) { row in processLine(row, indent: true) }
            if let more = group.moreNote {
                Text(more)
                    .type(.body, 12)
                    .foregroundStyle(Theme.Palette.textMute)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, Theme.Space.xxlarge)
                    .padding(.vertical, Theme.Space.xsmall)
            }
        }
    }

    private func processLine(_ row: ProcessesPageContent.Row, indent: Bool) -> some View {
        ProcessLine(
            row: row, showsSince: content.view == .all, indent: indent, isSelected: row.id == content.selected
        ) {
            send(.processesPick(row.id))
        }
    }
}

/// Widths of the figure columns, shared by the header and the rows so they line up.
enum Column {
    static let processor: CGFloat = 78
    static let memory: CGFloat = 86
    static let since: CGFloat = 110
    static let port: CGFloat = 64
}

/// An app, macOS or another group, with its processes summed. Pressing it opens or closes the group.
private struct GroupLine: View {
    let group: ProcessesPageContent.Group
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(spacing: Theme.Space.medium) {
                Image(systemName: group.isOpen ? "chevron.down" : "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.Palette.textMute)
                    .frame(width: 14)
                    .accessibilityHidden(true)
                names(group.name, group.note)
                figure(group.processor, width: Column.processor)
                figure(group.memory, width: Column.memory)
            }
            .padding(.horizontal, Theme.Space.medium)
            .padding(.vertical, Theme.Space.small)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(group.name), \(group.note), processor \(group.processor), memory \(group.memory)")
        .accessibilityValue(group.isOpen ? "open" : "closed")
    }
}

/// One process of the All list, or one helper under an app.
private struct ProcessLine: View {
    let row: ProcessesPageContent.Row
    let showsSince: Bool
    let indent: Bool
    let isSelected: Bool
    let pick: () -> Void

    var body: some View {
        Button(action: pick) {
            HStack(spacing: Theme.Space.medium) {
                names(row.name, row.note)
                figure(row.processor, width: Column.processor)
                figure(row.memory, width: Column.memory)
                if showsSince { figure(row.since, width: Column.since) }
            }
            .padding(.leading, indent ? Theme.Space.xxlarge : Theme.Space.medium)
            .padding(.trailing, Theme.Space.medium)
            .padding(.vertical, Theme.Space.small)
            .selected(isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(row.name), \(row.note), processor \(row.processor), memory \(row.memory), since \(row.since)"
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// One port of the Ports list, with the process that listens.
private struct PortLine: View {
    let row: ProcessesPageContent.PortRow
    let isSelected: Bool
    let pick: () -> Void

    var body: some View {
        Button(action: pick) {
            HStack(spacing: Theme.Space.medium) {
                Text(String(row.port))
                    .type(.body, 14, 600)
                    .foregroundStyle(Theme.Palette.textBright)
                    .frame(width: Column.port, alignment: .trailing)
                names(row.name, row.note)
                figure(row.since, width: Column.since)
            }
            .padding(.horizontal, Theme.Space.medium)
            .padding(.vertical, Theme.Space.small)
            .selected(isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Port \(row.port), \(row.name), \(row.note), since \(row.since)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A name with what it belongs to under it, filling the row's free width.
@MainActor private func names(_ name: String, _ note: String) -> some View {
    VStack(alignment: .leading, spacing: Theme.Space.xsmall) {
        Text(name).type(.body, 14, 600).foregroundStyle(Theme.Palette.textBright).lineLimit(1)
        if !note.isEmpty { Text(note).type(.body, 12).foregroundStyle(Theme.Palette.textMute).lineLimit(1) }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
}

/// A figure of a column. "not shown" is drawn quieter than a number.
@MainActor private func figure(_ text: String, width: CGFloat) -> some View {
    // The page content says "not shown" for a figure the Mac did not give.
    let isMissing = text == "not shown"
    return Text(text)
        .type(.body, 13, isMissing ? 400 : 600)
        .foregroundStyle(isMissing ? Theme.Palette.textMute : Theme.Palette.text)
        .lineLimit(1)
        .frame(width: width, alignment: .trailing)
}

extension View {
    /// The wash and outline of the row picked.
    fileprivate func selected(_ isSelected: Bool) -> some View {
        background(
            isSelected ? Theme.Palette.surface : .clear, in: RoundedRectangle(cornerRadius: Theme.Radius.medium)
        )
        .overlay {
            if isSelected { RoundedRectangle(cornerRadius: Theme.Radius.medium).strokeBorder(Theme.Palette.text) }
        }
        .contentShape(Rectangle())
    }
}
