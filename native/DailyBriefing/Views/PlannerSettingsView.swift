import SwiftUI
import PhotosUI

struct PlannerSettingsView: View {
    @Bindable var settings: SettingsStore
    @Bindable var controller: BriefingController
    @State private var preview = false
    var body: some View {
        List {
            Section {
                NavigationLink { AppearanceStudio(settings:settings) } label: { Label("Appearance",systemImage:"paintpalette") }
                NavigationLink { DashboardSettings(settings:settings) } label: { Label("Dashboard",systemImage:"square.grid.2x2") }
                NavigationLink { DailyRoutineSettings(settings:settings,controller:controller) } label: { Label("Daily Routine",systemImage:"sunrise") }
                NavigationLink { PlanningSettings(settings:settings) } label: { Label("Intelligent Planning",systemImage:"sparkles") }
            }
            Section {
                NavigationLink { PlannerIntegrations(settings:settings,controller:controller) } label: { Label("Integrations",systemImage:"point.3.connected.trianglepath.dotted") }
                NavigationLink { PlannerNotificationSettings(settings:settings) } label: { Label("Notifications",systemImage:"bell") }
                NavigationLink { PlannerAudioView(controller:controller,settings:settings) } label: { Label("Audio Briefing",systemImage:"waveform") }
                NavigationLink { HistoryView(controller:controller) } label: { Label("Archive",systemImage:"archivebox") }
                NavigationLink { PlannerPrivacySettings(settings:settings,controller:controller) } label: { Label("Privacy & Data",systemImage:"hand.raised") }
            }
            Section("Existing controls") {
                NavigationLink("Source cards, sharing & read/pin controls") { DashboardView(controller:controller,settings:settings) }
                NavigationLink("All source and delivery preferences") { SettingsView(settings:settings,controller:controller) }
            }
            Section {
                Button("Preview approved example",systemImage:"eye") { preview=true }
                Text("The example uses temporary sample events. It does not replace your schedule or archive.").font(.caption).foregroundStyle(.secondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background { PlannerBackdrop(preferences:settings.value.planner,now:Date()) }
        .navigationTitle("Settings")
        .sheet(isPresented:$preview) {
            PlannerShell(controller:controller,settings:settings,example:true)
        }
    }
}
struct AppearanceStudio: View {
    @Bindable var settings: SettingsStore
    @State private var candidate = PlannerTheme.adaptive
    @State private var photo: PhotosPickerItem?
    @State private var error: String?
    private var preview: PlannerPreferences {
        var value=settings.value.planner; value.theme=candidate; return value
    }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:22) {
                ZStack {
                    PlannerBackdrop(preferences:preview,now:Date())
                    VStack(alignment:.leading,spacing:12) {
                        Text("My Day").font(.title2.bold())
                        HStack { GlowIcon(symbol:"sunrise",color:.green); Text("Your day, your way").font(.caption) }
                        HStack { Image(systemName:"calendar"); Text("Schedule").font(.subheadline); Spacer(); Image(systemName:"chevron.right") }
                            .padding(14).plannerGlass(preview.glassOpacity)
                    }.padding(22)
                }.frame(height:210).clipShape(RoundedRectangle(cornerRadius:22))
                themeSection("Essentials",themes:PlannerTheme.allCases.filter{ !$0.immersive })
                themeSection("Immersive",themes:PlannerTheme.allCases.filter(\.immersive))
                Button("Apply \(candidate.title)") { settings.value.planner.theme=candidate }
                    .buttonStyle(.borderedProminent).frame(maxWidth:.infinity)
                Button("Reset to Default Adaptive") { candidate = .adaptive; settings.value.planner.theme = .adaptive }
                GroupBox("Personal background") {
                    VStack(alignment:.leading,spacing:12) {
                        PhotosPicker(selection:$photo,matching:.images) { Label("Choose photo",systemImage:"photo") }
                        if settings.value.planner.background.photo != nil {
                            Button("Remove custom background") { settings.value.planner.background.photo=nil }
                            labeledSlider("Horizontal position",value:$settings.value.planner.background.positionX,range:0...1)
                            labeledSlider("Vertical position",value:$settings.value.planner.background.positionY,range:0...1)
                            labeledSlider("Blur",value:$settings.value.planner.background.blur,range:0...30)
                            labeledSlider("Darkness",value:$settings.value.planner.background.darkness,range:0...0.85)
                            labeledSlider("Saturation",value:$settings.value.planner.background.saturation,range:0...2)
                        }
                        Text("Imported photos stay in the app's local storage. Backgrounds apply to Today and Briefing.").font(.caption).foregroundStyle(.secondary)
                    }.padding(.vertical,8)
                }
                GroupBox("Glass & display") {
                    VStack(alignment:.leading,spacing:12) {
                        labeledSlider("Glass transparency",value:$settings.value.planner.glassOpacity,range:0.1...0.7)
                        labeledSlider("Icon glow",value:$settings.value.planner.glow,range:0...1)
                        Picker("Appearance",selection:$settings.value.appearance) {
                            Text("System").tag("system"); Text("Light").tag("light"); Text("Dark").tag("dark")
                        }
                        Toggle("24-hour time",isOn:$settings.value.planner.use24Hour)
                        Text("Adaptive uses fresh sunrise/sunset and weather where available, with a local-time fallback. Reduce Motion is respected.").font(.caption).foregroundStyle(.secondary)
                    }.padding(.vertical,8)
                }
                if let error { Text(error).foregroundStyle(.orange) }
            }.padding(20)
        }
        .background { PlannerBackdrop(preferences:settings.value.planner,now:Date()) }
        .foregroundStyle(.white).navigationTitle("Appearance")
        .onAppear { candidate=settings.value.planner.theme }
        .task(id:photo) {
            guard let photo else { return }
            do {
                if let data=try await photo.loadTransferable(type:Data.self) {
                    try Task.checkCancellation()
                    settings.value.planner.background.photo=try PlannerArtworkStore.save(data)
                }
            } catch is CancellationError { }
            catch { self.error=error.localizedDescription }
        }
    }
    private func themePreview(_ theme:PlannerTheme) -> PlannerPreferences {
        var copy=preview; copy.theme=theme; return copy
    }
    private func themeSection(_ title:String,themes:[PlannerTheme]) -> some View {
        VStack(alignment:.leading,spacing:12) {
            Text(title).font(.headline)
            LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:12) {
                ForEach(themes) { theme in
                    Button { candidate=theme } label: {
                        VStack(alignment:.leading,spacing:8) {
                            ZStack {
                                PlannerBackdrop(preferences:themePreview(theme),now:Date())
                                VStack(alignment:.leading,spacing:6) {
                                    Text("My Day").font(.system(size:12,weight:.semibold))
                                    Capsule().fill(.cyan.opacity(0.5)).frame(width:50,height:4)
                                    RoundedRectangle(cornerRadius:7).fill(.white.opacity(0.1)).frame(height:24)
                                }.padding(12)
                            }.frame(height:95).clipShape(RoundedRectangle(cornerRadius:13))
                            HStack {
                                Text(theme.title).font(.system(size:12,weight:.medium)).lineLimit(2)
                                Spacer(minLength:0)
                                if candidate == theme { Image(systemName:"checkmark.circle.fill").foregroundStyle(.cyan) }
                            }
                        }.padding(8).plannerGlass(selected:candidate == theme)
                    }.buttonStyle(.plain).accessibilityAddTraits(candidate == theme ? .isSelected : [])
                }
            }
        }
    }
    private func labeledSlider(_ name:String,value:Binding<Double>,range:ClosedRange<Double>) -> some View {
        VStack(alignment:.leading,spacing:3) { Text(name).font(.caption); Slider(value:value,in:range).accessibilityLabel(name) }
    }
}
struct DashboardSettings: View {
    @Bindable var settings: SettingsStore
    @State private var library = false
    @State private var reset = false
    var body: some View {
        List {
            Section {
                Button("Widget library",systemImage:"plus") { library=true }
                Text("Drag handles reorder widgets. Each size has its own layout.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Your dashboard") {
                ForEach(settings.value.planner.modules) { config in
                    VStack(alignment:.leading,spacing:8) {
                        Label(config.kind.title,systemImage:config.kind.symbol)
                        Picker("Size",selection:Binding(
                            get:{ settings.value.planner.modules.first(where:{$0.id == config.id})?.size ?? .small },
                            set:{ size in
                                if let i=settings.value.planner.modules.firstIndex(where:{$0.id == config.id}) { settings.value.planner.modules[i].size=size }
                            })) {
                                ForEach(ModuleSize.allCases,id:\.self) { Text($0.rawValue.capitalized).tag($0) }
                            }.pickerStyle(.segmented)
                    }.padding(.vertical,4)
                }
                .onMove { settings.value.planner.modules.move(fromOffsets:$0,toOffset:$1) }
                .onDelete { settings.value.planner.modules.remove(atOffsets:$0) }
            }
            Section {
                Button("Reset dashboard to defaults") { reset=true }
            }
        }
        .environment(\.editMode,.constant(.active)).navigationTitle("Dashboard")
        .sheet(isPresented:$library) { NavigationStack { DashboardLibrary(settings:settings) } }
        .confirmationDialog("Restore the default widgets?",isPresented:$reset,titleVisibility:.visible) {
            Button("Restore defaults") { settings.value.planner.modules=ModuleConfiguration.defaults }
        }
    }
}
struct RoutineTimePicker: View {
    let title: String
    @Binding var minutes: Int
    var body: some View {
        DatePicker(title,selection:Binding(get:{
            Calendar.current.date(bySettingHour:minutes/60,minute:minutes%60,second:0,of:Date()) ?? Date()
        },set:{ value in
            let c=Calendar.current.dateComponents([.hour,.minute],from:value)
            minutes=(c.hour ?? 0)*60+(c.minute ?? 0)
        }),displayedComponents:.hourAndMinute)
    }
}
struct DailyRoutineSettings: View {
    @Bindable var settings: SettingsStore
    @Bindable var controller: BriefingController
    @State private var overrideDay = Date()
    @State private var overrideRoutine = DailyRoutine()
    var body: some View {
        Form {
            Section("Default routine") {
                RoutineTimePicker(title:"Wake",minutes:$settings.value.planner.routine.wakeMinute)
                RoutineTimePicker(title:"Bedtime",minutes:$settings.value.planner.routine.bedtimeMinute)
                Text("A bedtime at or before wake is on the following calendar day.").font(.caption).foregroundStyle(.secondary)
                Toggle("24-hour time",isOn:$settings.value.planner.use24Hour)
                VStack(alignment:.leading) {
                    Text("Timeline zoom").font(.caption)
                    Slider(value:$settings.value.planner.timelineZoom,in:0.35...1.5)
                }
            }
            Section("Date-specific routine") {
                DatePicker("Day",selection:$overrideDay,displayedComponents:.date)
                RoutineTimePicker(title:"Wake",minutes:$overrideRoutine.wakeMinute)
                RoutineTimePicker(title:"Bedtime",minutes:$overrideRoutine.bedtimeMinute)
                Button("Save this day's routine") {
                    settings.value.planner.routineOverrides[DayGeometry.dayKey(overrideDay,calendar:.current)]=overrideRoutine
                }
                ForEach(settings.value.planner.routineOverrides.keys.sorted(),id:\.self) { key in
                    HStack { Text(key); Spacer(); Button("Remove") { settings.value.planner.routineOverrides.removeValue(forKey:key) }.font(.caption) }
                }
            }
            Section("Travel") {
                Toggle("Estimate travel with Apple Maps",isOn:$settings.value.planner.travelEnabled)
                TextField("Starting address",text:$settings.value.planner.travelOrigin)
                Picker("Mode",selection:$settings.value.planner.travelMode) {
                    Text("Driving").tag("driving"); Text("Walking").tag("walking"); Text("Transit").tag("transit")
                }
                Stepper("Arrival buffer: \(settings.value.planner.arrivalBuffer) min",value:$settings.value.planner.arrivalBuffer,in:0...120,step:5)
                Text("When enabled, entered addresses are sent to Apple Maps to estimate routes. Travel duration and arrival buffer remain separate. No continuous GPS tracking is used.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Briefing delivery") {
                NavigationLink("Work calendar, manual shifts & delivery schedule") { SettingsView(settings:settings,controller:controller) }
            }
        }.navigationTitle("Daily Routine")
            .onAppear { overrideRoutine=settings.value.planner.routine }
            .onChange(of:overrideDay) { _,day in overrideRoutine=settings.value.planner.routine(on:day,calendar:.current) }
    }
}
struct PlanningSettings: View {
    @Bindable var settings: SettingsStore
    var body: some View {
        Form {
            Toggle("Show scheduling suggestions",isOn:$settings.value.planner.suggestionsEnabled)
            Stepper("Breaks between blocks: \(settings.value.planner.planningBreak) min",value:$settings.value.planner.planningBreak,in:0...60,step:5)
            Section("Task duration estimates") {
                Text("Open a reminder and enable time planning to choose its duration. Suggestions use available waking time, travel and arrival buffers, quiet hours and your confirmed commitments. Accept a suggestion to create a local time block.").font(.subheadline)
                Button("Restore dismissed suggestions") { settings.value.planner.dismissedSuggestions=[] }
            }
        }.navigationTitle("Intelligent Planning")
    }
}
struct PlannerNotificationSettings: View {
    @Bindable var settings: SettingsStore
    @State private var error: String?
    var body: some View {
        Form {
            Toggle("Briefing reminders",isOn:$settings.value.notificationsEnabled)
                .onChange(of:settings.value.notificationsEnabled) { _,enabled in
                    Task {
                        do {
                            if enabled { settings.value.notificationsEnabled=try await NotificationService.request() }
                            if !settings.value.notificationsEnabled { try await NotificationService.schedule(dates:[],preferences:settings.value) }
                        } catch { self.error=error.localizedDescription; settings.value.notificationsEnabled=false }
                    }
                }
            Toggle("Quiet hours",isOn:$settings.value.notificationPolicy.quietEnabled)
            if settings.value.notificationPolicy.quietEnabled {
                RoutineTimePicker(title:"Quiet from",minutes:$settings.value.notificationPolicy.quietStart)
                RoutineTimePicker(title:"Until",minutes:$settings.value.notificationPolicy.quietEnd)
            }
            Text("Quiet hours skip reminders. Local reminders invite you to open and refresh; background execution is scheduled by iOS.").font(.caption).foregroundStyle(.secondary)
            if let error { Text(error).foregroundStyle(.orange) }
        }.navigationTitle("Notifications")
    }
}
struct PlannerIntegrations: View {
    @Bindable var settings: SettingsStore
    @Bindable var controller: BriefingController
    @State private var message: String?
    var body: some View {
        List {
            Section("Calendar & reminders") {
                Button("Allow calendars") {
                    Task { do { try await controller.calendar.request(); message="Calendar access updated." }
                        catch { message=error.localizedDescription } }
                }
                ForEach(controller.calendar.calendars,id:\.calendarIdentifier) { calendar in
                    Toggle(calendar.title,isOn:Binding(get:{settings.value.calendarIDs.contains(calendar.calendarIdentifier)},set:{ enabled in
                        if enabled { settings.value.calendarIDs.insert(calendar.calendarIdentifier) }
                        else { settings.value.calendarIDs.remove(calendar.calendarIdentifier) }
                    }))
                }
                Button("Allow Reminders") {
                    Task { do { try await controller.calendar.requestReminders(); await controller.sourceUpdated([.tasks]); message="Reminders access updated." }
                        catch { message=error.localizedDescription } }
                }
            }
            Section("Weather") {
                Button("Allow location for local weather") { controller.location.request() }
                Text("WeatherKit needs the configured capability and location permission. Denied, offline and stale states are shown in the weather widget.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Logbook") {
                Text("No shared habits-data contract is configured. Workout, food, supplements and sleep stay unknown until verified data is available.")
                Text("Compatible Logbook links can open food, training and history. Missing or unsupported destinations show a fallback.").font(.caption).foregroundStyle(.secondary)
            }
            Section("FlightBridge") {
                Text("Not connected")
                Text("Requires an authorized, shift-scoped workplace feed and a documented provider contract. Public airport arrivals cannot supply this integration.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Existing sources & credentials") {
                NavigationLink("Email, sports, news, aviation, AI & monitoring") { SettingsView(settings:settings,controller:controller) }
                Text("AI and monitoring credentials remain in Keychain and scoped to their HTTPS origin.").font(.caption).foregroundStyle(.secondary)
            }
            if let message { Text(message).font(.caption) }
        }.navigationTitle("Integrations")
    }
}
struct PlannerPrivacySettings: View {
    @Bindable var settings: SettingsStore
    @Bindable var controller: BriefingController
    var body: some View {
        Form {
            Section("Storage") {
                Toggle("iCloud sync (restart required)",isOn:$settings.value.cloudSync)
                Text("CloudKit requires a configured signed container. Existing local storage remains the default.").font(.caption).foregroundStyle(.secondary)
                Stepper("Keep history: \(settings.value.retentionDays) days",value:$settings.value.retentionDays,in:7...365)
                Text("Pinned records and recovery originals are retained. Personal artwork stays local.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Recovery & permissions") {
                if let notice=settings.recoveryNotice { Text(notice).font(.caption) }
                if settings.recoveryRequired {
                    Button("Restore last readable settings") { settings.restoreLastGood() }
                    Button("Keep current; preserve recovery original") { settings.keepCurrentSettings() }
                }
                Button("Open system privacy settings") {
                    if let url=URL(string:UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                Button("End shift Live Activity") { Task { await ShiftActivities.endAll() } }
            }
            Section("Export") {
                if let snapshot=controller.snapshot { ShareLink("Share current visible briefing",item:controller.visible(snapshot).summaryText) }
                NavigationLink("Browse saved editions") { HistoryView(controller:controller) }
            }
        }.navigationTitle("Privacy & Data")
    }
}
