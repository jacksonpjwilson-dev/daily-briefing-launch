import SwiftUI
import PhotosUI

extension Color {
    init(rgb: UInt32) {
        self.init(.sRGB, red: Double((rgb >> 16) & 255) / 255,
                  green: Double((rgb >> 8) & 255) / 255,
                  blue: Double(rgb & 255) / 255, opacity: 1)
    }
}
struct PlannerGlass: ViewModifier {
    var opacity: Double
    var selected = false
    func body(content: Content) -> some View {
        content
             .background {
                RoundedRectangle(cornerRadius:20).fill(.ultraThinMaterial)
                    .environment(\.colorScheme,.dark).opacity(0.45)
            }
            .background(LinearGradient(colors: [Color(rgb: 0x2877ad).opacity(opacity + 0.1), Color(rgb: 0x062438).opacity(opacity)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(
                LinearGradient(colors: [.white.opacity(selected ? 0.9 : 0.55), .cyan.opacity(0.25), .white.opacity(0.35)],
                               startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: selected ? 1.2 : 0.6))
            .shadow(color: .cyan.opacity(selected ? 0.45 : 0.07), radius: selected ? 9 : 16)
    }
}
extension View {
    func plannerGlass(_ opacity: Double = 0.3, selected: Bool = false) -> some View {
        modifier(PlannerGlass(opacity: opacity, selected: selected))
    }
}
@MainActor enum PlannerArtworkStore {
    private static let cache = NSCache<NSString, UIImage>()
    private static var directory: URL {
        let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("PlannerArtwork", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
    static func image(_ name: String?) -> UIImage? {
        guard let name, !name.contains("/"), !name.contains("..") else { return nil }
        if let image = cache.object(forKey: name as NSString) { return image }
        guard let image = UIImage(contentsOfFile: directory.appendingPathComponent(name).path) else { return nil }
        cache.setObject(image, forKey: name as NSString)
        return image
    }
    static func save(_ data: Data) throws -> String {
        guard data.count <= 25_000_000, let original = UIImage(data: data) else {
            throw ProviderError.unavailable("Choose a readable image smaller than 25 MB.")
        }
        let scale = min(1, 2048 / max(original.size.width, original.size.height))
        let size = CGSize(width: original.size.width * scale, height: original.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { _ in original.draw(in: CGRect(origin: .zero, size: size)) }
        guard let jpeg = image.jpegData(compressionQuality: 0.88) else { throw ProviderError.unavailable("Could not save photo.") }
        let name = UUID().uuidString + ".jpg"
        let destination=directory.appendingPathComponent(name)
        try jpeg.write(to:destination,options:.atomic)
        try FileManager.default.setAttributes([.protectionKey:FileProtectionType.completeUntilFirstUserAuthentication],ofItemAtPath:destination.path)
        cache.setObject(image, forKey: name as NSString)
        return name
    }
}
struct PlannerArtwork: View {
    var category: EventCategory = .work
    var style = ArtworkStyle()
    var body: some View {
        GeometryReader { proxy in
            if style.asset != "none" {
                let image = PlannerArtworkStore.image(style.photo)
                    ?? UIImage(named: style.asset == "automatic" ? category.artwork : style.asset)
                if let image {
                    let scale = max(proxy.size.width / image.size.width, proxy.size.height / image.size.height)
                    Image(uiImage: image).resizable()
                        .frame(width: image.size.width * scale, height: image.size.height * scale)
                        .position(x: proxy.size.width / 2 + (0.5 - style.positionX) * (image.size.width * scale - proxy.size.width),
                                  y: proxy.size.height / 2 + (0.5 - style.positionY) * (image.size.height * scale - proxy.size.height))
                        .saturation(style.saturation).blur(radius: style.blur)
                        .overlay(Color.black.opacity(style.darkness))
                        .overlay((style.tint == "teal" ? Color.teal : style.tint == "violet" ? Color.purple : style.tint == "none" ? Color.clear : Color.blue).opacity(0.08))
                }
            }
        }.clipped().allowsHitTesting(false).accessibilityHidden(true)
    }
}
struct PlannerBackdrop: View {
    var preferences: PlannerPreferences
    var now: Date
    var weather: BriefingSection? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var colors: [Color] {
        switch preferences.theme {
        case .dawn, .sunset: [Color(rgb:0x394e87), Color(rgb:0xbd7a68), Color(rgb:0x071d33)]
        case .dusk, .desertDusk: [Color(rgb:0x655091), Color(rgb:0x9d5c69), Color(rgb:0x071c30)]
        case .daylight, .alpine, .highAltitude: [Color(rgb:0x208bc3), Color(rgb:0x164c78), Color(rgb:0x041a29)]
        case .graphite: [Color(rgb:0x3a4f63), Color(rgb:0x1b3042), Color(rgb:0x071421)]
        case .forest: [Color(rgb:0x147e77), Color(rgb:0x073f42), Color(rgb:0x021e26)]
        case .sandstone: [Color(rgb:0x9c8968), Color(rgb:0x544336), Color(rgb:0x111d25)]
        case .aurora, .auroraImmersive, .neonTech: [Color(rgb:0x116c9c), Color(rgb:0x5933a4), Color(rgb:0x03192d)]
        case .space, .night, .storm: [Color(rgb:0x183c69), Color(rgb:0x101c3b), Color(rgb:0x020c1a)]
        case .cityNight, .oceanDepths, .snowfall: [Color(rgb:0x12577b), Color(rgb:0x112d47), Color(rgb:0x031421)]
        case .adaptive: [Color(rgb:0x267bb7), Color(rgb:0x063856), Color(rgb:0x001722)]
        }
    }
    private func adaptiveBrightness(hour:Double) -> Double {
        var phase=(hour-6)/12
        if let weather,weather.isFresh(at:now),
           let rise=weather.items.first(where:{$0.id == "weather.sunrise"})?.date,
           let set=weather.items.first(where:{$0.id == "weather.sunset"})?.date,
           Calendar.current.isDate(rise,inSameDayAs:now),set > rise {
            phase=now.timeIntervalSince(rise)/set.timeIntervalSince(rise)
        }
        let daylight=max(0,sin(min(1,max(0,phase)) * .pi))
        let description=weather?.items.first(where:{$0.id == "weather.current"})?.title.lowercased() ?? ""
        let clouded=weather?.isFresh(at:now) == true && ["cloud","rain","storm","snow"].contains(where:description.contains)
        return (0.4+0.6*daylight)*(clouded ? 0.82 : 1)
    }
    var body: some View {
        GeometryReader { proxy in
            let hour = Double(Calendar.current.component(.hour, from: now)) + Double(Calendar.current.component(.minute, from: now)) / 60
            let daylight = preferences.theme == .adaptive ? adaptiveBrightness(hour:hour) : 1
            ZStack {
                Color(rgb:0x00121f)
                RadialGradient(colors: [colors[0].opacity(daylight), colors[1].opacity(0.5), .clear],
                               center: UnitPoint(x:0.72,y:0.05),startRadius:0,endRadius:max(proxy.size.width * 1.3,proxy.size.height * 0.55))
                LinearGradient(colors:[.clear,colors[2],Color(rgb:0x001523)],startPoint:.top,endPoint:.bottom)
                if preferences.theme == .aurora || preferences.theme == .auroraImmersive || preferences.theme == .neonTech {
                    Ellipse().fill(.purple.opacity(0.25)).frame(width:proxy.size.width * 1.7,height:170)
                        .rotationEffect(.degrees(-35)).blur(radius:40).offset(y:-180)
                }
                if preferences.theme.immersive && preferences.theme != .neonTech {
                    Image("Theme" + preferences.theme.rawValue.prefix(1).uppercased() + String(preferences.theme.rawValue.dropFirst()))
                        .resizable().scaledToFill().frame(width:proxy.size.width,height:proxy.size.height).clipped()
                        .overlay(Color(rgb:0x00121f).opacity(0.35))
                }
                if [.alpine,.forest,.sandstone,.aurora,.neonTech].contains(preferences.theme) {
                    Canvas { context,size in
                        for i in 0..<3 {
                            var path=Path()
                            let y=size.height * (0.12+Double(i)*0.25)
                            path.move(to:CGPoint(x:-50,y:y+130))
                            path.addCurve(to:CGPoint(x:size.width+50,y:y-120),
                                control1:CGPoint(x:size.width*0.2,y:y-80),control2:CGPoint(x:size.width*0.65,y:y+50))
                            context.stroke(path,with:.color(colors[0].opacity(0.25)),lineWidth:36)
                            context.stroke(path,with:.color(.cyan.opacity(0.22)),lineWidth:1)
                        }
                    }.blur(radius:preferences.theme == .neonTech ? 0 : 14)
                }
                if PlannerArtworkStore.image(preferences.background.photo) != nil {
                    PlannerArtwork(style: preferences.background)
                }
            }
        }.ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}
struct GlowIcon: View {
    let symbol: String
    var color: Color = .cyan
    var glow: Double = 0.65
    var body: some View {
        Image(systemName:symbol).symbolRenderingMode(.hierarchical).foregroundStyle(color)
            .shadow(color:color.opacity(glow),radius:5).accessibilityHidden(true)
    }
}
enum PlannerFormat {
    static func time(_ date: Date, _ preferences: PlannerPreferences) -> String {
        let formatter=DateFormatter(); formatter.dateFormat=preferences.use24Hour ? "HH:mm" : "h:mm a"
        return formatter.string(from:date)
    }
    static func duration(_ start: Date, _ end: Date) -> String {
        let minutes=max(0,Int(end.timeIntervalSince(start)/60))
        let hours=minutes/60, remainder=minutes%60
        return hours == 0 ? "\(minutes) min" : remainder == 0 ? "\(hours) hr" : "\(hours) hr \(remainder) min"
    }
}
