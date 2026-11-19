import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct AssistantActivities: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    let activities: [TurnActivity]

    private var summary: String {
        var parts = [appearance.count("shell.assistantActivities.running", activities.count)]
        if let seconds = ActivityEngine.seconds(activities) { parts.append(time(seconds)) }
        let failed = activities.filter(\.failed).count
        if failed > 0 { parts.append(appearance.count("shell.assistantActivities.failed", failed)) }
        let topics = ActivityEngine.topics(activities)
        if !topics.isEmpty {
            let shown = topics.prefix(Tokens.Count.activityTopics).joined(separator: ", ")
            parts.append(topics.count > Tokens.Count.activityTopics ? appearance.format("shell.join.more", shown) : shown)
        }
        return parts.dropFirst().reduce(parts[0]) { appearance.format("shell.join.pair", $0, $1) }
    }

    private var rows: [StepTimeline.Step] {
        activities.enumerated().map { index, activity in
            let state: StepTimeline.State = switch activity.state {
            case .done: .done
            case .running: .running
            case .failed: .failed
            }
            return StepTimeline.Step(id: index, name: activity.name, detail: activity.detail, state: state, time: activity.seconds.map(time))
        }
    }

    var body: some View {
        StepTimeline(steps: rows, summary: summary, showHelp: appearance.string("shell.assistantActivities.show"),
                     hideHelp: appearance.string("shell.assistantActivities.hide"), ink: surface.ink, field: surface.field, hot: surface.hot)
    }

    private func time(_ seconds: Double) -> String {
        appearance.format("shell.assistantActivities.seconds", seconds.formatted(.number.precision(.fractionLength(1)).locale(appearance.locale)))
    }
}

struct AssistantCitations: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.assistantSurface) private var surface
    @Environment(\.session) private var session
    let sources: [CitedSource]
    @Binding var open: Bool
    @Binding var lit: Int?

    var body: some View {
        CitedSources(sources: sources.map { CitedSources.Source(number: $0.number, title: $0.title, short: $0.short, detail: $0.detail) },
                     title: appearance.count("shell.assistantSources.count", sources.count),
                     showHelp: appearance.string("shell.assistantSources.show"), hideHelp: appearance.string("shell.assistantSources.hide"),
                     ink: surface.ink, field: surface.field, hot: surface.hot, open: $open, lit: $lit, pick: pick)
    }

    private func pick(_ number: Int) {
        guard let source = sources.first(where: { $0.number == number }) else { return }
        switch source.place {
        case .web(let address):
            if let url = URL(string: address) { NSWorkspace.shared.open(url) }
        case .file(let file):
            session?.preview(file)
        }
    }
}

struct AssistantSuggestions: View {
    @Environment(\.assistantSurface) private var surface
    let suggestions: [String]
    let ask: (String) -> Void

    var body: some View {
        ChipWrapLayout(gap: CGFloat(Tokens.Spacing.step6)) {
            ForEach(Array(suggestions.enumerated()), id: \.offset) { _, suggestion in
                SuggestionChip(label: suggestion, ink: surface.ink) { ask(suggestion) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
