import AppKit

/// An open way for any app to show its own live Dock picture in LazyDock.
///
/// macOS gives an app's runtime Dock picture (`applicationIconImage`) only to Apple's Dock.
/// An app that wants the same picture in LazyDock also saves it as a PNG file:
///
///     ~/Library/Application Support/LazyDock/Pictures/<bundle id>.png
///
/// LazyDock checks the file's date every second and redraws when it changes. The picture is
/// used only while the app runs; after it quits, the app's normal icon is shown again.
/// Write the file atomically (to a temporary name, then rename) so a half-written PNG is never read.
/// LazyDock creates the folder at launch, so an app can write only when LazyDock is installed.
@MainActor
enum PictureFolder {
    static let folder = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/LazyDock/Pictures", isDirectory: true)

    private static var bundleIDs: [String: String] = [:]

    static func create() {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    /// The picture file for the app at `path`, whether or not it exists.
    static func file(forApp path: String) -> URL? {
        guard let id = bundleIDs[path] ?? Bundle(path: path)?.bundleIdentifier else { return nil }
        bundleIDs[path] = id
        return folder.appendingPathComponent(id + ".png")
    }

    /// When the app's picture file last changed; nil when there is none.
    static func stamp(forApp path: String) -> Date? {
        guard let url = file(forApp: path) else { return nil }
        return (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    }

    static func picture(forApp path: String) -> NSImage? {
        file(forApp: path).flatMap { NSImage(contentsOf: $0) }
    }
}
