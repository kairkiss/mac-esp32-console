import Foundation

struct DisplayEventTimelineEntry: Identifiable {
    let id = UUID()
    var date = Date()
    var rule: String
    var scene: DisplaySceneID
    var reason: String
}
