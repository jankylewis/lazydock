import Foundation
import LazyDockCore

/// Reads Apple's Dock settings (com.apple.dock) so LazyDock can start out the same:
/// same apps in the same order, same spacers, size, magnification and orientation.
enum NativeDockLayout {
    struct Settings {
        var pinned: [String]
        var tileSize: Double?
        var largeSize: Double?
        var magnify: Bool?
        var vertical: Bool?
        var showIndicators: Bool?
    }

    static func read() -> Settings {
        let dock = UserDefaults(suiteName: "com.apple.dock")
        // Finder is always first in Apple's Dock and is not stored in its list.
        var pinned = PinnedList.defaultPaths
        for key in ["persistent-apps", "persistent-others"] {
            for tile in dock?.array(forKey: key) as? [[String: Any]] ?? [] {
                if let token = token(for: tile) { pinned.append(token) }
            }
        }
        return Settings(
            pinned: pinned,
            tileSize: dock?.object(forKey: "tilesize") as? Double,
            largeSize: dock?.object(forKey: "largesize") as? Double,
            magnify: dock?.object(forKey: "magnification") as? Bool,
            vertical: dock?.string(forKey: "orientation").map { $0 != "bottom" },
            showIndicators: dock?.object(forKey: "show-process-indicators") as? Bool
        )
    }

    /// A pinned path, or a spacer token, for one tile of Apple's Dock.
    private static func token(for tile: [String: Any]) -> String? {
        switch tile["tile-type"] as? String {
        case "spacer-tile":
            return DockTokens.spacerPrefix + UUID().uuidString
        case "small-spacer-tile":
            return DockTokens.smallSpacerPrefix + UUID().uuidString
        default:
            let data = tile["tile-data"] as? [String: Any]
            let file = data?["file-data"] as? [String: Any]
            guard let text = file?["_CFURLString"] as? String,
                  let url = URL(string: text), url.isFileURL
            else { return nil }
            return url.standardizedFileURL.path
        }
    }
}
