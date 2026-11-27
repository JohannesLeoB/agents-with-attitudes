import AppKit
import Assistant
import Chrome
import Core
import Design
import Shell
import SwiftUI

struct Frame: View {
    let session: AppSession
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.locale) private var locale
    @State private var track = BlobTrack()
    @State private var growthStart: CGRect?
    @State private var growth = 1.0
    @State private var grown = 0

    private var desk: DeskState { session.desk }

    private var appearance: Appearance {
        Appearance(dark: scheme == .dark, still: reduce, tempo: Appearance.tempo(session.settings.gait))
    }

    var body: some View {
        let appearance = appearance
        let measure = desk.measure
        let shut = session.lock.phase.shut
        let menu = desk.mode == .menu
        ZStack {
            GeometryReader { proxy in
                ZStack(alignment: .topLeading) {
                    appearance.color(\.ground)
                    lanes(appearance)
                        .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                        .mask {
                            if let growthStart {
                                GrowingSurface(progress: growth, start: growthStart)
                            } else if session.assistantGrowth != grown && !appearance.still && !track.frame.isEmpty {
                                GrowingSurface(progress: 0, start: track.frame)
                            } else {
                                Rectangle()
                            }
                        }
                        .underMenu(menu)
                        .zIndex(Double(Tokens.Layer.lane))
                    handles(appearance)
                        .underMenu(menu)
                        .zIndex(Double(Tokens.Layer.handle))
                    SyncButton(face: Initials.avatar(code: session.settings.profile.code, name: session.settings.profile.name),
                               syncing: session.syncing, failed: session.syncFailed) { Task { await session.sync() } }
                        .offset(x: proxy.size.width - CGFloat(measure.edge + measure.blobWidth), y: CGFloat(measure.edge))
                        .underMenu(menu)
                        .zIndex(Double(Tokens.Layer.syncButton))
                    toasts(appearance)
                        .underMenu(menu)
                        .zIndex(Double(Tokens.Layer.toast))
                    if let floating = session.panes[desk.currentID]?.floating() {
                        floating
                            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                            .allowsHitTesting(false)
                            .zIndex(Double(Tokens.Layer.drag))
                    }
                    Blob(session: session, track: track)
                        .zIndex(Double(Tokens.Layer.blob))
                }
                .dwellHintLayer()
                .eventMonitor([.leftMouseDown, .rightMouseDown]) { sample in
                    if let point = sample.local { session.act(at: Double(point.x)) }
                    return false
                }
                .coordinateSpace(name: Self.space)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                .clickAway(active: desk.mode != nil, inside: { [track] in track.frame }) { desk.close() }
                .onContinuousHover(coordinateSpace: .named(Self.space)) { phase in
                    switch phase {
                    case .active(let point): track.pointer = point
                    case .ended: track.pointer = nil
                    }
                }
                .onAppear { desk.resize(PlaneSize(width: proxy.size.width, height: proxy.size.height)) }
                .onChange(of: proxy.size) { _, size in desk.resize(PlaneSize(width: size.width, height: size.height)) }
            }
            .underLock(shut)
            if session.releaseNotes.open {
                ReleaseNotesCard(state: session.releaseNotes)
                    .underLock(shut)
                    .zIndex(Double(Tokens.Layer.glassSheet))
            }
            if session.search.open {
                GlobalSearchCard(search: session.search)
                    .underLock(shut)
                    .zIndex(Double(Tokens.Layer.glassSheet))
            }
            if shut {
                LockScreen(lock: session.lock, name: session.settings.profile.name, initials: session.lockInitials)
                    .zIndex(Double(Tokens.Layer.lockScreen))
            }
        }
        .eventMonitor([.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel, .mouseMoved]) { _ in
            session.lock.touch()
            return false
        }
        .onChange(of: shut) { _, now in
            if now {
                desk.close()
                session.search.dismiss()
            }
        }
        .onExitCommand {
            if session.search.open {
                session.search.dismiss()
            } else if session.releaseNotes.open {
                session.releaseNotes.dismiss()
            } else {
                desk.close()
            }
        }
        .animation(appearance.ease(Tokens.Duration.hover), value: session.releaseNotes.open)
        .animation(appearance.ease(Tokens.Duration.hover), value: session.search.open)
        .focusedSceneValue(\.openArea, desk.currentID)
        .onChange(of: desk.currentID, initial: true) {
            measureLabel(appearance)
            session.areaShown()
        }
        .onChange(of: session.assistantGrowth) { grow(appearance) }
        .onChange(of: locale) { measureLabel(appearance) }
        .onChange(of: desk.current?.title) { measureLabel(appearance) }
        .onChange(of: desk.telling) { measureLabel(appearance) }
        .onChange(of: session.stackReport, initial: true) { _, report in desk.stack(empty: report, still: appearance.still) }
        .onChange(of: session.panes.mapValues(\.opened)) { old, new in
            for (id, count) in new where old[id] != count { desk.reveal(.trailing, in: id) }
        }
        .onChange(of: session.chat.noteSerial) { session.toastArrived(.assistant) }
        .onChange(of: desk.assistantOpen) { _, open in if !open { session.assistantClosed() } }
        .onChange(of: session.panes[desk.currentID]?.toastKey) { _, key in if key != nil { session.toastArrived(.area) } }
        .onChange(of: session.settings.toastSerial) { session.toastArrived(.settings) }
        .ignoresSafeArea(edges: [.horizontal, .bottom])
        .environment(\.appearance, appearance)
        .environment(\.session, session)
        .environment(\.desk, session.desk)
    }

    nonisolated static let space = "shell"

    private func measureLabel(_ appearance: Appearance) {
        desk.labelWidth = Typeface.width(desk.telling ?? desk.current?.label(appearance.string) ?? "", size: Tokens.TextSize.body,
                                         weight: Tokens.Weight.medium)
    }

    private func grow(_ appearance: Appearance) {
        grown = session.assistantGrowth
        guard let motion = appearance.ease(Tokens.Transition.stack), !track.frame.isEmpty else { return }
        growthStart = track.frame
        growth = 0
        Task { @MainActor in
            withAnimation(motion) {
                growth = 1
            } completion: {
                growthStart = nil
            }
        }
    }

    private func laneAnimation(_ appearance: Appearance) -> Animation? {
        if desk.laneDragging { return nil }
        return desk.slowLane ? appearance.ease(Tokens.Transition.fold) : appearance.ease(Tokens.Duration.lane)
    }

    private func lanes(_ appearance: Appearance) -> some View {
        let widths = desk.widths
        let measure = desk.measure
        let height = CGFloat(measure.laneHeight(desk.window))
        let entry = desk.current
        let x = measure.lefts(widths)
        return ZStack(alignment: .topLeading) {
            ForEach(LaneKind.allCases, id: \.self) { lane in
                DeskLane(session: session, lane: lane, titleKey: DeskLane.titleKey(entry, lane: lane), size: CGSize(width: widths.width(lane), height: height))
                    .offset(x: CGFloat(x[lane.index]), y: CGFloat(measure.strip))
            }
        }
        .animation(laneAnimation(appearance), value: widths)
    }

    private func toasts(_ appearance: Appearance) -> some View {
        let widths = desk.widths
        let measure = desk.measure
        let x = measure.lefts(widths)
        return ZStack(alignment: .topLeading) {
            ForEach(LaneKind.allCases, id: \.self) { lane in
                let width = CGFloat(widths.width(lane))
                VStack(spacing: Raster.listInset) {
                    ForEach(session.toasts.order(in: lane), id: \.self) { source in
                        session.toast(source)
                    }
                }
                .frame(maxWidth: max(0, width - 2 * Raster.listInset))
                .padding(.bottom, Raster.head + Raster.listInset)
                .frame(width: width, height: CGFloat(measure.laneHeight(desk.window)), alignment: .bottom)
                .offset(x: CGFloat(x[lane.index]), y: CGFloat(measure.strip))
            }
        }
        .animation(laneAnimation(appearance), value: widths)
    }

    private func handles(_ appearance: Appearance) -> some View {
        let widths = desk.widths
        let measure = desk.measure
        let height = CGFloat(measure.laneHeight(desk.window))
        let x = measure.lefts(widths)
        return ZStack(alignment: .topLeading) {
            LaneHandle(desk: desk, lane: .leading, height: height)
                .offset(x: CGFloat(x[0] + widths.leading), y: CGFloat(measure.strip))
            LaneHandle(desk: desk, lane: .trailing, height: height)
                .offset(x: CGFloat(x[1] + widths.center), y: CGFloat(measure.strip))
        }
        .animation(laneAnimation(appearance), value: widths)
    }
}

private extension View {
    func underMenu(_ open: Bool) -> some View {
        allowsHitTesting(!open)
            .accessibilityHidden(open)
    }
}
