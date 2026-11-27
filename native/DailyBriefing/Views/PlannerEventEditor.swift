import SwiftUI
import EventKit
import EventKitUI
import PhotosUI

struct PlannerBlockEditor: View {
    @State var block: PlannerBlock
    let busy: [BriefingItem]
    let save: (PlannerBlock) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var confirmation = false
    private var conflicts: Bool {
        busy.contains { $0.id != block.id && ($0.date ?? .distantFuture) < block.end && ($0.end ?? .distantPast) > block.start }
    }
    var body: some View {
        Form {
            Section("Time block") {
                TextField("Title",text:$block.title)
                Picker("Category",selection:$block.category) { ForEach(EventCategory.allCases) { Text($0.title).tag($0) } }
                DatePicker("Starts",selection:$block.start)
                DatePicker("Ends",selection:$block.end)
                TextField("Location",text:$block.location)
                if block.end <= block.start { Text("End must be after start.").foregroundStyle(.orange) }
                if conflicts { Label("Overlaps another commitment",systemImage:"exclamationmark.triangle").foregroundStyle(.orange) }
            }
            Section {
                Text("Saved locally in Daily Briefing. Work-shift delivery timing remains available in Briefing schedule.").font(.caption).foregroundStyle(.secondary)
            }
        }
        .navigationTitle(block.suggested ? "Schedule suggestion" : "Time block")
        .toolbar {
            ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement:.confirmationAction) {
                Button("Save") {
                    if conflicts { confirmation=true } else { commit() }
                }.disabled(block.title.trimmingCharacters(in:.whitespaces).isEmpty || block.end <= block.start)
            }
        }
        .confirmationDialog("Save this overlap?",isPresented:$confirmation,titleVisibility:.visible) {
            Button("Save overlapping block",role:.destructive) { commit() }
        } message: { Text("Your existing commitments will keep their times.") }
    }
    private func commit() {
        var confirmed=block; confirmed.suggested=false
        save(confirmed); dismiss()
    }
}
struct NativeCalendarEditor: UIViewControllerRepresentable {
    let store: EKEventStore
    let event: EKEvent
    var proposedStart: Date?
    var proposedEnd: Date?
    let finished: () -> Void
    func makeCoordinator() -> Coordinator { Coordinator(finished:finished) }
    func makeUIViewController(context:Context) -> EKEventEditViewController {
        if let proposedStart { event.startDate=proposedStart }
        if let proposedEnd { event.endDate=proposedEnd }
        let controller=EKEventEditViewController()
        controller.eventStore=store; controller.event=event; controller.editViewDelegate=context.coordinator
        return controller
    }
    func updateUIViewController(_ controller:EKEventEditViewController,context:Context) {}
    final class Coordinator: NSObject, EKEventEditViewDelegate {
        let finished: () -> Void
        init(finished:@escaping () -> Void) { self.finished=finished }
        func eventEditViewController(_ controller:EKEventEditViewController,didCompleteWith action:EKEventEditViewAction) {
            if action == .canceled { controller.event?.refresh() }
            finished()
        }
    }
}
struct PlannerEventDetail: View {
    let item: BriefingItem
    @Bindable var settings: SettingsStore
    @Bindable var controller: BriefingController
    var readOnly = false
    var proposedStart: Date?
    var proposedEnd: Date?
    @Environment(\.scenePhase) private var scenePhase
    @State private var editing = false
    @State private var editingArtwork = false
    @State private var deleting = false
    @State private var message: String?
    @Environment(\.dismiss) private var dismiss
    private var event: EKEvent? {
        guard controller.accessPolicy.calendarAllowed else { return nil }
        return item.eventIdentifier.flatMap { controller.calendar.store.event(withIdentifier:$0) } ?? controller.calendar.event(id:item.id)
    }
    private var local: PlannerBlock {
        if var value=settings.value.planner.blocks.first(where:{ $0.id == item.id }) {
            value.start=proposedStart ?? value.start; value.end=proposedEnd ?? value.end
            return value
        }
        var value=PlannerBlock(title:item.title,start:proposedStart ?? item.date ?? Date(),
                               end:proposedEnd ?? item.end ?? Date().addingTimeInterval(3600),category:EventCategory.infer(item))
        value.id=item.id; value.location=item.detail
        return value
    }
    var body: some View {
        ZStack {
            PlannerBackdrop(preferences:settings.value.planner,now:Date())
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    PlannerArtwork(category:EventCategory.infer(item),style:settings.value.planner.artwork(for:item))
                        .frame(height:220).clipShape(RoundedRectangle(cornerRadius:20))
                    Label(item.title,systemImage:EventCategory.infer(item).symbol).font(.title2.bold())
                    if let start=item.date,let end=item.end {
                        Text(start.formatted(date:.complete,time:.omitted)).foregroundStyle(.white.opacity(0.75))
                        Text("\(PlannerFormat.time(start,settings.value.planner)) – \(PlannerFormat.time(end,settings.value.planner))")
                        Text(PlannerFormat.duration(start,end)).font(.caption).foregroundStyle(.white.opacity(0.65))
                    }
                    if !item.detail.isEmpty { Label(item.detail,systemImage:"mappin.and.ellipse") }
                    Text(item.source).font(.caption).foregroundStyle(.white.opacity(0.65))
                    if let url=item.url, url.scheme == "https" { Link("Open source",destination:url) }
                    if readOnly { Label("Saved edition",systemImage:"archivebox").font(.caption) }
                    if !readOnly {
                        Button("Event artwork",systemImage:"photo") { editingArtwork=true }
                        if item.origin == .manual {
                            Button("Move or resize time block",systemImage:"calendar.badge.clock") { editing=true }
                            Button("Delete time block",systemImage:"trash",role:.destructive) { deleting=true }
                        } else if let event, event.calendar.allowsContentModifications {
                            Button("Edit calendar event",systemImage:"pencil") { editing=true }
                        } else if item.origin == .calendar {
                            Label("This calendar is read-only or access has changed.",systemImage:"lock").font(.caption)
                        }
                        if item.isShift {
                            Button("Start shift Live Activity",systemImage:"timer") {
                                Task {
                                    do { try await ShiftActivities.start(item); message="Shift countdown started." }
                                    catch { message=error.localizedDescription }
                                }
                            }
                        }
                    }
                    if let message { Text(message).font(.caption).foregroundStyle(.orange) }
                }.padding(22)
            }
        }
        .onChange(of:scenePhase) { _,phase in
            if phase == .active && item.origin == .calendar && EKEventStore.authorizationStatus(for:.event) != .fullAccess { dismiss() }
        }
        .onAppear { if !readOnly && proposedStart != nil && (item.origin == .manual || event?.calendar.allowsContentModifications == true) { editing=true } }
        .foregroundStyle(.white).navigationTitle("Event").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() } } }
        .sheet(isPresented:$editingArtwork) {
            NavigationStack { EventArtworkEditor(item:item,settings:settings) }
        }
        .sheet(isPresented:$editing) {
            if item.origin == .manual {
                NavigationStack {
                    PlannerBlockEditor(block:local,busy:controller.upcomingEvents) { value in
                        if let index=settings.value.manualShifts.firstIndex(where:{ $0.id.uuidString == item.id }) {
                            settings.value.manualShifts[index].title=value.title
                            settings.value.manualShifts[index].start=value.start
                            settings.value.manualShifts[index].end=value.end
                        } else if let index=settings.value.planner.blocks.firstIndex(where:{ $0.id == value.id }) {
                            settings.value.planner.blocks[index]=value
                        }
                        Task { await controller.sourceUpdated([.schedule]) }
                    }
                }
            } else if let event {
                NativeCalendarEditor(store:controller.calendar.store,event:event,proposedStart:proposedStart,proposedEnd:proposedEnd) {
                    editing=false; Task { await controller.sourceUpdated([.schedule]) }
                }.ignoresSafeArea()
            }
        }
        .confirmationDialog("Delete this time block?",isPresented:$deleting,titleVisibility:.visible) {
            Button("Delete",role:.destructive) {
                settings.value.planner.blocks.removeAll { $0.id == item.id }
                settings.value.manualShifts.removeAll { $0.id.uuidString == item.id }
                Task { await controller.sourceUpdated([.schedule]) }
                dismiss()
            }
        }
    }
}
struct EventArtworkEditor: View {
    let item: BriefingItem
    @Bindable var settings: SettingsStore
    @State private var style = ArtworkStyle()
    @State private var scope = "instance"
    @State private var photo: PhotosPickerItem?
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Form {
            Section {
                PlannerArtwork(category:EventCategory.infer(item),style:style)
                    .frame(height:180).clipShape(RoundedRectangle(cornerRadius:16))
            }
            Section("Artwork") {
                Picker("Image",selection:$style.asset) {
                    Text("Automatic").tag("automatic")
                    Text("Work").tag("EventWork"); Text("Fitness").tag("EventFitness"); Text("Meals").tag("EventMeal")
                    Text("No artwork").tag("none")
                }
                PhotosPicker(selection:$photo,matching:.images) { Label("Choose personal photo",systemImage:"photo.on.rectangle") }
                if style.photo != nil { Button("Remove personal photo") { style.photo=nil } }
                Slider(value:$style.positionX,in:0...1) { Text("Horizontal crop") }
                Slider(value:$style.positionY,in:0...1) { Text("Vertical crop") }
                Slider(value:$style.darkness,in:0...0.85) { Text("Darkness") }
                Slider(value:$style.saturation,in:0...2) { Text("Saturation") }
                Slider(value:$style.blur,in:0...20) { Text("Blur") }
                Picker("Tint",selection:$style.tint) { Text("Blue").tag("blue"); Text("Teal").tag("teal"); Text("Violet").tag("violet"); Text("None").tag("none") }
                Picker("Icon",selection:Binding(get:{style.symbol ?? EventCategory.infer(item).symbol},set:{style.symbol=$0})) {
                    ForEach(EventCategory.allCases) { Label($0.title,systemImage:$0.symbol).tag($0.symbol) }
                }
            }
            Section("Apply to") {
                Picker("Scope",selection:$scope) {
                    Text("This event").tag("instance")
                    if (item.seriesIdentifier ?? item.eventIdentifier) != nil { Text("Recurring series").tag("series") }
                    Text("Category").tag("category")
                }
                Text("Event settings take priority over series, category and automatic artwork. Personal photos stay on this device.").font(.caption).foregroundStyle(.secondary)
            }
            if let error { Text(error).foregroundStyle(.orange) }
        }
        .navigationTitle("Event artwork")
        .toolbar {
            ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement:.confirmationAction) { Button("Apply") {
                switch scope {
                case "series": if let id=item.seriesIdentifier ?? item.eventIdentifier { settings.value.planner.seriesArtwork[id]=style }
                case "category": settings.value.planner.categoryArtwork[EventCategory.infer(item).rawValue]=style
                default: settings.value.planner.eventArtwork[item.id]=style
                }
                dismiss()
            } }
        }
        .onAppear { style=settings.value.planner.artwork(for:item) }
        .task(id:photo) {
            guard let photo else { return }
            do {
                if let data=try await photo.loadTransferable(type:Data.self) {
                    try Task.checkCancellation()
                    style.photo=try PlannerArtworkStore.save(data); style.asset="automatic"
                }
            } catch is CancellationError { }
            catch { self.error=error.localizedDescription }
        }
    }
}
