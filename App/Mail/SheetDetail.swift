import AppKit
import Chrome
import Core
import Design
import Mail
import Shell
import SwiftUI

struct SheetHead: View {
    @Environment(\.appearance) private var appearance
    let card: OpenMessage

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: card.summary.subject.isEmpty ? appearance.string("mail.row.noSubject") : card.summary.subject)
                .font(.face(Tokens.TextStyle.title.size, weight: Tokens.Weight.medium))
                .tracking(CGFloat(Tokens.TextStyle.title.tracking * Tokens.TextStyle.title.size))
                .lineHeight(Tokens.TextStyle.title.lineHeight, size: Tokens.TextStyle.title.size)
                .lineLimit(SheetValues.overviewTitleLines)
                .fixedSize(horizontal: false, vertical: true)
            if card.hasConversation {
                Text(verbatim: appearance.format("mail.read.conversation", Format.number(card.conversation.count)))
                    .font(.face(Tokens.TextSize.small))
                    .foregroundStyle(appearance.color(\.sheetInkTertiary))
                    .padding(.top, CGFloat(Tokens.Spacing.step4))
            }
        }
        .padding(.top, CGFloat(Tokens.Spacing.step16))
        .padding(.bottom, CGFloat(Tokens.Spacing.step8))
        .modifier(MessagePaper(top: true))
    }
}

private struct MessagePaper: ViewModifier {
    @Environment(\.appearance) private var appearance
    let top: Bool
    var inset = true

    func body(content: Content) -> some View {
        let radius = CGFloat(Tokens.Radius.row)
        content
            .padding(.horizontal, inset ? CGFloat(Tokens.Spacing.step8) : 0)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(appearance.color(\.sheetInk))
            .background(UnevenRoundedRectangle(topLeadingRadius: top ? radius : 0, bottomLeadingRadius: top ? 0 : radius,
                                               bottomTrailingRadius: top ? 0 : radius, topTrailingRadius: top ? radius : 0)
                .fill(appearance.color(\.sheet)))
            .environment(\.colorScheme, .light)
            .textSelection(.enabled)
            .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
    }
}

struct SheetDetail: View {
    @Environment(\.appearance) private var appearance
    let session: AppSession
    let card: OpenMessage

    private var loadImages: Bool { session.settings.loadImages(card.connector) }

    var body: some View {
        let items = session.inbox.thread(card.id)
        VStack(alignment: .leading, spacing: 0) {
            if let list = card.listNotice {
                Notice(kind: .warning, title: appearance.text("mail.list.banner"), text: nil, onSheet: true, placement: .sheet,
                       glyph: { Glyph(.envelope) },
                       actions: { listAction(list) })
            }
            if card.remoteImagesBlocked(loadRemote: loadImages) {
                Notice(kind: .warning, title: appearance.text("mail.read.images.title"), text: appearance.text("mail.read.images.text"), onSheet: true,
                       placement: .sheet, glyph: { Glyph(.alert) },
                       actions: { TextButton(label: appearance.text("mail.action.loadImages"), kind: .sheet) { session.inbox.allowRemoteImages(card.id) } })
            }
            if card.bodyFailed {
                Notice(kind: .failure, title: appearance.text("mail.failure.read"), text: nil, onSheet: true, placement: .sheet,
                       glyph: { Glyph(.alert) },
                       actions: { TextButton(label: appearance.text("mail.list.failed.act"), kind: .sheet) { session.inbox.retryBody(card.id) } })
            }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    ThreadItemRow(session: session, card: card, item: item, first: index == 0, last: index == items.count - 1)
                }
            }
            .padding(.horizontal, CGFloat(Tokens.Spacing.step8))
        }
        .padding(.bottom, CGFloat(Tokens.Spacing.step24))
        .modifier(MessagePaper(top: false, inset: false))
        .padding(.bottom, CGFloat(Tokens.Spacing.step8))
    }

    @ViewBuilder
    private func listAction(_ list: ListUnsubscribe) -> some View {
        if list.unsubscribes {
            ConfirmPill(label: appearance.text("mail.list.unsubscribe"), question: appearance.text("mail.list.unsubscribeQuestion"),
                        yes: appearance.text("mail.list.unsubscribe"), no: appearance.text("confirm.no"),
                        holdHint: Text(verbatim: appearance.format("text.common.holdTo", appearance.string("mail.list.unsubscribe"))),
                        showsProgress: false,
                        onYes: {
                Task {
                    if let page = await session.inbox.unsubscribe(card.id) { NSWorkspace.shared.open(page) }
                }
            })
        } else if let page = list.web {
            TextButton(label: appearance.text("mail.list.website"), kind: .sheet) { NSWorkspace.shared.open(page) }
        }
    }
}
