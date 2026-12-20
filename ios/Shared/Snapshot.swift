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
    static let group = "group.com.demianmax.retain"
    static let key = "retain.widget.snapshot"
    static var today: String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }
    static var groupAvailable: Bool {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil
    }
    static var current: Snapshot? {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group),
              let data = try? Data(contentsOf: container.appendingPathComponent(key)) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }
    func list(_ id: String) -> GlanceList? {
        guard let list = lists.first(where: { $0.id == id }) else { return nil }
        if id == "mission" && day != Self.today {
            return GlanceList(id: id, title: list.title, names: [])
        }
        return list
    }
    @discardableResult func persist() -> Bool {
        guard let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.group),
              let data = try? JSONEncoder().encode(self) else { return false }
        do {
            try data.write(to: url.appendingPathComponent(Self.key), options: .atomic)
            return true
        } catch { return false }
    }
}
