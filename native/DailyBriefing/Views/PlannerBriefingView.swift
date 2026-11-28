import SwiftUI
import UniformTypeIdentifiers

struct PlannerBriefingView: View {
    @Bindable var controller: BriefingController
    @Bindable var settings: SettingsStore
    let items: [BriefingItem]
    let routes: [PlannerCommute]
    let travelMessage: String
    let now: Date
    var snapshot: BriefingSnapshot?
    var example = false
    let open: (DashboardModule) -> Void
    @State private var editing = false
    @State private var library = false
    private var modules: [ModuleConfiguration] { settings.value.planner.modules }
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            if editing {
                HStack {
                    Text("Edit dashboard").font(.headline)
                    Spacer()
                    Button("Add widget",systemImage:"plus") { library=true }
                    Button("Done") { editing=false }
                }.font(.caption)
            }
            if modules.isEmpty {
                ContentUnavailableView {
                    Label("Your briefing",systemImage:"square.grid.2x2")
                } description: { Text("Choose the widgets you want to see here.") } actions: {
                    Button("Add widget") { library=true }
                }
            }
            ForEach(Array(ModuleConfiguration.rows(modules).enumerated()),id:\.offset) { _,row in
                HStack(alignment:.top,spacing:12) {
                    ForEach(row) { config in
                        module(config)
                        if row.count == 1 && config.size == .small { Color.clear.frame(maxWidth:.infinity) }
                    }
                }
            }
            HStack {
                Button("Edit widgets",systemImage:"slider.horizontal.3") { editing.toggle() }
                Spacer()
                Button { Task { await controller.refresh() } } label: {
                    if controller.phase == .loading { ProgressView().tint(.cyan) }
                    else { Label("Refresh",systemImage:"arrow.clockwise") }
                }.disabled(example || controller.phase == .loading)
            }.font(.caption).foregroundStyle(.cyan).padding(.top,8)
        }
        .sheet(isPresented:$library) {
            NavigationStack { DashboardLibrary(settings:settings) }
        }
    }
    private func module(_ configuration:ModuleConfiguration) -> some View {
        PlannerModuleTile(configuration:configuration,items:items,routes:routes,
            travelMessage:travelMessage,section:section(configuration.kind.section),
            changes:snapshot?.changes ?? [],now:now,preferences:settings.value.planner,
            example:example,action:{ if editing { library=true } else { open(configuration.kind) } })
            .frame(maxWidth:.infinity).frame(height:configuration.size == .large ? 310 : 148)
            .overlay(alignment:.topTrailing) {
                if editing {
                    Menu {
                        sizeActions(configuration)
                        Button("Remove widget",role:.destructive) { settings.value.planner.modules.removeAll { $0.kind == configuration.kind } }
                    } label: {
                        Image(systemName:"ellipsis.circle.fill").font(.title3).padding(7)
                    }
                }
            }
            .contextMenu {
                Button("Edit dashboard",systemImage:"square.and.pencil") { editing=true }
                sizeActions(configuration)
                Button("Move earlier") { settings.value.planner.moveModule(configuration.kind,offset:-1) }
                Button("Move later") { settings.value.planner.moveModule(configuration.kind,offset:1) }
                Button("Remove widget",role:.destructive) { settings.value.planner.modules.removeAll { $0.kind == configuration.kind } }
            }
            .draggable(configuration.id)
            .dropDestination(for:String.self) { values,_ in
                guard editing, let value=values.first,let source=DashboardModule(rawValue:value) else { return false }
                return settings.value.planner.moveModule(source,to:configuration.kind)
            }
            .accessibilityAction(named:"Move earlier") { settings.value.planner.moveModule(configuration.kind,offset:-1) }
            .accessibilityAction(named:"Move later") { settings.value.planner.moveModule(configuration.kind,offset:1) }
    }
    @ViewBuilder private func sizeActions(_ configuration:ModuleConfiguration) -> some View {
        ForEach(ModuleSize.allCases,id:\.self) { size in
            Button("\(size.rawValue.capitalized) widget") {
                guard let index=settings.value.planner.modules.firstIndex(where:{$0.kind == configuration.kind}) else { return }
                settings.value.planner.modules[index].size=size
            }
        }
    }
    private func section(_ kind:SectionKind?) -> BriefingSection? {
        guard let kind else { return nil }
        if example {
            if kind == .weather {
                return BriefingSection(kind:kind,state:.ready,items:[
                    BriefingItem(id:"weather.current",title:"3° · Mostly cloudy",detail:"Example weather",source:"Example"),
                    BriefingItem(id:"weather.day",title:"High 6° · Low −1°",source:"Example")])
            }
            if kind == .schedule { return BriefingSection(kind:kind,state:.ready,items:PlannerExample.items) }
        }
        return snapshot?.sections.first(where:{$0.kind == kind})?.assessed(at:now)
    }
}
struct PlannerModuleTile: View {
    let configuration: ModuleConfiguration
    let items: [BriefingItem]
    let routes: [PlannerCommute]
    let travelMessage: String
    let section: BriefingSection?
    let changes: [String]
    let now: Date
    let preferences: PlannerPreferences
    var example = false
    let action: () -> Void
    private var kind: DashboardModule { configuration.kind }
    private var expanded: Bool { configuration.size != .small }
    private var next: BriefingItem? { items.first { ($0.end ?? $0.date ?? .distantPast) > now } }
    var body: some View {
        Button(action:action) {
            VStack(alignment:.leading,spacing:10) {
                HStack(spacing:7) {
                    GlowIcon(symbol:kind.symbol,glow:preferences.glow).font(.system(size:20))
                    Text(kind.title).font(.system(size:14,weight:.semibold)).lineLimit(2)
                    Spacer(minLength:0)
                    if expanded { Image(systemName:"chevron.right").font(.caption) }
                }
                contents
                Spacer(minLength:0)
            }
            .padding(14).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
            .background {
                if kind == .nextUp, let next {
                    PlannerArtwork(category:EventCategory.infer(next),style:preferences.artwork(for:next))
                        .opacity(0.55).clipShape(RoundedRectangle(cornerRadius:20))
                }
            }
            .plannerGlass(preferences.glassOpacity)
            .foregroundStyle(.white).contentShape(RoundedRectangle(cornerRadius:20))
        }.buttonStyle(.plain).accessibilityHint("Open \(kind.title) details")
    }
    @ViewBuilder private var contents: some View {
        switch kind {
        case .weather:
            if let section, [.ready,.partial,.stale].contains(section.state),
               let current=section.items.first(where:{$0.id == "weather.current"}) {
                HStack(alignment:.firstTextBaseline) {
                    Text(current.title.components(separatedBy:" · ").first ?? current.title).font(.system(size:38,weight:.medium))
                    if expanded { Text(current.title.components(separatedBy:" · ").dropFirst().joined(separator:" · ")).font(.subheadline) }
                }
                if let day=section.items.first(where:{$0.id.hasPrefix("weather.day")}) { Text(day.title).font(.system(size:11)).lineLimit(2) }
                if section.state == .stale { Text("Saved · stale").font(.caption2).foregroundStyle(.orange) }
                if configuration.size == .large {
                    ForEach(Array(section.items.filter{$0.id.hasPrefix("weather.hour")}.prefix(4))) { hour in
                        HStack { if let date=hour.date { Text(PlannerFormat.time(date,preferences)) }; Spacer(); Text(hour.title) }.font(.caption)
                    }
                }
            } else { unavailable(section?.message ?? "Connect local weather in Settings.") }
        case .nextUp:
            if let next {
                Text(next.title).font(.system(size:20,weight:.semibold)).lineLimit(expanded ? 2 : 1)
                if let date=next.date {
                    if date <= now { Text("Happening now").font(.caption) }
                    else { Text(date,style:.relative).font(.caption).monospacedDigit() }
                    Text(PlannerFormat.time(date,preferences)).font(.caption).foregroundStyle(.white.opacity(0.75))
                }
            } else { unavailable("No upcoming event on this date.") }
        case .schedule:
            let minutes=items.reduce(0) { $0+Int(max(0,($1.end ?? $1.date ?? now).timeIntervalSince($1.date ?? now))/60) }
            Text("\(items.count) events · \(minutes/60)h \(minutes%60)m").font(.system(size:17,weight:.medium))
            ForEach(Array(items.prefix(configuration.size == .large ? 5 : 2))) { item in
                HStack(spacing:6) {
                    Circle().fill(.cyan).frame(width:4,height:4)
                    Text(item.title).lineLimit(1)
                    if expanded,let date=item.date { Spacer(); Text(PlannerFormat.time(date,preferences)) }
                }.font(.system(size:11))
            }
            if items.isEmpty { Text("Your calendar and time blocks").font(.caption2).foregroundStyle(.white.opacity(0.65)) }
        case .commute:
            if let route=routes.first {
                Text(PlannerFormat.duration(route.start,route.end)).font(.system(size:22,weight:.semibold))
                Text("\(route.destination) · \(route.attribution)").font(.system(size:10)).lineLimit(2)
                CommuteRoad(trip:route,preferences:preferences).frame(height:12).padding(.top,0)
            } else { unavailable(travelMessage) }
        case .habits:
            habits
        case .email, .reminders, .news, .aviation, .sports:
            if let section, [.ready,.partial,.stale].contains(section.state) {
                Text("\(section.items.count) \(kind == .reminders ? "remaining" : "items")").font(.system(size:22,weight:.semibold))
                ForEach(Array(section.items.prefix(configuration.size == .large ? 5 : 2))) { item in
                    Text(item.title).font(.system(size:11)).lineLimit(expanded ? 2 : 1)
                }
                if section.state == .stale { Text("Saved · stale").font(.caption2).foregroundStyle(.orange) }
            } else { unavailable(section?.message ?? "This source is not connected.") }
        case .audio:
            Text("Your day, spoken").font(.system(size:20,weight:.semibold))
            Text("Listen, pause or continue your saved briefing.").font(.caption).foregroundStyle(.white.opacity(0.75))
            Image(systemName:"play.circle.fill").font(.system(size:25)).foregroundStyle(.cyan)
        case .changes:
            if changes.isEmpty { unavailable("No saved changes in the latest briefing.") }
            else { ForEach(Array(changes.prefix(configuration.size == .large ? 5 : 2)),id:\.self) { Text($0).font(.caption).lineLimit(2) } }
        case .goals:
            if preferences.goals.isEmpty { unavailable("Add a personal goal.") }
            else { ForEach(Array(preferences.goals.prefix(configuration.size == .large ? 5 : 2)),id:\.self) { Text($0).font(.caption).lineLimit(2) } }
        case .flightBridge:
            unavailable("Not connected. An authorized workplace feed is required.")
        }
    }
    private var habits: some View {
        VStack(alignment:.leading,spacing:4) {
            if expanded {
                habit("Workout",symbol:"dumbbell",value:"Unknown")
                habit("Food",symbol:"fork.knife",value:"— / — kcal")
                habit("Supplements",symbol:"pills",value:"— / — taken")
                habit("Sleep",symbol:"bed.double",value:"Not imported")
            } else {
                HStack { GlowIcon(symbol:"dumbbell"); GlowIcon(symbol:"fork.knife"); GlowIcon(symbol:"pills"); GlowIcon(symbol:"bed.double") }
                Text("No shared data").font(.caption)
            }
            Text("Open Logbook").font(.caption2).foregroundStyle(.white.opacity(0.7))
        }
    }
    private func habit(_ title:String,symbol:String,value:String) -> some View {
        HStack { Image(systemName:symbol).frame(width:18); Text(title); Spacer(); Text(value).foregroundStyle(.white.opacity(0.65)) }.font(.system(size:12))
    }
    private func unavailable(_ message:String) -> some View {
        VStack(alignment:.leading,spacing:7) {
            Text("—").font(.system(size:25,weight:.light)).foregroundStyle(.white.opacity(0.65))
            Text(message).font(.system(size:11)).foregroundStyle(.white.opacity(0.7)).lineLimit(configuration.size == .large ? 8 : expanded ? 4 : 3)
        }
    }
}
struct DashboardLibrary: View {
    @Bindable var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ScrollView {
            LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:14) {
                ForEach(DashboardModule.allCases) { module in
                    let added=settings.value.planner.modules.contains{$0.kind == module}
                    Button {
                        guard !added else { return }
                        settings.value.planner.modules.append(ModuleConfiguration(module))
                    } label: {
                        VStack(alignment:.leading,spacing:12) {
                            GlowIcon(symbol:module.symbol).font(.title2)
                            Text(module.title).font(.headline)
                            Label(added ? "Added" : "Add widget",systemImage:added ? "checkmark" : "plus").font(.caption)
                            Text("Small · Medium · Large").font(.system(size:10)).foregroundStyle(.white.opacity(0.7))
                        }.frame(maxWidth:.infinity,minHeight:120,alignment:.leading).padding(16).plannerGlass()
                    }.buttonStyle(.plain).disabled(added)
                }
            }.padding(20)
        }.background { PlannerBackdrop(preferences:settings.value.planner,now:Date()) }
            .foregroundStyle(.white).navigationTitle("Widget library")
            .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() } } }
    }
}
