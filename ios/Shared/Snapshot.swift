import Foundation
struct GlanceList: Codable, Equatable {
    let id: String
    let title: String
    let names: [String]
}
struct Snapshot: Codable, Equatable {
    let theme: String
    let day: String
    let lists: [GlanceList]
}
