import SwiftUI
import EventKit

private struct ReminderSelection: Identifiable {
    var value: EKReminder
    var id: String { value.calendarItemIdentifier }
}
struct PlannerTasksView: View {
    @Bindable var controller: BriefingController
    @Bindable var settings: SettingsStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var reminders: [EKReminder] = []
    @State private var selection: ReminderSelection?
    @State private var completed = false
    @State private var query = ""
    @State private var error: String?
    private var authorized: Bool { EKEventStore.authorizationStatus(for:.reminder) == .fullAccess && controller.accessPolicy.enabled.contains(.tasks) }
    private var visible: [EKReminder] {
        reminders.filter { (completed || !$0.isCompleted) && (query.isEmpty || ($0.title ?? "").localizedCaseInsensitiveContains(query)) }
            .sorted { ($0.dueDateComponents?.date ?? .distantFuture) < ($1.dueDateComponents?.date ?? .distantFuture) }
    }
    var body: some View {
        List {
            if !controller.accessPolicy.enabled.contains(.tasks) {
                ContentUnavailableView("Reminders hidden",systemImage:"eye.slash",description:Text("Enable Tasks in Information cards to view and manage reminders."))
                NavigationLink("Information cards") { SettingsView(settings:settings,controller:controller) }
            } else if !authorized {
                ContentUnavailableView("Connect Reminders",systemImage:"checklist",
                    description:Text("Allow access to view, add, edit and complete your reminders."))
                Button("Allow Reminders") { Task {
                    do { try await controller.calendar.requestReminders(); await reload() }
                    catch { self.error=error.localizedDescription }
                } }
            } else {
                Toggle("Show completed",isOn:$completed)
                ForEach(visible,id:\.calendarItemIdentifier) { reminder in
                    HStack(alignment:.top,spacing:12) {
                        Button {
                            guard authorized, reminder.calendar.allowsContentModifications else { return }
                            reminder.isCompleted.toggle()
                            do { try controller.calendar.store.save(reminder,commit:true); Task { await reload() } }
                            catch { self.error=error.localizedDescription }
                        } label: { Image(systemName:reminder.isCompleted ? "checkmark.circle.fill" : "circle").foregroundStyle(reminder.isCompleted ? .green : .cyan) }
                            .buttonStyle(.plain).accessibilityLabel(reminder.isCompleted ? "Mark incomplete" : "Complete reminder")
                        Button { if reminder.calendar.allowsContentModifications { selection=ReminderSelection(value:reminder) } else { error="This reminder list is read-only." } } label: {
                            VStack(alignment:.leading,spacing:4) {
                                Text(reminder.title ?? "Reminder")
                                if let due=reminder.dueDateComponents?.date {
                                    Text(due.formatted(date:.abbreviated,time:.shortened)).font(.caption)
                                        .foregroundStyle(due < Date() && !reminder.isCompleted ? .orange : .secondary)
                                }
                                if let minutes=settings.value.planner.taskDurations[reminder.calendarItemIdentifier] {
                                    Text("\(minutes) min planning estimate").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }.buttonStyle(.plain)
                    }.padding(.vertical,5)
                }
                if visible.isEmpty { Text("No matching reminders").foregroundStyle(.secondary) }
            }
            if let error { Text(error).foregroundStyle(.orange) }
        }
        .navigationTitle("Reminders")
        .searchable(text:$query)
        .toolbar {
            if authorized { Button("Add reminder",systemImage:"plus") {
                let reminder=EKReminder(eventStore:controller.calendar.store)
                reminder.calendar=controller.calendar.store.defaultCalendarForNewReminders()
                selection=ReminderSelection(value:reminder)
            } }
        }
        .task { await reload() }.refreshable { await reload() }
        .onChange(of:settings.value.hiddenSections) { _,_ in if !authorized { reminders=[]; selection=nil } }
        .onChange(of:scenePhase) { _,phase in if phase == .active { Task { await reload() } } }
        .sheet(item:$selection) { selected in
            NavigationStack {
                PlannerReminderEditor(reminder:selected.value,store:controller.calendar.store,settings:settings) {
                    selection=nil; Task { await reload() }
                }
            }
        }
    }
    private func reload() async {
        guard authorized else { reminders=[]; selection=nil; return }
        let store=controller.calendar.store
        let fetched: [EKReminder]=await withCheckedContinuation { continuation in
            store.fetchReminders(matching:store.predicateForReminders(in:nil)) { values in continuation.resume(returning:values ?? []) }
        }
        guard authorized else { reminders=[]; selection=nil; return }
        reminders=fetched
        await controller.sourceUpdated([.tasks])
    }
}
private struct PlannerReminderEditor: View {
    let reminder: EKReminder
    let store: EKEventStore
    @Bindable var settings: SettingsStore
    let finished: () -> Void
    @State private var title = ""
    @State private var notes = ""
    @State private var due = Date()
    @State private var hasDue = false
    @State private var priority = 0
    @State private var duration = 30
    @State private var planning = false
    @State private var calendarID = ""
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss
    private var calendars: [EKCalendar] { store.calendars(for:.reminder).filter(\.allowsContentModifications) }
    var body: some View {
        Form {
            TextField("Title",text:$title)
            TextField("Notes",text:$notes,axis:.vertical)
            Toggle("Due date",isOn:$hasDue)
            if hasDue { DatePicker("Due",selection:$due) }
            Picker("Priority",selection:$priority) { Text("None").tag(0); Text("High").tag(1); Text("Medium").tag(5); Text("Low").tag(9) }
            Picker("List",selection:$calendarID) { ForEach(calendars,id:\.calendarIdentifier) { Text($0.title).tag($0.calendarIdentifier) } }
            Section("Time planning") {
                Toggle("Use in scheduling suggestions",isOn:$planning)
                if planning { Stepper("\(duration) minutes",value:$duration,in:5...480,step:5) }
                Text("Suggestions require an explicit duration estimate. Accepting one creates a local time block.").font(.caption).foregroundStyle(.secondary)
            }
            if let error { Text(error).foregroundStyle(.orange) }
        }
        .navigationTitle("Reminder")
        .toolbar {
            ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement:.confirmationAction) { Button("Save") {
                guard EKEventStore.authorizationStatus(for:.reminder) == .fullAccess, !settings.value.hiddenSections.contains(.tasks) else { error="Reminders access is unavailable."; return }
                guard let calendar=calendars.first(where:{ $0.calendarIdentifier == calendarID }) else { error="Choose a writable reminder list."; return }
                reminder.title=title; reminder.notes=notes; reminder.priority=priority; reminder.calendar=calendar
                var components=Calendar.current.dateComponents([.year,.month,.day,.hour,.minute],from:due)
                components.calendar = .current; components.timeZone = .current
                reminder.dueDateComponents=hasDue ? components : nil
                do {
                    try store.save(reminder,commit:true)
                    if planning { settings.value.planner.taskDurations[reminder.calendarItemIdentifier]=duration }
                    else { settings.value.planner.taskDurations.removeValue(forKey:reminder.calendarItemIdentifier) }
                    finished(); dismiss()
                } catch { self.error=error.localizedDescription }
            }.disabled(title.trimmingCharacters(in:.whitespaces).isEmpty || calendars.isEmpty) }
        }
        .onAppear {
            title=reminder.title ?? ""; notes=reminder.notes ?? ""
            due=reminder.dueDateComponents?.date ?? Date(); hasDue=reminder.dueDateComponents != nil
            priority=reminder.priority; calendarID=reminder.calendar?.calendarIdentifier ?? calendars.first?.calendarIdentifier ?? ""
            planning=settings.value.planner.taskDurations[reminder.calendarItemIdentifier] != nil
            duration=settings.value.planner.taskDurations[reminder.calendarItemIdentifier] ?? 30
        }
    }
}
