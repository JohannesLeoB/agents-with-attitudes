import AppKit
import Assistant
import Chrome
import Core
import SwiftUI
import UniformTypeIdentifiers

struct AssistantDropModifier: ViewModifier {
    let session: AppSession
    @State private var over = false

    private var files: Bool { session.assistantFiles && !session.assistantOff }

    func body(content: Content) -> some View {
        let chat = session.chat
        content
            .onDrop(of: AssistantDrop.types, isTargeted: $over) { providers in
                guard !session.assistantOff else { return false }
                for provider in providers {
                    if provider.hasItemConformingToTypeIdentifier(UTType.json.identifier),
                       !provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                        _ = provider.loadDataRepresentation(for: .json) { data, _ in
                            guard let data else { return }
                            Task { @MainActor in
                                for mention in session.dropped(data) { chat.mention(mention) }
                            }
                        }
                    } else if files {
                        AssistantDrop.load(provider, into: chat)
                    }
                }
                return true
            }
            .dropMark(over && !session.assistantOff ? .onto : nil, axis: .none)
    }
}

extension View {
    func assistantDrop(_ session: AppSession) -> some View {
        modifier(AssistantDropModifier(session: session))
    }
}
