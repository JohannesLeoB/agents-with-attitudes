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
            let state: StepTimeline.Phase = switch activity.state {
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
