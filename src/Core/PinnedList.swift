/// Ordered, duplicate-free list of pinned app bundle paths.
public struct PinnedList: Equatable, Sendable {
    public static let defaultPaths = ["/System/Library/CoreServices/Finder.app"]

    public private(set) var paths: [String]

    public init(paths: [String]) {
        var seen = Set<String>()
        self.paths = paths.filter { seen.insert($0).inserted }
    }

    public func contains(_ path: String) -> Bool { paths.contains(path) }

    public mutating func pin(_ path: String) {
        guard !contains(path) else { return }
        paths.append(path)
    }

    public mutating func unpin(_ path: String) {
        paths.removeAll { $0 == path }
    }

    /// Put `path` (pinning it if needed) just before `target`; no-op if `target` is not pinned.
    public mutating func place(_ path: String, before target: String) {
        guard path != target, contains(target) else { return }
        paths.removeAll { $0 == path }
        guard let index = paths.firstIndex(of: target) else { return }
        paths.insert(path, at: index)
    }

    /// A tile dragged inside the dock and let go: before `target` when it is pinned,
    /// otherwise at the end of the pinned part (pinning it if needed).
    public mutating func drop(_ path: String, before target: String?) {
        if let target, path != target, contains(target) {
            place(path, before: target)
        } else if target != path {
            paths.removeAll { $0 == path }
            paths.append(path)
        }
    }

    /// Insert `token` right after `anchor`, or at the end when `anchor` is nil or not pinned.
    public mutating func insert(_ token: String, after anchor: String?) {
        guard !contains(token) else { return }
        if let anchor, let index = paths.firstIndex(of: anchor) {
            paths.insert(token, at: index + 1)
        } else {
            paths.append(token)
        }
    }

    /// Move `path` by `offset` places, stopping at either end.
    public mutating func move(_ path: String, by offset: Int) {
        guard let from = paths.firstIndex(of: path) else { return }
        let to = min(max(from + offset, 0), paths.count - 1)
        guard to != from else { return }
        paths.remove(at: from)
        paths.insert(path, at: to)
    }
}
