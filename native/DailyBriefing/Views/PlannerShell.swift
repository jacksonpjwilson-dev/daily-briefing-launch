import SwiftUI
import SwiftData

struct PlannerShell: View {
    @Bindable var controller: BriefingController
    @Bindable var settings: SettingsStore
    var example = false
    @Query private var history: [SavedBriefing]
    @State private var selectedDate = Calendar.current.startOfDay(for:Date())
    @State private var page = 0
    @State private var settingsPresented = false
    @State private var datePresented = false
    @State private var addingEvent = false
    @State private var suggestion: PlannerBlock?
    @State private var proposedStart: Date?
    @State private var proposedEnd: Date?
    @State private var selectedEvent: BriefingItem?
    @State private var selectedModule: DashboardModule?
    @State private var travel = PlannerTravelService()
    @State private var travelDay = Date.distantPast
    @State private var dayItems: [BriefingItem] = []
    @State private var loadedDay = Date.distantPast
    @Environment(\.dismiss) private var dismiss
    private var preferences: PlannerPreferences { settings.value.planner }
    private var day: Date { example ? PlannerExample.day : selectedDate }
    private var items: [BriefingItem] {
        if example { return PlannerExample.items }
        guard controller.accessPolicy.enabled.contains(.schedule) else { return [] }
        if day < Calendar.current.startOfDay(for:Date()) {
            let saved = history.compactMap(\.snapshot).filter {
                Calendar.current.isDate($0.target?.dayStart ?? $0.generatedAt,inSameDayAs:day)
            }.max { $0.generatedAt < $1.generatedAt }
            return saved.map { controller.visible($0,historical:true).sections.first(where: { $0.kind == .schedule })?.items ?? [] } ?? []
        }
        return Calendar.current.isDate(loadedDay,inSameDayAs:day) ? dayItems : []
    }
    private var daySnapshot: BriefingSnapshot? {
        guard !example else { return nil }
        if Calendar.current.isDateInToday(day) { return controller.snapshot.map { controller.visible($0) } }
        return history.compactMap(\.snapshot).filter {
            Calendar.current.isDate($0.target?.dayStart ?? $0.generatedAt,inSameDayAs:day)
        }.max { $0.generatedAt < $1.generatedAt }.map { controller.visible($0,historical:true) }
    }
    private var commutes: [PlannerCommute] {
        if example { return [PlannerExample.commute] }
        guard controller.accessPolicy.enabled.contains(.schedule),preferences.travelEnabled,
              Calendar.current.isDate(travelDay,inSameDayAs:day), day >= Calendar.current.startOfDay(for:Date()) else { return [] }
        return travel.routes
    }
    var body: some View {
        TimelineView(.periodic(from:Date(),by:30)) { clock in
            let now=example ? PlannerExample.now : clock.date
            ZStack {
                PlannerBackdrop(preferences:preferences,now:now,weather:controller.snapshot?.sections.first(where:{$0.kind == .weather}))
                VStack(spacing:0) {
                    header
                    dateStrip
                    if !example && settings.recoveryRequired {
                        Button { settingsPresented=true } label: {
                            Label("Saved settings need recovery. Review Privacy & Data.",systemImage:"exclamationmark.shield")
                                .font(.caption).foregroundStyle(.orange).padding(10)
                        }
                    } else if !example, let message=controller.errorMessage {
                        Label(message,systemImage:"exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
                            .lineLimit(3).padding(.horizontal,20).padding(.bottom,8)
                    }
                    Rectangle().fill(.cyan.opacity(0.15)).frame(height:0.5).padding(.horizontal,20)
                    ScrollView {
                        Group {
                            if page == 0 {
                                PlannerTodayView(items:items,commutes:commutes,date:day,now:now,preferences:preferences,
                                    emptyMessage:emptyMessage,open:{ proposedStart=nil; proposedEnd=nil; selectedEvent=$0 },add:{ addingEvent=true },editable:!example && day >= Calendar.current.startOfDay(for:Date()) && controller.accessPolicy.enabled.contains(.schedule),propose:{ item,start,end in
                                        guard !example else { return }; proposedStart=start; proposedEnd=end; selectedEvent=item
                                    })
                                if !example && day >= Calendar.current.startOfDay(for:Date()) { suggestions(now:now) }
                            } else {
                                PlannerBriefingView(controller:controller,settings:settings,items:items,routes:commutes,travelMessage:travel.message,now:now,snapshot:daySnapshot,example:example,open:{ selectedModule=$0 })
                            }
                        }.padding(.horizontal,20).padding(.top,18).padding(.bottom,20)
                    }.scrollIndicators(.hidden).refreshable { if !example { await controller.refresh() } }
                }
            }
            .foregroundStyle(.white)
            .safeAreaInset(edge:.bottom,spacing:0) { dock.padding(.bottom,8) }
            .toolbar(.hidden,for:.navigationBar)
            .preferredColorScheme(.dark)
        }
        .onReceive(NotificationCenter.default.publisher(for:IntentRouter.notification)) { _ in page=0 }
        .onOpenURL { _ in page=0 }
        .task(id:scheduleKey) {
            guard !example, day >= Calendar.current.startOfDay(for:Date()),
                  controller.accessPolicy.enabled.contains(.schedule) else { dayItems=[]; return }
            let routine=preferences.routine(on:day,calendar:.current)
            let geometry=DayGeometry(day:day,routine:routine,pointsPerMinute:preferences.timelineZoom,calendar:.current)
            dayItems=controller.calendar.events(preferences:settings.value,from:Calendar.current.startOfDay(for:day),
                to:max(Calendar.current.date(byAdding:.day,value:1,to:day)!,geometry.bedtime))
            loadedDay=day
        }
        .task(id:travelKey) {
            guard !example, controller.accessPolicy.enabled.contains(.schedule),
                  day >= Calendar.current.startOfDay(for:Date()) else { return }
            let requestedDay=day
            await travel.refresh(items:items,preferences:preferences)
            if !Task.isCancelled { travelDay=requestedDay }
        }
        .sheet(isPresented:$settingsPresented) {
            NavigationStack {
                PlannerSettingsView(settings:settings,controller:controller)
                    .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { settingsPresented=false } } }
            }
        }
        .sheet(isPresented:$datePresented) {
            NavigationStack {
                DatePicker("Choose a day",selection:$selectedDate,
                    in:...DayGeometry.maximumDay(now:Date(),calendar:.current),displayedComponents:.date)
                    .datePickerStyle(.graphical).padding()
                    .navigationTitle("Your calendar")
                    .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { datePresented=false } } }
            }.presentationDetents([.medium,.large])
        }
        .sheet(item:$selectedEvent) { item in
            NavigationStack {
                PlannerEventDetail(item:item,settings:settings,controller:controller,
                    readOnly:example || day < Calendar.current.startOfDay(for:Date()),proposedStart:proposedStart,proposedEnd:proposedEnd)
            }
        }
        .sheet(isPresented:$addingEvent) {
            NavigationStack {
                PlannerBlockEditor(block:PlannerBlock(title:"",start:day.addingTimeInterval(12*3600),end:day.addingTimeInterval(13*3600)),busy:items) { block in
                    guard !example else { return }
                    settings.value.planner.blocks.append(block)
                    Task { await controller.sourceUpdated([.schedule]) }
                }
            }
        }
        .sheet(item:$controller.route) { kind in
            NavigationStack {
                Group {
                    if kind == .tasks { PlannerTasksView(controller:controller,settings:settings) }
                    else { PlannerSourceDetail(kind:kind,controller:controller,settings:settings) }
                }
                    .navigationTitle(kind.title)
                    .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { controller.route=nil } } }
            }
        }
        .sheet(item:$suggestion) { block in
            NavigationStack {
                PlannerBlockEditor(block:block,busy:items + commutes.map { BriefingItem(id:$0.id,title:"Travel and buffer",date:$0.start,end:$0.end.addingTimeInterval(Double($0.bufferMinutes*60)),source:"Apple Maps") }) { confirmed in
                    guard !settings.value.planner.blocks.contains(where:{$0.taskID == confirmed.taskID}) else { return }
                    settings.value.planner.blocks.append(confirmed)
                    Task { await controller.sourceUpdated([.schedule]) }
                }
            }
        }
        .sheet(item:$selectedModule) { module in
            NavigationStack {
                PlannerModuleDetail(module:module,controller:controller,settings:settings,routes:commutes,
                    travelMessage:travel.message,items:items,snapshot:daySnapshot,readOnly:example || day < Calendar.current.startOfDay(for:Date()))
            }
        }
        .onAppear { if example { selectedDate=PlannerExample.day } }
    }
    private func suggestions(now:Date) -> some View {
        let geometry=DayGeometry(day:day,routine:preferences.routine(on:day,calendar:.current),pointsPerMinute:preferences.timelineZoom,calendar:.current)
        let busy=items.compactMap { item -> DateInterval? in
            guard let start=item.date,let end=item.end,end>start else { return nil }; return DateInterval(start:start,end:end)
        } + commutes.map { DateInterval(start:$0.start,end:$0.end.addingTimeInterval(Double($0.bufferMinutes*60))) }
        let taskSection=daySnapshot?.sections.first(where:{$0.kind == .tasks})?.assessed(at:now)
        let tasks=taskSection?.state == .ready ? taskSection?.items ?? [] : []
        let proposals=FreeTimePlanner.suggestions(tasks:tasks,preferences:preferences,geometry:geometry,busy:busy,now:now,
            quiet:settings.value.notificationPolicy,calendar:.current)
        return VStack(alignment:.leading,spacing:12) {
            ForEach(proposals.prefix(3)) { block in
                VStack(alignment:.leading,spacing:10) {
                    Label("Suggested · \(block.title)",systemImage:"sparkles").font(.headline)
                    Text("\(PlannerFormat.time(block.start,preferences)) – \(PlannerFormat.time(block.end,preferences)) · \(PlannerFormat.duration(block.start,block.end))").font(.caption)
                    HStack {
                        Button("Review & schedule") { suggestion=block }
                        Spacer()
                        Button("Dismiss") { settings.value.planner.dismissedSuggestions.insert(block.id) }
                    }.font(.caption).foregroundStyle(.cyan)
                }.padding(16).plannerGlass(preferences.glassOpacity)
                    .overlay(RoundedRectangle(cornerRadius:20).stroke(.cyan.opacity(0.4),style:StrokeStyle(lineWidth:1,dash:[5])))
            }
        }.padding(.top,18)
    }
    private var scheduleKey: String {
        "\(day.timeIntervalSince1970)-\(settings.sourceVersions[SectionKind.schedule.rawValue]?.uuidString ?? "")-\(controller.snapshot?.updatedAt?.timeIntervalSince1970 ?? 0)"
    }
    private var travelKey: String {
        "\(day.timeIntervalSince1970)-\(preferences.travelEnabled)-\(preferences.travelOrigin)-\(preferences.travelMode)-\(preferences.arrivalBuffer)-\(items.map(\.id).joined())"
    }
    private var emptyMessage: String {
        if !controller.accessPolicy.enabled.contains(.schedule) { return "Schedule is hidden. Enable it in Information cards to see your events." }
        if day < Calendar.current.startOfDay(for:Date()) { return "No saved schedule is available for this date. Your archive remains in Settings." }
        return "Connect calendars or add your own time blocks. Free time stays open until you choose a plan."
    }
    private var header: some View {
        HStack(alignment:.top) {
            VStack(alignment:.leading,spacing:4) {
                Text("DAILY BRIEFING").font(.system(size:10,weight:.medium)).tracking(3).foregroundStyle(.white.opacity(0.8))
                HStack(alignment:.firstTextBaseline,spacing:8) {
                    Text(page == 0 ? "My Day" : "Briefing").font(.system(size:29,weight:.bold))
                    if example { Text("PREVIEW").font(.system(size:8,weight:.semibold)).foregroundStyle(.white.opacity(0.55)) }
                }
                Button { datePresented=true } label: {
                    HStack(spacing:4) {
                        Text(day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().year())).font(.system(size:14))
                        Image(systemName:"chevron.down").font(.system(size:9))
                    }.foregroundStyle(.white.opacity(0.8))
                }.accessibilityLabel("Choose date, \(day.formatted(date:.complete,time:.omitted))")
            }
            Spacer()
            Button { settingsPresented=true } label: {
                Image(systemName:"gearshape").font(.system(size:19)).frame(width:44,height:38).plannerGlass(preferences.glassOpacity)
            }.accessibilityLabel("Settings")

        }.padding(.horizontal,22).padding(.top,8).padding(.bottom,14)
    }
    private var dateStrip: some View {
        HStack(spacing:5) {
            Button { moveDay(-1) } label: { Image(systemName:"chevron.left").frame(width:20,height:48) }.accessibilityLabel("Previous day")
            GeometryReader { proxy in
                HStack(spacing:0) {
                    ForEach(weekDates,id:\.self) { date in
                        let selected=Calendar.current.isDate(date,inSameDayAs:day)
                        Button { if !example { selectedDate=date } } label: {
                            VStack(spacing:3) {
                                Text(date.formatted(.dateTime.weekday(.abbreviated))).font(.system(size:10,weight:.medium))
                                Text(date.formatted(.dateTime.day())).font(.system(size:18,weight:.semibold))
                            }
                            .frame(width:proxy.size.width/7,height:44)
                            .background {
                                if selected {
                                    RoundedRectangle(cornerRadius:12).fill(LinearGradient(colors:[Color(rgb:0x0089d0),Color(rgb:0x064569)],startPoint:.top,endPoint:.bottom))
                                        .overlay(RoundedRectangle(cornerRadius:12).stroke(.cyan,lineWidth:1))
                                        .shadow(color:.cyan.opacity(preferences.glow),radius:5)
                                }
                            }
                            .opacity(date > DayGeometry.maximumDay(now:Date(),calendar:.current) ? 0.3 : 1)
                        }
                        .disabled(date > DayGeometry.maximumDay(now:Date(),calendar:.current))
                        .accessibilityLabel(date.formatted(date:.complete,time:.omitted))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }.frame(height:50).plannerGlass(preferences.glassOpacity)
            }.frame(height:50)
            Button { moveDay(1) } label: { Image(systemName:"chevron.right").frame(width:20,height:48) }
                .disabled(day >= DayGeometry.maximumDay(now:Date(),calendar:.current)).accessibilityLabel("Next day")
        }
        .buttonStyle(.plain)
        .gesture(DragGesture(minimumDistance:30).onEnded { value in
            if abs(value.translation.width) > abs(value.translation.height) { moveDay(value.translation.width < 0 ? 7 : -7) }
        })
        .overlay(alignment:.bottom) {
            if !Calendar.current.isDate(day,inSameDayAs:Date()) && !example {
                Button("Today") { selectedDate=Calendar.current.startOfDay(for:Date()) }
                    .font(.system(size:9,weight:.semibold)).foregroundStyle(.cyan)
                    .offset(y:13)
            }
        }
        .padding(.horizontal,14).padding(.bottom,19)
    }
    private var weekDates: [Date] {
        let first=Calendar.current.dateInterval(of:.weekOfYear,for:day)!.start
        return (0..<7).map { Calendar.current.date(byAdding:.day,value:$0,to:first)! }
    }
    private func moveDay(_ days:Int) {
        guard !example else { return }
        selectedDate=min(DayGeometry.maximumDay(now:Date(),calendar:.current),Calendar.current.date(byAdding:.day,value:days,to:selectedDate)!)
    }
    private var dock: some View {
        HStack(spacing:5) {
            dockButton("Today",symbol:"house",index:0)
            dockButton("Briefing",symbol:"square.3.layers.3d",index:1)
        }.padding(5).foregroundStyle(.white).plannerGlass(preferences.glassOpacity).frame(width:270).padding(.horizontal,30)
    }
    private func dockButton(_ title:String,symbol:String,index:Int) -> some View {
        Button { page=index } label: {
            VStack(spacing:3) {
                GlowIcon(symbol:page == index && index == 0 ? "house.fill" : symbol,color:page == index ? .cyan : .white,glow:preferences.glow).font(.system(size:23))
                Text(title).font(.system(size:12,weight:page == index ? .semibold : .regular))
            }.frame(maxWidth:.infinity).frame(height:53)
                .background {
                    if page == index { RoundedRectangle(cornerRadius:16).fill(.blue.opacity(0.3)).overlay(RoundedRectangle(cornerRadius:16).stroke(.cyan.opacity(0.8),lineWidth:0.7)).shadow(color:.cyan.opacity(0.3),radius:6) }
                }
        }.buttonStyle(.plain).accessibilityAddTraits(page == index ? .isSelected : [])
    }
}
enum PlannerExample {
    static var calendar: Calendar { var c=Calendar(identifier:.gregorian); c.timeZone=TimeZone(identifier:"America/Toronto")!; return c }
    static func time(_ h:Int,_ m:Int=0) -> Date { calendar.date(from:DateComponents(year:2026,month:11,day:24,hour:h,minute:m))! }
    static var day: Date { time(0) }
    static var now: Date { time(9,41) }
    static var items: [BriefingItem] {
        [BriefingItem(id:"preview-work",title:"Work",date:time(10),end:time(14,30),source:"Example",isShift:true),
         BriefingItem(id:"preview-fitness",title:"Workout",date:time(18),end:time(19,30),source:"Example"),
         BriefingItem(id:"preview-meal",title:"Dinner with Alex",date:time(20),end:time(21,30),source:"Example")]
    }
    static var commute: PlannerCommute { .init(id:"preview-commute",destination:"Work",start:time(9,22),end:time(10),bufferMinutes:0,attribution:"Example") }
}
