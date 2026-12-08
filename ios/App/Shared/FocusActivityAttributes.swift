import Foundation
#if canImport(ActivityKit)
import ActivityKit

/// Shared by the app (starts/ends it) and the widget extension (draws it).
struct FocusActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var endsAt: Date
    }
    var title: String
}
#endif
