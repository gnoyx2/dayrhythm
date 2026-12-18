import SwiftUI
import WatchConnectivity

private struct WatchProfile: Decodable {
    let name: String
    let birthDay: Int
}

private final class WatchProfileStore: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var profile: WatchProfile?
    private let storageKey = "dayrhythm.watch-profile"

    override init() {
        super.init()
        if let payload = UserDefaults.standard.string(forKey: storageKey) {
            profile = try? JSONDecoder().decode(WatchProfile.self, from: Data(payload.utf8))
        }
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    private func receive(_ context: [String: Any]) {
        guard let payload = context["profile"] as? String else { return }
        DispatchQueue.main.async {
            UserDefaults.standard.set(payload, forKey: self.storageKey)
            self.profile = try? JSONDecoder().decode(WatchProfile.self, from: Data(payload.utf8))
        }
    }

    func session(
        _ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        if activationState == .activated {
            receive(session.receivedApplicationContext)
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        receive(applicationContext)
    }
}

@main
struct DayRhythmWatchApp: App {
    @StateObject private var store = WatchProfileStore()

    var body: some Scene {
        WindowGroup {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                ScrollView {
                    VStack(spacing: 4) {
                        if let profile = store.profile {
                            TodaySummary(profile: profile, date: context.date)
                        } else {
                            Text("데이리듬").font(.headline)
                            Text("폰에서 프로필을 선택해 주세요.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 8)
                }
            }
        }
    }
}

private struct TodaySummary: View {
    let profile: WatchProfile
    let date: Date

    private let rhythms: [(String, Int, Color)] = [
        ("신체", 21, Color(red: 1, green: 0.67, blue: 0.59)),
        ("감성", 28, Color(red: 0.58, green: 0.87, blue: 0.71)),
        ("지성", 33, Color(red: 0.70, green: 0.76, blue: 1)),
    ]

    var body: some View {
        let local = Calendar(identifier: .gregorian)
        let parts = local.dateComponents([.year, .month, .day], from: date)
        let age = dayNumber(parts) - profile.birthDay
        Text("\(parts.month ?? 0)월 \(parts.day ?? 0)일")
            .font(.caption)
            .foregroundStyle(.secondary)
        Text(profile.name).font(.headline)
        if age < 0 {
            Text("태어나기 전 날짜예요.").font(.footnote)
        } else {
            ForEach(rhythms.indices, id: \.self) { index in
                let (label, period, color) = rhythms[index]
                let value = Int(floor(100 * sin(2 * .pi * Double(age) / Double(period)) + 0.5))
                Text("\(label) \(value)%")
                    .foregroundStyle(color)
                    .monospacedDigit()
            }
            if let risk = nextRisk(age: age, calendar: local) {
                Text(risk).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private func dayNumber(_ parts: DateComponents) -> Int {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        return Int((utc.date(from: parts)?.timeIntervalSince1970 ?? 0) / 86_400)
    }

    private func nextRisk(age: Int, calendar: Calendar) -> String? {
        for offset in 0...14 {
            let day = age + offset
            let risks = rhythms.compactMap { label, period, _ -> String? in
                let crossing = (2 * day + period - 1) / period
                guard day > 0, crossing * period < 2 * (day + 1) else { return nil }
                return "\(label) \(crossing.isMultiple(of: 2) ? "큰" : "작은")"
            }
            if !risks.isEmpty, let riskDate = calendar.date(byAdding: .day, value: offset, to: date) {
                let parts = calendar.dateComponents([.month, .day], from: riskDate)
                return "\(parts.month ?? 0)/\(parts.day ?? 0) \(risks.joined(separator: " · ")) 위험일"
            }
        }
        return nil
    }
}
