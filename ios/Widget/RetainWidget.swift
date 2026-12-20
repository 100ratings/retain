import SwiftUI
import WidgetKit
import AppIntents

struct GlanceChoice: AppEntity {
    var id: String
    var title: String
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Lista"
    static var defaultQuery = GlanceQuery()
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(title)") }
}
struct GlanceQuery: EntityQuery {
    private var choices: [GlanceChoice] {
        let fixed = [GlanceChoice(id: "rotation", title: "Em rotação"), .init(id: "glance", title: "Show atual"), .init(id: "mission", title: "Missão de hoje"), .init(id: "repertoire", title: "Repertório")]
        return fixed + (Snapshot.current?.lists.filter { $0.id.hasPrefix("show:") }.map { GlanceChoice(id: $0.id, title: $0.title) } ?? [])
    }
    func entities(for identifiers: [String]) async throws -> [GlanceChoice] {
        identifiers.compactMap { id in choices.first { $0.id == id } }
    }
    func suggestedEntities() async throws -> [GlanceChoice] { choices }
}
struct GlanceIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Vislumbre"
    static var description = IntentDescription("Escolha as mágicas que aparecem na tela inicial")
    @Parameter(title: "Lista") var list: GlanceChoice?
    init() {}
}
struct Entry: TimelineEntry {
    let date: Date
    let source: String
    let title: String
    let names: [String]
    let light: Bool
    let empty: String
}
struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, source: "rotation", title: "Em rotação", names: ["Birthday Clock", "Flash Charge", "Macaco Robô", "DFB + Signo", "Polygraph", "Quinta", "IMDb", "Screen", "Predify", "Google Translate", "Switchblade"], light: false, empty: "")
    }
    func snapshot(for configuration: GlanceIntent, in context: Context) async -> Entry {
        context.isPreview ? placeholder(in: context) : entry(configuration)
    }
    func timeline(for configuration: GlanceIntent, in context: Context) async -> Timeline<Entry> {
        let next = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: .now)) ?? Date().addingTimeInterval(3600)
        return Timeline(entries: [entry(configuration)], policy: .after(next))
    }
    private func entry(_ config: GlanceIntent) -> Entry {
        let source = config.list?.id ?? "rotation"
        let snapshot = Snapshot.current
        let list = snapshot?.list(source)
        let empty = snapshot == nil ? "Abra o Retain para carregar suas mágicas" : (source == "mission" && snapshot?.day != Snapshot.today ? "Abra o Retain para preparar a missão de hoje" : "Nenhuma mágica nesta lista")
        return Entry(date: .now, source: source, title: list?.title ?? config.list?.title ?? "Em rotação", names: list?.names ?? [], light: snapshot?.theme == "light", empty: empty)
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
                        Text("\(entry.names.count) mágicas").font(.caption)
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
@main struct RetainWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "RetainGlance", intent: GlanceIntent.self, provider: Provider()) { entry in
            GlanceView(entry: entry)
        }
        .configurationDisplayName("Vislumbre")
        .description("Veja seu repertório sem abrir o Retain")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular])
    }
}
