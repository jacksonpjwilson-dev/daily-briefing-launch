import XCTest
@testable import BriefingCore

final class PlannerTests: XCTestCase {
    var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "America/Toronto")!
        return value
    }
    func date(_ hour: Int, _ minute: Int = 0, day: Int = 24, month: Int = 11) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }
    func item(_ start: Date, _ end: Date) -> BriefingItem {
        BriefingItem(title: "Event", date: start, end: end, source: "Test")
    }
    func testWorkoutUsesFitnessArtworkBeforeMatchingWorkPrefix() {
        XCTAssertEqual(EventCategory.infer(BriefingItem(title:"Workout",source:"Test")),.fitness)
        XCTAssertEqual(EventCategory.infer(BriefingItem(title:"Work",source:"Test")),.work)
        XCTAssertEqual(EventCategory.infer(PlannerBlock(title:"Unlabelled",start:date(8),end:date(9),category:.fitness).item),.fitness)
    }
    func testApprovedFixtureUsesExactMinuteGeometry() {
        let g = DayGeometry(day: date(0), routine: DailyRoutine(), pointsPerMinute: 0.55, calendar: calendar)
        XCTAssertEqual(g.height(start: date(10), end: date(14,30)),
                       g.height(start: date(18), end: date(19,30)) * 3, accuracy: 0.000001)
        XCTAssertEqual(g.height(start: date(18), end: date(19,30)),g.height(start: date(20), end: date(21,30)))
        XCTAssertEqual(g.y(date(9,22)), 172 * 0.55, accuracy: 0.000001)
        XCTAssertEqual(g.progress(at: date(9,41)) - g.y(date(9,22)), 19 * 0.55, accuracy: 0.000001)
        XCTAssertEqual(g.progress(at: date(4)), 0)
        XCTAssertEqual(g.progress(at: date(23,59)), g.height)
    }
    func testOverlapsUseLanesAndIsolatedEventsRemainWide() {
        let placed = TimelineLayout.place([item(date(8),date(10)),item(date(9),date(11)),item(date(15),date(16))])
        XCTAssertEqual(placed.map(\.lane), [0,1,0])
        XCTAssertEqual(placed.map(\.laneCount), [2,2,1])
    }
    func testOvernightAndDSTUseElapsedTime() {
        var routine=DailyRoutine(); routine.wakeMinute=22*60; routine.bedtimeMinute=6*60
        let g=DayGeometry(day: date(0),routine: routine,pointsPerMinute:1,calendar:calendar)
        XCTAssertEqual(g.height,480)
        routine.wakeMinute=0; routine.bedtimeMinute=6*60
        let spring=DayGeometry(day: date(0,day:8,month:3),routine:routine,pointsPerMinute:1,calendar:calendar)
        XCTAssertEqual(spring.height,300)
    }
    func testLegacyPreferencesGainPlannerWithoutLosingOldValues() throws {
        let data=Data(#"{"name":"Preserved","manualShifts":[],"retentionDays":90}"#.utf8)
        let value=try PreferencesCodec.decode(data).preferences
        XCTAssertEqual(value.name,"Preserved"); XCTAssertEqual(value.retentionDays,90)
        XCTAssertEqual(value.planner.routine.wakeMinute,390)
        XCTAssertEqual(value.planner.modules,ModuleConfiguration.defaults)
    }
    func testSuggestionsRespectBusyTimeQuietHoursAndAcceptance() {
        var prefs=PlannerPreferences(); prefs.taskDurations=["task":30]
        let task=BriefingItem(id:"task",title:"Prepare",source:"Reminder")
        let g=DayGeometry(day:date(0),routine:prefs.routine,pointsPerMinute:1,calendar:calendar)
        let blocks=FreeTimePlanner.suggestions(tasks:[task],preferences:prefs,geometry:g,
            busy:[DateInterval(start:date(6,30),end:date(9))],now:date(6),
            quiet:NotificationPolicy(),calendar:calendar)
        XCTAssertEqual(blocks.count,1); XCTAssertEqual(blocks[0].start,date(9,10))
        prefs.blocks=blocks
        XCTAssertTrue(FreeTimePlanner.suggestions(tasks:[task],preferences:prefs,geometry:g,busy:[],
            now:date(6),quiet:NotificationPolicy(),calendar:calendar).isEmpty)
        prefs.blocks=[]; prefs.dismissedSuggestions.insert(blocks[0].id)
        XCTAssertTrue(FreeTimePlanner.suggestions(tasks:[task],preferences:prefs,geometry:g,busy:[],
            now:date(6),quiet:NotificationPolicy(),calendar:calendar).isEmpty)
    }
    func testArtworkPrecedenceAndModulesNormalize() {
        var p=PlannerPreferences()
        let event=BriefingItem(id:"event",title:"Work",source:"Calendar",eventIdentifier:"series")
        var style=ArtworkStyle(); style.asset="category"; p.categoryArtwork["work"]=style
        XCTAssertEqual(p.artwork(for:event).asset,"category")
        style.asset="series"; p.seriesArtwork["series"]=style
        XCTAssertEqual(p.artwork(for:event).asset,"series")
        style.asset="instance"; p.eventArtwork["event"]=style
        XCTAssertEqual(p.artwork(for:event).asset,"instance")
        p.modules=[.init(.weather),.init(.weather),.init(.habits,size:.large)]
        p.normalizeModules(); XCTAssertEqual(p.modules.count,2)
    }
    func testDashboardRowsAndReorderingRemainDeterministic() {
        var prefs=PlannerPreferences()
        prefs.modules=[.init(.weather),.init(.schedule),.init(.habits,size:.medium),.init(.audio)]
        XCTAssertEqual(ModuleConfiguration.rows(prefs.modules).map(\.count),[2,1,1])
        XCTAssertFalse(prefs.moveModule(.goals,to:.weather))
        XCTAssertTrue(prefs.moveModule(.audio,to:.weather))
        XCTAssertEqual(prefs.modules.first?.kind,.audio)
        prefs.moveModule(.audio,offset:-1)
        XCTAssertEqual(prefs.modules.first?.kind,.audio)
    }
    func testRecurringArtworkUsesStableSeriesIdentityAndRoundTrips() throws {
        let event=BriefingItem(id:"occurrence",title:"Work",source:"Calendar",eventIdentifier:"occurrence-id",seriesIdentifier:"stable-series")
        let decoded=try JSONDecoder().decode(BriefingItem.self,from:JSONEncoder().encode(event))
        XCTAssertEqual(decoded.seriesIdentifier,"stable-series")
        var prefs=PlannerPreferences(); var style=ArtworkStyle(); style.asset="EventFitness"
        prefs.seriesArtwork["stable-series"]=style
        XCTAssertEqual(prefs.artwork(for:decoded).asset,"EventFitness")
        let legacy=try JSONDecoder().decode(BriefingItem.self,from:Data(#"{"id":"legacy","title":"Work","source":"Calendar"}"#.utf8))
        XCTAssertNil(legacy.seriesIdentifier)
    }
    func testUnknownPlannerVersionAndInvalidDatesPreserveRecoveryPath() {
        XCTAssertThrowsError(try PreferencesCodec.decode(Data(#"{"planner":{"version":999}}"#.utf8)))
        var value=AppPreferences()
        value.planner.blocks=[PlannerBlock(title:"Invalid",start:date(10),end:date(9))]
        XCTAssertThrowsError(try PreferencesCodec.decode(JSONEncoder().encode(value)))
    }
    func testSuggestionsRespectFutureDeadlineAndExplicitDuration() {
        var prefs=PlannerPreferences(); prefs.taskDurations=["deadline":30]
        let g=DayGeometry(day:date(0),routine:prefs.routine,pointsPerMinute:1,calendar:calendar)
        let task=BriefingItem(id:"deadline",title:"Due",date:date(9),source:"Reminder")
        XCTAssertTrue(FreeTimePlanner.suggestions(tasks:[task],preferences:prefs,geometry:g,
            busy:[DateInterval(start:date(6,30),end:date(9))],now:date(7),quiet:NotificationPolicy(),calendar:calendar).isEmpty)
        XCTAssertTrue(FreeTimePlanner.suggestions(tasks:[BriefingItem(id:"unknown",title:"No estimate",source:"Reminder")],
            preferences:prefs,geometry:g,busy:[],now:date(7),quiet:NotificationPolicy(),calendar:calendar).isEmpty)
    }
    func testFutureDateLimitUsesLocalCalendarDays() {
        XCTAssertEqual(DayGeometry.maximumDay(now:date(12),calendar:calendar),date(0,day:8,month:12))
    }
}
