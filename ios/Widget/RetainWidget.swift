import SwiftUI
import WidgetKit
import Intents

private let initialMagicList = "Em rotação | Birthday Clock; Flash Charge; Macaco Robô; DFB + Signo; Polygraph; Quinta; IMDb; Screen; Predify; Google Translate; Switchblade"

struct Entry: TimelineEntry {
    let date: Date
    let source: String
    let title: String
    let names: [String]
    let light: Bool
    let empty: String
    static func manual(_ raw: String) -> Entry {
        var title = "", names: [String] = [], part = ""
        let chars = Array(raw)
        var i = 0
        func clean(_ value: String) -> String { value.trimmingCharacters(in: .whitespacesAndNewlines) }
        while i < chars.count {
            let c = chars[i]
            if c == "\\" && i + 1 < chars.count && ["\\", ";", "|"].contains(chars[i + 1]) {
                part.append(chars[i + 1]); i += 2; continue
            }
            if c == "|" && title.isEmpty && names.isEmpty && !clean(part).isEmpty {
                title = clean(part); part = ""; i += 1; continue
            }
            if c == ";" || c.isNewline {
                if !clean(part).isEmpty { names.append(clean(part)) }
                part = ""; i += 1; continue
            }
            part.append(c); i += 1
        }
        if !clean(part).isEmpty { names.append(clean(part)) }
        return Entry(date: .now, source: "manual", title: title.isEmpty ? "Minha lista" : title, names: names, light: false, empty: "Edite o widget para adicionar mágicas")
    }
    var packedList: String {
        func escape(_ value: String) -> String {
            value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: ";", with: "\\;").replacingOccurrences(of: "|", with: "\\|")
        }
        return escape(title) + " | " + names.map(escape).joined(separator: "; ")
    }
    static var shortcut: Entry {
        Entry(date: .now, source: "glance", title: "Vislumbre rápido", names: [], light: false, empty: "Toque para abrir")
    }
}

struct ManualProvider: IntentTimelineProvider {
    typealias Intent = RetainListIntent
    func placeholder(in context: Context) -> Entry { .manual(initialMagicList) }
    func getSnapshot(for configuration: RetainListIntent, in context: Context, completion: @escaping (Entry) -> Void) {
        completion(.manual(configuration.magicList ?? initialMagicList))
    }
    func getTimeline(for configuration: RetainListIntent, in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        completion(Timeline(entries: [.manual(configuration.magicList ?? initialMagicList)], policy: .never))
    }
}

struct FixedProvider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { .manual(initialMagicList) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(.manual(initialMagicList)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        completion(Timeline(entries: [.manual(initialMagicList)], policy: .never))
    }
}

struct ShortcutProvider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { .shortcut }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(.shortcut) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        completion(Timeline(entries: [.shortcut], policy: .never))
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
        c.queryItems = [URLQueryItem(name: "source", value: entry.source == "manual" ? "manual:" + entry.packedList : "glance")]
        return c.url!
    }
    var body: some View {
        Group {
            if family == .accessoryRectangular {
                HStack {
                    Image(systemName: "eye")
                    VStack(alignment: .leading) {
                        Text(entry.source == "manual" ? entry.title : "Vislumbre").font(.headline).lineLimit(1)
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


struct ManualListWidget: Widget {
    var body: some WidgetConfiguration {
        IntentConfiguration(kind: "RetainLegacyList", intent: RetainListIntent.self, provider: ManualProvider()) { entry in
            GlanceView(entry: entry)
        }
        .configurationDisplayName("Minha lista")
        .description("Cole título e mágicas copiados do Retain em Editar Widget")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular])
    }
}
struct FixedListWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "RetainFixedList", provider: FixedProvider()) { entry in GlanceView(entry: entry) }
        .configurationDisplayName("Lista inicial")
        .description("As 11 mágicas originais, sem configuração")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
struct ShortcutWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "RetainIndependentShortcut", provider: ShortcutProvider()) { entry in
            GlanceView(entry: entry)
        }
        .configurationDisplayName("Atalho Retain")
        .description("Abra o Vislumbre com um toque")
        .supportedFamilies([.systemSmall, .accessoryRectangular])
    }
}

@main struct RetainWidgets: WidgetBundle {
    var body: some Widget {
        ManualListWidget()
        FixedListWidget()
        ShortcutWidget()
    }
}
