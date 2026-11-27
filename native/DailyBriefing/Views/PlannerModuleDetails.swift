import SwiftUI
import AVFoundation

struct PlannerModuleDetail: View {
    let module: DashboardModule
    @Bindable var controller: BriefingController
    @Bindable var settings: SettingsStore
    let routes: [PlannerCommute]
    let travelMessage: String
    let items: [BriefingItem]
    var snapshot: BriefingSnapshot?
    var readOnly = false
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Group {
            switch module {
            case .reminders: PlannerTasksView(controller:controller,settings:settings)
            case .habits: PlannerHabitsView()
            case .goals: PlannerGoalsView(settings:settings)
            case .audio: PlannerAudioView(controller:controller,settings:settings)
            case .commute:
                List {
                    if routes.isEmpty { ContentUnavailableView("Route unavailable",systemImage:"car",description:Text(travelMessage)) }
                    ForEach(routes) { route in
                        VStack(alignment:.leading,spacing:8) {
                            Text(route.destination).font(.headline)
                            Text("\(PlannerFormat.time(route.start,settings.value.planner)) – \(PlannerFormat.time(route.end,settings.value.planner))")
                            Text("\(PlannerFormat.duration(route.start,route.end)) travel · \(route.bufferMinutes) min arrival buffer separately").font(.caption)
                            Text(route.attribution).font(.caption).foregroundStyle(.secondary)
                        }.padding(.vertical,8)
                    }
                    NavigationLink("Travel preferences") { DailyRoutineSettings(settings:settings,controller:controller) }
                }
            case .nextUp, .schedule:
                List {
                    ForEach(items) { item in
                        NavigationLink {
                            PlannerEventDetail(item:item,settings:settings,controller:controller,readOnly:readOnly)
                        } label: {
                            VStack(alignment:.leading,spacing:6) {
                                Label(item.title,systemImage:EventCategory.infer(item).symbol)
                                if let date=item.date { Text(date.formatted(date:.abbreviated,time:.shortened)).font(.caption).foregroundStyle(.secondary) }
                            }.padding(.vertical,4)
                        }
                    }
                    if items.isEmpty { Text("No saved or connected events on this date.").foregroundStyle(.secondary) }
                }
            case .flightBridge:
                List {
                    ContentUnavailableView("Connect FlightBridge",systemImage:"airplane",
                        description:Text("An authorized workplace data feed and provider contract are required. No operational data source is configured."))
                    NavigationLink("Integration settings") { PlannerIntegrations(settings:settings,controller:controller) }
                }
            case .changes:
                List {
                    ForEach(snapshot?.changes ?? [],id:\.self) { Text($0) }
                    if snapshot?.changes.isEmpty != false {
                        Text("No changes in the latest saved briefing.").foregroundStyle(.secondary)
                    }
                    Text("Compared with the preceding saved briefing.").font(.caption).foregroundStyle(.secondary)
                }
            default:
                if let kind=module.section { PlannerSourceDetail(kind:kind,controller:controller,settings:settings,suppliedSnapshot:snapshot,useCurrent:false) }
            }
        }
        .scrollContentBackground(.hidden)
        .background { PlannerBackdrop(preferences:settings.value.planner,now:Date()) }
        .preferredColorScheme(.dark)
        .navigationTitle(module.title)
        .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() } } }
    }
}
struct PlannerSourceDetail: View {
    let kind: SectionKind
    @Bindable var controller: BriefingController
    @Bindable var settings: SettingsStore
    var suppliedSnapshot: BriefingSnapshot?
    var useCurrent = true
    private var snapshot: BriefingSnapshot? { useCurrent ? controller.snapshot : suppliedSnapshot }
    @State private var message: String?
    private var section: BriefingSection? { snapshot.flatMap { controller.visible($0,historical:!useCurrent).sections.first(where:{$0.kind == kind})?.assessed(at:Date()) } }
    var body: some View {
        List {
            if let section {
                Section {
                    Label(section.state.rawValue.capitalized,systemImage:section.state == .ready ? "checkmark.circle" : "info.circle")
                        .foregroundStyle(section.state == .ready ? .green : .orange)
                    if !section.message.isEmpty { Text(section.message) }
                    if let date=section.fetchedAt { Text("Saved \(date.formatted(date:.abbreviated,time:.shortened))").font(.caption).foregroundStyle(.secondary) }
                }
                ForEach(section.items) { item in
                    Group {
                        if kind == .schedule {
                            NavigationLink { PlannerEventDetail(item:item,settings:settings,controller:controller) } label: { ItemRow(item:item,pinned:snapshot?.pinnedItems.contains(item.id) == true) }
                        } else { ItemRow(item:item,pinned:snapshot?.pinnedItems.contains(item.id) == true) }
                    }
                    .contextMenu {
                        Button(snapshot?.pinnedItems.contains(item.id) == true ? "Unpin" : "Pin",systemImage:"pin") {
                            guard var copy=snapshot else { return }
                            if !copy.pinnedItems.insert(item.id).inserted { copy.pinnedItems.remove(item.id) }
                            controller.update(copy)
                        }
                        if item.isShift {
                            Button("Start shift countdown") { Task {
                                do { try await ShiftActivities.start(item) }
                                catch { message=error.localizedDescription }
                            } }
                        }
                    }
                }
                Section {
                    Button(snapshot?.readSections.contains(kind) == true ? "Mark unread" : "Mark read") {
                        guard var copy=snapshot else { return }
                        if !copy.readSections.insert(kind).inserted { copy.readSections.remove(kind) }
                        controller.update(copy)
                    }
                    Button("Refresh source") { Task { await controller.refresh(only:kind) } }
                    if let snapshot=snapshot { ShareLink("Share visible briefing",item:controller.visible(snapshot).summaryText) }
                }
            } else {
                ContentUnavailableView("Source unavailable",systemImage:kind.symbol,description:Text("Enable this source in Information cards and refresh your briefing."))
            }
            if let message { Text(message).foregroundStyle(.orange) }
        }
        .navigationTitle(kind.title)
    }
}
struct PlannerAudioView: View {
    @Bindable var controller: BriefingController
    @Bindable var settings: SettingsStore
    @State private var sectionIndex = 0
    private var sections: [BriefingSection] {
        controller.snapshot.map { controller.visible($0).sections } ?? []
    }
    var body: some View {
        Form {
            Section {
                HStack(spacing:20) {
                    Button("Listen",systemImage:"play.fill") {
                        sectionIndex=0
                        controller.speech.play(sections.map{$0.spokenText(at:Date())}.joined(separator:"\n"),preferences:settings.value)
                    }.disabled(sections.isEmpty)
                    Button("Pause",systemImage:"pause.fill") { controller.speech.pause() }.labelStyle(.iconOnly)
                    Button("Resume",systemImage:"playpause.fill") { controller.speech.resume() }.labelStyle(.iconOnly)
                    Button("Stop",systemImage:"stop.fill") { controller.speech.stop() }.labelStyle(.iconOnly)
                }.buttonStyle(.borderless)
                Button("Next section",systemImage:"forward.end.fill") {
                    guard !sections.isEmpty else { return }
                    sectionIndex=(sectionIndex+1)%sections.count
                    controller.speech.play(sections[sectionIndex].spokenText(at:Date()),preferences:settings.value)
                }.disabled(sections.isEmpty)
            }
            Section("Voice") {
                Slider(value:$settings.value.speechRate,in:0.3...0.6) { Text("Speech rate") }
                Picker("Voice",selection:$settings.value.voiceID) {
                    Text("Default").tag("")
                    ForEach(AVSpeechSynthesisVoice.speechVoices(),id:\.identifier) { Text("\($0.name) · \($0.language)").tag($0.identifier) }
                }
            }
            Section("Saved briefing") {
                ForEach(sections) { section in
                    VStack(alignment:.leading,spacing:6) {
                        Text(section.kind.title).font(.headline)
                        Text(section.spokenText(at:Date())).font(.subheadline)
                    }
                }
            }
            NavigationLink("Summary length, consent and source settings") { SettingsView(settings:settings,controller:controller) }
        }.navigationTitle("Audio Briefing")
    }
}
struct PlannerHabitsView: View {
    @State private var message: String?
    var body: some View {
        List {
            Section {
                Text("No verified Logbook data is connected.").font(.headline)
                Text("Daily Briefing cannot read Logbook's private sandbox or its separate App Group. A supported sharing contract is needed to show completion, calories, supplements and sleep.").font(.caption).foregroundStyle(.secondary)
            }
            habit("Workout",symbol:"dumbbell",value:"Unknown",route:"training")
            habit("Food",symbol:"fork.knife",value:"Consumed / goal unavailable",route:"food")
            habit("Supplements",symbol:"pills",value:"Taken / scheduled unavailable",route:nil)
            habit("Sleep",symbol:"bed.double",value:"Duration unavailable",route:nil)
            if let message { Text(message).font(.caption).foregroundStyle(.orange) }
        }.navigationTitle("Habits")
    }
    private func habit(_ title:String,symbol:String,value:String,route:String?) -> some View {
        VStack(alignment:.leading,spacing:8) {
            Label(title,systemImage:symbol).font(.headline)
            Text(value).font(.subheadline).foregroundStyle(.secondary)
            Button(route == nil ? "Open Logbook Home" : "Open Logbook \(title.lowercased())") {
                guard let url=URL(string:"logbook://\(route ?? "")"),
                      UIApplication.shared.canOpenURL(url) else {
                    message="This Logbook build is unavailable or has not registered a compatible app link. Open Logbook from the Home Screen."
                    return
                }
                UIApplication.shared.open(url,options:[:]) { opened in
                    if !opened { message="Logbook could not be opened. Open it from the Home Screen." }
                }
            }
            if route == nil { Text("A direct \(title.lowercased()) route is not available in the inspected Logbook contract.").font(.caption).foregroundStyle(.secondary) }
        }.padding(.vertical,7)
    }
}
struct PlannerGoalsView: View {
    @Bindable var settings: SettingsStore
    @State private var title = ""
    var body: some View {
        Form {
            Section("Personal goals") {
                ForEach(settings.value.planner.goals,id:\.self) { goal in
                    Toggle(goal,isOn:Binding(
                        get:{ settings.value.planner.completedGoals.contains(goal) },
                        set:{ done in
                            if done { settings.value.planner.completedGoals.insert(goal) }
                            else { settings.value.planner.completedGoals.remove(goal) }
                        }))
                }.onDelete { indices in
                    let removed=indices.map{settings.value.planner.goals[$0]}
                    settings.value.planner.goals.remove(atOffsets:indices)
                    settings.value.planner.completedGoals.subtract(removed)
                }
            }
            Section {
                TextField("New personal goal",text:$title)
                Button("Add goal") {
                    let value=title.trimmingCharacters(in:.whitespaces)
                    guard !value.isEmpty,!settings.value.planner.goals.contains(value) else { return }
                    settings.value.planner.goals.append(value); title=""
                }.disabled(title.trimmingCharacters(in:.whitespaces).isEmpty)
            }
        }.navigationTitle("Goals")
    }
}
