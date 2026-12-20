import SwiftUI
import WidgetKit

struct Entry: TimelineEntry {
    let date: Date
    let source: String
    let title: String
    let names: [String]
    let light: Bool
    let empty: String
}

struct Provider: TimelineProvider {
    let source: String
    let title: String

    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, source: source, title: title, names: [], light: false, empty: "Vislumbre")
    }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(entry())
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let value = entry()
        let next = Snapshot.current == nil ? Date().addingTimeInterval(900) :
            (Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: .now)) ?? Date().addingTimeInterval(3600))
        completion(Timeline(entries: [value], policy: .after(next)))
    }
    private func entry() -> Entry {
        let snapshot = Snapshot.current
        let list = snapshot?.list(source)
        let empty: String
        if source == "shortcut" {
            return Entry(date: .now, source: "glance", title: "Vislumbre rápido", names: [], light: false, empty: "Toque para abrir")
        } else if !Snapshot.groupAvailable {
            empty = "Dados não compartilhados"
        } else if snapshot == nil {
            empty = "Abra o Retain para carregar"
        } else if source == "mission" && snapshot?.day != Snapshot.today {
            empty = "Abra para preparar a missão"
        } else {
            empty = "Nenhuma mágica nesta lista"
        }
        return Entry(date: .now, source: source, title: list?.title ?? title, names: list?.names ?? [], light: snapshot?.theme == "light", empty: empty)
    }
}
struct GlanceView: View {
    @Environment(\.widgetFamily) var family
    let entry: Entry
    private var background: Color { entry.light ? Color(red: 0.96, green: 0.97, blue: 0.98) : Color(red: 0.11, green: 0.125, blue: 0.157) }
    private var ink: Color { entry.light ? .black : .white }
    private var accent: Color { entry.light ? Color(red: 0.14, green: 0.34, blue: 0.66) : Color(red: 0.66, green: 0.79, blue: 1) }
    private var limit: Int { family == .systemSmall ? 4 : family == .systemMedium ? 8 : 14 }
    private var destination: URL {
        var c = URLComponents()
        c.scheme = "retain"; c.host = "open"
        c.queryItems = [URLQueryItem(name: "source", value: entry.source)]
        return c.url!
    }
    var body: some View {
        Group {
            if family == .accessoryRectangular {
                HStack {
                    Image(systemName: "eye")
                    VStack(alignment: .leading) {
                        Text("Vislumbre").font(.headline)
                        Text(entry.names.isEmpty ? entry.empty : "\(entry.names.count) mágicas").font(.caption).lineLimit(2)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 4) {
                        Text("retain.").font(.system(size: 19, weight: .bold)).foregroundStyle(accent)
                        Spacer(minLength: 0)
                        if family != .systemSmall {
                            Text(entry.title).font(.caption2).lineLimit(1).foregroundStyle(ink.opacity(0.7))
                        }
                    }
                    if family == .systemSmall {
                        Text(entry.title).font(.caption2).lineLimit(1).foregroundStyle(ink.opacity(0.7))
                    }
                    if entry.names.isEmpty {
                        Spacer()
                        Text(entry.empty).font(.caption).foregroundStyle(ink)
                        Spacer()
                    } else {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: family == .systemSmall ? 1 : 2), alignment: .leading, spacing: family == .systemLarge ? 10 : 5) {
                            ForEach(Array(entry.names.prefix(limit).enumerated()), id: \.offset) { _, name in
                                Text(name).font(.system(size: family == .systemLarge ? 15 : 13, weight: .medium))
                                    .foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.72)
                            }
                        }
                        if entry.names.count > limit {
                            Text("+\(entry.names.count - limit) mágicas").font(.caption2).foregroundStyle(accent)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }
        }
        .widgetURL(destination)
        .containerBackground(for: .widget) { background }
    }
}

struct RetainListWidget: Widget {
    let source: String
    let title: String
    init() { source = "rotation"; title = "Em rotação" }
    init(source: String, title: String) { self.source = source; self.title = title }
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "RetainStatic." + source, provider: Provider(source: source, title: title)) { entry in
            GlanceView(entry: entry)
        }
        .configurationDisplayName(title)
        .description("Abra diretamente a lista de mágicas do Retain")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular])
    }
}

@main struct RetainWidgets: WidgetBundle {
    var body: some Widget {
        RetainListWidget(source: "rotation", title: "Em rotação")
        RetainListWidget(source: "glance", title: "Vislumbre")
        RetainListWidget(source: "mission", title: "Missão de hoje")
        RetainListWidget(source: "repertoire", title: "Repertório")
        RetainListWidget(source: "shortcut", title: "Atalho Retain")
    }
}
