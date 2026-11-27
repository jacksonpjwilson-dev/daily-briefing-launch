import Foundation

public enum EventCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case work, fitness, meal, appointment, focus, personal
    public var id: String { rawValue }
    public var title: String { rawValue.capitalized }
    public var symbol: String {
        switch self {
        case .work: "briefcase"
        case .fitness: "dumbbell"
        case .meal: "fork.knife"
        case .appointment: "calendar"
        case .focus: "laptopcomputer"
        case .personal: "sparkles"
        }
    }
    public var artwork: String {
        switch self {
        case .work, .appointment, .focus: "EventWork"
        case .fitness: "EventFitness"
        case .meal, .personal: "EventMeal"
        }
    }
    public static func infer(_ item: BriefingItem) -> Self {
        if let value=item.plannerCategory,let category=Self(rawValue:value) { return category }
        let text = item.title.lowercased()
        if ["gym", "run", "workout", "fitness", "training"].contains(where: text.contains) { return .fitness }
        if item.isShift || text.contains("work") || text.contains("shift") { return .work }
        if ["dinner", "lunch", "breakfast", "meal", "restaurant"].contains(where: text.contains) { return .meal }
        if ["focus", "study", "project"].contains(where: text.contains) { return .focus }
        return .appointment
    }
}
public struct PlannerBlock: Codable, Equatable, Identifiable, Sendable {
    public var id = UUID().uuidString
    public var title: String
    public var start: Date
    public var end: Date
    public var category: EventCategory
    public var location = ""
    public var taskID: String?
    public var suggested = false
    public init(title: String, start: Date, end: Date, category: EventCategory = .personal) {
        self.title = title; self.start = start; self.end = end; self.category = category
    }
    public var item: BriefingItem {
        BriefingItem(id: id, title: title, detail: location, date: start, end: end,
                     source: "Daily Briefing", origin: .manual, plannerCategory:category.rawValue)
    }
}
public enum DashboardModule: String, Codable, CaseIterable, Identifiable, Sendable {
    case weather, nextUp, schedule, commute, email, reminders, habits, goals, news, changes, audio, flightBridge, aviation, sports
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .nextUp: "Next Up"
        case .schedule: "Today's Schedule"
        case .email: "Priority Emails"
        case .reminders: "Reminders"
        case .changes: "Briefing Changes"
        case .audio: "Audio Briefing"
        case .flightBridge: "FlightBridge"
        default: rawValue.capitalized
        }
    }
    public var symbol: String {
        switch self {
        case .weather: "cloud.sun"
        case .nextUp: "clock"
        case .schedule: "calendar"
        case .commute: "car"
        case .email: "envelope"
        case .reminders: "checkmark.square"
        case .habits: "heart"
        case .goals: "target"
        case .news: "newspaper"
        case .changes: "arrow.triangle.2.circlepath"
        case .audio: "waveform"
        case .flightBridge, .aviation: "airplane"
        case .sports: "basketball"
        }
    }
    public var section: SectionKind? {
        switch self {
        case .weather: .weather
        case .schedule, .nextUp: .schedule
        case .email: .email
        case .reminders: .tasks
        case .news: .news
        case .audio: .summary
        case .aviation: .aviation
        case .sports: .sports
        default: nil
        }
    }
}
public enum ModuleSize: String, Codable, CaseIterable, Sendable {
    case small, medium, large
    public var columns: Int { self == .small ? 1 : 2 }
    public var rows: Int { self == .large ? 2 : 1 }
}
public struct ModuleConfiguration: Codable, Equatable, Identifiable, Sendable {
    public var kind: DashboardModule
    public var size: ModuleSize = .small
    public var id: String { kind.rawValue }
    public init(_ kind: DashboardModule, size: ModuleSize = .small) { self.kind = kind; self.size = size }
    public static var defaults: [Self] {
        [.init(.weather), .init(.nextUp), .init(.schedule), .init(.commute),
         .init(.email), .init(.reminders), .init(.habits, size: .medium), .init(.audio, size: .medium)]
    }
}
public enum PlannerTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case adaptive, dawn, daylight, dusk, night, graphite, alpine, forest, sandstone, aurora
    case storm, auroraImmersive, space, cityNight, sunset, oceanDepths, snowfall, desertDusk, highAltitude, neonTech
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .adaptive: "Default Adaptive"
        case .auroraImmersive: "Aurora Immersive"
        case .cityNight: "City Night"
        case .oceanDepths: "Ocean Depths"
        case .desertDusk: "Desert Dusk"
        case .highAltitude: "High Altitude"
        case .neonTech: "Neon Tech"
        default: rawValue.capitalized
        }
    }
    public var immersive: Bool { Array(Self.allCases).firstIndex(of: self)! >= 10 }
}
public struct ArtworkStyle: Codable, Equatable, Sendable {
    public var asset = "automatic"
    public var photo: String?
    public var positionX = 0.5
    public var positionY = 0.5
    public var darkness = 0.3
    public var saturation = 1.0
    public var blur = 0.0
    public var tint = "blue"
    public var symbol: String?
    public init() {}
}
public struct DailyRoutine: Codable, Equatable, Sendable {
    public var wakeMinute = 390
    public var bedtimeMinute = 1380
    public init() {}
}
public struct PlannerPreferences: Codable, Equatable, Sendable {
    public var version = 1
    public var routine = DailyRoutine()
    public var routineOverrides: [String: DailyRoutine] = [:]
    public var blocks: [PlannerBlock] = []
    public var modules = ModuleConfiguration.defaults
    public var theme = PlannerTheme.adaptive
    public var background = ArtworkStyle()
    public var eventArtwork: [String: ArtworkStyle] = [:]
    public var categoryArtwork: [String: ArtworkStyle] = [:]
    public var seriesArtwork: [String: ArtworkStyle] = [:]
    public var use24Hour = false
    public var glassOpacity = 0.3
    public var glow = 0.65
    public var accent = "blue"
    public var timelineZoom = 0.45
    public var suggestionsEnabled = true
    public var taskDurations: [String: Int] = [:]
    public var dismissedSuggestions: Set<String> = []
    public var planningBreak = 10
    public var travelEnabled = false
    public var travelMode = "driving"
    public var arrivalBuffer = 10
    public var travelAnimation = false
    public var travelOrigin = ""
    public var goals: [String] = []
    public var completedGoals: Set<String> = []
    public init() {}
    public func artwork(for item: BriefingItem) -> ArtworkStyle {
        let category = EventCategory.infer(item)
        return eventArtwork[item.id]
            ?? (item.seriesIdentifier ?? item.eventIdentifier).flatMap { seriesArtwork[$0] }
            ?? categoryArtwork[category.rawValue] ?? ArtworkStyle()
    }
    public func routine(on date: Date, calendar: Calendar) -> DailyRoutine {
        routineOverrides[DayGeometry.dayKey(date, calendar: calendar)] ?? routine
    }
    public mutating func normalizeModules() {
        var seen = Set<DashboardModule>()
        modules = modules.filter { seen.insert($0.kind).inserted }
    }
}
public struct DayGeometry: Sendable {
    public let wake: Date
    public let bedtime: Date
    public let pointsPerMinute: Double
    public var height: Double { y(bedtime) }
    public init(day: Date, routine: DailyRoutine, pointsPerMinute: Double, calendar: Calendar) {
        let start = calendar.startOfDay(for: day)
        let wakeMinute = min(1439, max(0, routine.wakeMinute))
        let bedMinute = min(1439, max(0, routine.bedtimeMinute))
        wake = calendar.date(bySettingHour: wakeMinute / 60, minute: wakeMinute % 60, second: 0, of: start)!
        let bedDay = bedMinute <= wakeMinute ? calendar.date(byAdding: .day, value: 1, to: start)! : start
        bedtime = calendar.date(bySettingHour: bedMinute / 60, minute: bedMinute % 60, second: 0, of: bedDay)!
        self.pointsPerMinute = min(2, max(0.2, pointsPerMinute))
    }
    public func y(_ date: Date) -> Double { date.timeIntervalSince(wake) / 60 * pointsPerMinute }
    public func height(start: Date, end: Date) -> Double { max(0, end.timeIntervalSince(start) / 60 * pointsPerMinute) }
    public func progress(at now: Date) -> Double { max(0, min(height, y(now))) }
    public static func dayKey(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
    public static func maximumDay(now: Date, calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: 14, to: calendar.startOfDay(for: now))!
    }
}
public struct TimelinePlacement: Identifiable, Sendable {
    public let item: BriefingItem
    public let lane: Int
    public let laneCount: Int
    public var id: String { item.id }
}
public enum TimelineLayout {
    /// Connected overlap clusters share lanes; isolated events retain full width.
    public static func place(_ items: [BriefingItem]) -> [TimelinePlacement] {
        let sorted = items.filter { $0.date != nil && ($0.end ?? $0.date!) > $0.date! && !$0.isAllDay }
            .sorted { $0.date! < $1.date! }
        var clusters: [[BriefingItem]] = []
        var clusterEnd = Date.distantPast
        for item in sorted {
            if item.date! >= clusterEnd { clusters.append([]) }
            clusters[clusters.count - 1].append(item)
            clusterEnd = max(item.end!, item.date! >= clusterEnd ? item.end! : clusterEnd)
        }
        return clusters.flatMap { cluster in
            var ends: [Date] = []
            var placed: [(BriefingItem, Int)] = []
            for item in cluster {
                let lane = ends.firstIndex(where: { $0 <= item.date! }) ?? ends.count
                if lane == ends.count { ends.append(item.end!) } else { ends[lane] = item.end! }
                placed.append((item, lane))
            }
            return placed.map { TimelinePlacement(item: $0.0, lane: $0.1, laneCount: ends.count) }
        }
    }
}
public enum FreeTimePlanner {
    public static func suggestions(tasks: [BriefingItem], preferences: PlannerPreferences,
                                   geometry: DayGeometry, busy: [DateInterval], now: Date,
                                   quiet: NotificationPolicy, calendar: Calendar) -> [PlannerBlock] {
        guard preferences.suggestionsEnabled else { return [] }
        var occupied = busy.sorted { $0.start < $1.start }
        var result: [PlannerBlock] = []
        let ordered=tasks.sorted { a,b in
            let aDue=a.date ?? .distantFuture, bDue=b.date ?? .distantFuture
            if aDue != bDue { return aDue < bDue }
            func priority(_ item:BriefingItem) -> Int {
                guard let number=Int(item.detail.replacingOccurrences(of:"Priority ",with:"")),number>0 else { return 10 }; return number
            }
            return priority(a) < priority(b)
        }
        for task in ordered {
            guard let minutes = preferences.taskDurations[task.id], (5...480).contains(minutes) else { continue }
            let key = task.id + ":" + DayGeometry.dayKey(geometry.wake, calendar: calendar)
            guard !preferences.dismissedSuggestions.contains(key),
                  !preferences.blocks.contains(where: { $0.taskID == key }) else { continue }
            var cursor = max(geometry.wake, now)
            let duration = TimeInterval(minutes * 60)
            // Overdue tasks remain actionable; future deadlines bound new proposals.
            let latestEnd = task.date.map { $0 > now ? min($0,geometry.bedtime) : geometry.bedtime } ?? geometry.bedtime
            while cursor.addingTimeInterval(duration) <= latestEnd {
                let end = cursor.addingTimeInterval(duration)
                if let collision = occupied.first(where: { $0.start < end && $0.end > cursor }) {
                    cursor = collision.end.addingTimeInterval(Double(preferences.planningBreak * 60))
                    continue
                }
                if quiet.quietEnabled && (!((0..<minutes).allSatisfy { quiet.allows(cursor.addingTimeInterval(Double($0 * 60)), calendar: calendar) })) {
                    cursor = cursor.addingTimeInterval(300)
                    continue
                }
                var block = PlannerBlock(title: task.title, start: cursor, end: end, category: .focus)
                block.id = key; block.taskID = key; block.suggested = true
                result.append(block)
                occupied.append(DateInterval(start: cursor, end: end.addingTimeInterval(Double(preferences.planningBreak * 60))))
                break
            }
        }
        return result
    }
}

public extension ModuleConfiguration {
    static func rows(_ modules: [Self]) -> [[Self]] {
        var rows: [[Self]] = []
        var pending: Self?
        for module in modules {
            if module.size == .small {
                if let first=pending { rows.append([first,module]); pending=nil }
                else { pending=module }
            } else {
                if let first=pending { rows.append([first]); pending=nil }
                rows.append([module])
            }
        }
        if let first=pending { rows.append([first]) }
        return rows
    }
}
public extension PlannerPreferences {
    @discardableResult mutating func moveModule(_ kind: DashboardModule, to target: DashboardModule) -> Bool {
        guard kind != target, let from=modules.firstIndex(where:{$0.kind == kind}),
              let destination=modules.firstIndex(where:{$0.kind == target}) else { return false }
        let value=modules.remove(at:from)
        modules.insert(value,at:min(destination,modules.count))
        return true
    }
    mutating func moveModule(_ kind: DashboardModule, offset: Int) {
        guard let index=modules.firstIndex(where:{$0.kind == kind}) else { return }
        let target=index+offset
        guard modules.indices.contains(target) else { return }
        modules.swapAt(index,target)
    }
}
