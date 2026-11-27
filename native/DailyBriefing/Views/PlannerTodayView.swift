import SwiftUI

struct PlannerTodayView: View {
    let items: [BriefingItem]
    let commutes: [PlannerCommute]
    let date: Date
    let now: Date
    let preferences: PlannerPreferences
    let emptyMessage: String
    let open: (BriefingItem) -> Void
    let add: () -> Void
    var editable = true
    var propose: ((BriefingItem,Date,Date) -> Void)?
    @State private var adjusting: String?
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var listMode = false
    private var geometry: DayGeometry {
        DayGeometry(day:date,routine:preferences.routine(on:date,calendar:.autoupdatingCurrent),
                    pointsPerMinute:preferences.timelineZoom,calendar:.autoupdatingCurrent)
    }
    private var placements: [TimelinePlacement] { TimelineLayout.place(items) }
    var body: some View {
        VStack(spacing:16) {
            if !items.filter(\.isAllDay).isEmpty {
                ForEach(items.filter(\.isAllDay)) { item in
                    Button { open(item) } label: {
                        HStack { GlowIcon(symbol:"calendar"); Text(item.title); Spacer(); Text("All day").font(.caption) }.padding(12)
                    }.plannerGlass(preferences.glassOpacity)
                }
            }
            if placements.isEmpty && commutes.isEmpty {
                VStack(spacing:10) {
                    GlowIcon(symbol:"sun.horizon",glow:preferences.glow).font(.title)
                    Text("Room for your day").font(.headline)
                    Text(emptyMessage).font(.subheadline).foregroundStyle(.white.opacity(0.7)).multilineTextAlignment(.center)
                    if editable { Button("Add a time block",systemImage:"plus",action:add).buttonStyle(.bordered) }
                }.padding(24).frame(maxWidth:.infinity).plannerGlass(preferences.glassOpacity)
            }
            if listMode || typeSize > .large {
                accessibleList
            } else {
                timeline
            }
            HStack {
                Button(listMode ? "Timeline" : "Accessible list",systemImage:listMode ? "timeline.selection" : "list.bullet") { listMode.toggle() }
                Spacer()
                if editable { Button("Add event",systemImage:"plus",action:add) }
            }.font(.caption).foregroundStyle(.cyan).padding(.top,10)
        }
    }
    private var accessibleList: some View {
        VStack(alignment:.leading,spacing:14) {
            endpointLabel("Wake",symbol:"sunrise",date:geometry.wake)
            ForEach((placements.map(\.item) + commutes.map { BriefingItem(id:$0.id,title:"Commute to " + $0.destination,date:$0.start,end:$0.end,source:$0.attribution) }).sorted { $0.date! < $1.date! }) { item in
                if let route=commutes.first(where:{$0.id == item.id}) {
                    VStack(alignment:.leading,spacing:6) {
                        Label(item.title,systemImage:"car")
                        Text(interval(route.start,route.end)).font(.caption)
                        if route.bufferMinutes > 0 { Text("Plus \(route.bufferMinutes) min arrival buffer").font(.caption) }
                    }.padding(.vertical,8)
                } else {
                    Button { open(item) } label: {
                        VStack(alignment:.leading,spacing:8) {
                            Label(item.title,systemImage:EventCategory.infer(item).symbol).font(.headline)
                            Text(interval(item.date!,item.end!)).font(.subheadline)
                        }.padding(16).frame(maxWidth:.infinity,alignment:.leading)
                    }.plannerGlass(preferences.glassOpacity)
                }
            }
            endpointLabel("Sleep",symbol:"moon",date:geometry.bedtime)
        }
    }
    private var timeline: some View {
        GeometryReader { proxy in
            let width=proxy.size.width
            let rail=width * 0.195
            let minimum=min(0,placements.map { geometry.y($0.item.date!) }.min() ?? 0,
                            commutes.map { geometry.y($0.start) }.min() ?? 0)
            let offset=24 - minimum
            let maximum=max(geometry.height, placements.map { geometry.y($0.item.end!) }.max() ?? 0,
                            commutes.map { geometry.y($0.end) }.max() ?? 0)
            let lineX=rail-6
            ZStack(alignment:.topLeading) {
                Rectangle().fill(Color(rgb:0x6f97b2).opacity(0.55)).frame(width:1.2,height:geometry.height)
                    .offset(x:lineX,y:offset)
                if Calendar.current.isDate(date,inSameDayAs:now) {
                    let progress=geometry.progress(at:now)
                    Rectangle().fill(Color.green).frame(width:2,height:progress)
                        .shadow(color:.green.opacity(preferences.glow),radius:5)
                        .offset(x:lineX-0.4,y:offset)
                    Circle().fill(.green).overlay(Circle().stroke(.white,lineWidth:1.4))
                        .frame(width:9,height:9).shadow(color:.green,radius:6)
                        .overlay(Circle().stroke(.green.opacity(0.7),lineWidth:1).frame(width:15,height:15))
                        .offset(x:lineX-4,y:offset+progress-4)
                        .accessibilityLabel("Current time \(PlannerFormat.time(now,preferences))")
                        .zIndex(5)
                }
                marker(time:geometry.wake,symbol:"sunrise",subtitle:"Wake",rail:rail,color:Calendar.current.isDate(date,inSameDayAs:now) && now >= geometry.wake ? .green : .cyan)
                    .offset(y:offset-10)
                ForEach(placements) { placement in
                    let item=placement.item
                    let y=offset+geometry.y(item.date!)
                    let height=geometry.height(start:item.date!,end:item.end!)
                    let available=width-rail-8
                    let laneWidth=(available-CGFloat(placement.laneCount-1)*6)/CGFloat(placement.laneCount)
                    eventCard(item,height:height)
                        .frame(width:laneWidth,height:height)
                        .offset(x:rail+8+CGFloat(placement.lane)*(laneWidth+6),y:y)
                    marker(time:item.date!,symbol:preferences.artwork(for:item).symbol ?? EventCategory.infer(item).symbol,subtitle:nil,rail:rail,
                           color:Calendar.current.isDate(date,inSameDayAs:now) && item.date! <= now ? .green : .cyan)
                        .offset(y:y-8)
                }
                ForEach(commutes) { trip in
                    let y=offset+geometry.y(trip.start)
                    let height=geometry.height(start:trip.start,end:trip.end)
                    CommuteRoad(trip:trip,preferences:preferences)
                        .frame(width:width-rail-8,height:height,alignment:.bottom)
                        .offset(x:rail+8,y:y)
                    marker(time:trip.start,symbol:"car",subtitle:nil,rail:rail,color:.cyan).offset(y:y-8)
                }
                marker(time:geometry.bedtime,symbol:"moon",subtitle:"Sleep",rail:rail,color:Color(rgb:0x9fb9ff))
                    .offset(y:offset+geometry.height-8)
                Color.clear.frame(height:maximum+offset+36)
            }
        }
        .frame(height:timelineHeight)
    }
    private var timelineHeight: CGFloat {
        let minimum=min(0,placements.map { geometry.y($0.item.date!) }.min() ?? 0,
                        commutes.map { geometry.y($0.start) }.min() ?? 0)
        let maximum=max(geometry.height,placements.map { geometry.y($0.item.end!) }.max() ?? 0,
                        commutes.map { geometry.y($0.end) }.max() ?? 0)
        return maximum-minimum+60
    }
    private func eventCard(_ item: BriefingItem,height:Double) -> some View {
        let category=EventCategory.infer(item)
        let style=preferences.artwork(for:item)
        return Button { open(item) } label: {
            ZStack(alignment:.topLeading) {
                Color(rgb:0x063048)
                PlannerArtwork(category:category,style:style)
                LinearGradient(colors:[Color(rgb:0x05273e).opacity(0.8),.clear],startPoint:.topLeading,endPoint:.bottomTrailing)
                if height >= 38 {
                    HStack(alignment:.top,spacing:7) {
                        VStack(alignment:.leading,spacing:1) {
                            Text(item.title).font(.system(size:height < 65 ? 14 : 18,weight:.semibold)).lineLimit(1)
                            if height >= 38 { Text(interval(item.date!,item.end!)).font(.system(size:height < 65 ? 9.5 : 11)).lineLimit(1).minimumScaleFactor(0.8) }
                            if height >= 110 && !item.detail.isEmpty {
                                Text(item.detail).font(.caption).foregroundStyle(.white.opacity(0.8)).lineLimit(2)
                            }
                        }
                        Spacer(minLength:0)
                        Image(systemName:"chevron.right").font(.caption.weight(.semibold))
                    }.padding(height < 65 ? 5 : 12)
                } else {
                    HStack { Text(item.title).font(.system(size:9,weight:.semibold)).lineLimit(1); Spacer(); Image(systemName:"chevron.right").font(.system(size:8)) }.padding(.horizontal,5)
                }
            }.clipShape(RoundedRectangle(cornerRadius:min(15,height/3)))
                .overlay(RoundedRectangle(cornerRadius:min(15,height/3)).stroke(
                    LinearGradient(colors:[.white.opacity(0.8),.cyan.opacity(0.35),.white.opacity(0.4)],startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:0.7))
        }
        .buttonStyle(.plain)
        .contextMenu {
            if editable { Button("Move or resize") { adjusting=item.id } }
            Button("Edit times") { open(item) }
        }
        .overlay(alignment:.bottomTrailing) {
            if adjusting == item.id, let propose {
                HStack(spacing:8) {
                    Text("Drag to move").font(.system(size:9))
                    Image(systemName:"arrow.up.and.down").padding(8)
                        .background(.ultraThinMaterial,in:Capsule())
                        .gesture(DragGesture().onEnded { value in
                            let minutes=(Double(value.translation.height)/preferences.timelineZoom/5).rounded()*5
                            propose(item,item.date!.addingTimeInterval(minutes*60),item.end!.addingTimeInterval(minutes*60)); adjusting=nil
                        })
                    Image(systemName:"arrow.down.to.line").padding(8)
                        .background(.ultraThinMaterial,in:Capsule())
                        .gesture(DragGesture().onEnded { value in
                            let minutes=(Double(value.translation.height)/preferences.timelineZoom/5).rounded()*5
                            let end=max(item.date!.addingTimeInterval(300),item.end!.addingTimeInterval(minutes*60))
                            propose(item,item.date!,end); adjusting=nil
                        })
                    Button { adjusting=nil } label: { Image(systemName:"xmark") }
                }.padding(4).foregroundStyle(.white)
            }
        }
        .accessibilityAction(named:"Move or resize times") { open(item) }
        .accessibilityLabel("\(item.title), \(interval(item.date!,item.end!)), \(item.detail)")
        .accessibilityHint("Opens event details and available editing actions")
    }
    private func marker(time:Date,symbol:String,subtitle:String?,rail:CGFloat,color:Color) -> some View {
        HStack(alignment:.top,spacing:4) {
            GlowIcon(symbol:symbol,color:color,glow:preferences.glow).font(.system(size:15))
            VStack(alignment:.leading,spacing:2) {
                Text(PlannerFormat.time(time,preferences)).font(.system(size:9,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.75)
                if let subtitle { Text(subtitle).font(.system(size:9)).foregroundStyle(.white.opacity(0.7)) }
            }
            Spacer(minLength:0)
        }.frame(width:rail-13,alignment:.leading)
            .overlay(alignment:.topTrailing) {
                Circle().fill(color).overlay(Circle().stroke(.white.opacity(0.8),lineWidth:0.7)).frame(width:5,height:5)
                    .offset(x:10,y:5)
            }
    }
    private func endpointLabel(_ title:String,symbol:String,date:Date) -> some View {
        Label("\(PlannerFormat.time(date,preferences)) · \(title)",systemImage:symbol).font(.caption).foregroundStyle(.white.opacity(0.7))
    }
    private func interval(_ start:Date,_ end:Date) -> String {
        "\(PlannerFormat.time(start,preferences)) – \(PlannerFormat.time(end,preferences)) (\(PlannerFormat.duration(start,end)))"
    }
}
struct CommuteRoad: View {
    let trip: PlannerCommute
    let preferences: PlannerPreferences
    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment:.bottom) {
                RoundedRectangle(cornerRadius:5).fill(Color(rgb:0x12384f))
                    .overlay(RoundedRectangle(cornerRadius:5).stroke(.cyan.opacity(0.45),lineWidth:0.5)).frame(height:10)
                Path { path in
                    path.move(to:CGPoint(x:8,y:proxy.size.height-5)); path.addLine(to:CGPoint(x:proxy.size.width-8,y:proxy.size.height-5))
                }.stroke(.white.opacity(0.65),style:StrokeStyle(lineWidth:0.7,dash:[6,5]))
                HStack {
                    Spacer(minLength:0)
                    Image("CommuteCar").resizable().scaledToFit().frame(width:46,height:20)
                        .shadow(color:.cyan.opacity(0.9),radius:5)
                    Spacer(minLength:0)
                    Image(systemName:"mappin").font(.system(size:19)).foregroundStyle(Color(rgb:0x9cd5ff))
                }.offset(y:2)
            }
            .overlay(alignment:.topLeading) {
                VStack(alignment:.leading,spacing:1) {
                    Text(trip.destination == "Return" ? "Return commute" : "Commute").font(.system(size:13,weight:.semibold))
                    Text("\(PlannerFormat.time(trip.start,preferences)) – \(PlannerFormat.time(trip.end,preferences)) (\(PlannerFormat.duration(trip.start,trip.end)))")
                        .font(.system(size:10)).lineLimit(1).minimumScaleFactor(0.75)
                }.offset(y:-31)
            }
        }
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("Commute to \(trip.destination), \(PlannerFormat.duration(trip.start,trip.end)), from \(PlannerFormat.time(trip.start,preferences)) to \(PlannerFormat.time(trip.end,preferences)). \(trip.bufferMinutes) minutes arrival buffer separately.")
    }
}
