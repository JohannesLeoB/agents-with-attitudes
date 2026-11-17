import CoreServices
import Foundation

public struct FolderEvent: Sendable, Equatable {
    public let path: String
    public let rescan: Bool
}

public final class FolderEventStream: @unchecked Sendable {
    public static let latency: CFTimeInterval = 0.4

    private let path: String
    private let queue = DispatchQueue(label: "alfa.stash.folder.events", qos: .utility)
    private let deliver: @Sendable ([FolderEvent]) -> Void
    private var stream: FSEventStreamRef?

    public init(path: String, deliver: @escaping @Sendable ([FolderEvent]) -> Void) {
        self.path = path
        self.deliver = deliver
    }

    deinit {
        stop()
    }

    public func start() {
        guard stream == nil else { return }
        var context = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil,
                                           copyDescription: nil)
        let flags = FSEventStreamCreateFlags(kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagFileEvents
            | kFSEventStreamCreateFlagWatchRoot | kFSEventStreamCreateFlagIgnoreSelf)
        guard let created = FSEventStreamCreate(nil, Self.callback, &context, [path] as CFArray,
                                                FSEventStreamEventId(kFSEventStreamEventIdSinceNow), Self.latency, flags) else { return }
        FSEventStreamSetDispatchQueue(created, queue)
        FSEventStreamStart(created)
        stream = created
    }

    public func stop() {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }

    private static let callback: FSEventStreamCallback = { _, info, count, paths, flags, _ in
        guard let info else { return }
        let owner = Unmanaged<FolderEventStream>.fromOpaque(info).takeUnretainedValue()
        let names = unsafeBitCast(paths, to: NSArray.self)
        let rescanFlags = FSEventStreamEventFlags(kFSEventStreamEventFlagMustScanSubDirs | kFSEventStreamEventFlagRootChanged
            | kFSEventStreamEventFlagUserDropped | kFSEventStreamEventFlagKernelDropped)
        var events: [FolderEvent] = []
        for index in 0..<count {
            guard let name = names[index] as? String else { continue }
            events.append(FolderEvent(path: name, rescan: flags[index] & rescanFlags != 0))
        }
        if !events.isEmpty { owner.deliver(events) }
    }
}
