import AgentBarCore
import SwiftUI

/// Only the rooftop subscribes to frame changes. Session rows keep their 1 Hz clock.
final class CatPlayback: ObservableObject {
    @Published var frame = 0
}

struct Rooftop: View {
    let summary: SessionSummary
    let pose: CatPose
    @ObservedObject var playback: CatPlayback
    @Environment(\.colorScheme) private var scheme
    @State private var petted = false
    @State private var petCount = 0

    private static let day = Skyline.draw(w: 216, h: 64, night: false, compact: true)
    private static let night = Skyline.draw(w: 216, h: 64, night: true, compact: true)
    private static let dayLogo = Wordmark.draw(CatArt.ink)
    private static let nightLogo = Wordmark.draw(CatArt.cream)
    private static let cats = Dictionary(uniqueKeysWithValues: CatPose.allCases.map { pose in
        (pose, (0..<pose.frames).map { CatArt.portrait(pose, frame: $0) })
    })

    var body: some View {
        let dark = scheme == .dark
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Theme.adaptive(0xffaf93, 0x302654), Theme.adaptive(0xffe9aa, 0xb079aa)],
                           startPoint: .top, endPoint: .bottom)
            Image(decorative: dark ? Self.night : Self.day, scale: 1)
                .resizable().interpolation(.none)
            VStack(alignment: .leading, spacing: 10) {
                Image(decorative: dark ? Self.nightLogo : Self.dayLogo, scale: 1)
                    .resizable().interpolation(.none).frame(width: 168, height: 30)
                Text(headline).font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.text)
            }
            .padding(.leading, 20).padding(.top, 21)
            Button {
                petted = true
                petCount += 1
            } label: {
                cat(pose, playback.frame % pose.frames)
                    .frame(width: 152, height: 96)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Pet Mochi")
            .offset(x: pose == .away ? 286 : 266, y: 22)
            if petted {
                Image(systemName: "heart.fill")
                    .font(.system(size: 19)).foregroundStyle(.pink)
                    .shadow(color: .white, radius: 2)
                    .offset(x: 283, y: 13)
                    .accessibilityHidden(true)
            }
        }
        .task(id: petCount) {
            guard petted else { return }
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
            petted = false
        }
        .frame(width: 432, height: 128)
    }

    private func cat(_ pose: CatPose, _ frame: Int) -> some View {
        Image(decorative: Self.cats[pose]![frame], scale: 1).resizable().interpolation(.none)
    }

    private var headline: String {
        if summary.total == 0 && pose != .away { return "Preview · " + pose.rawValue.capitalized }
        if summary.needsApproval > 0 {
            return summary.needsApproval == 1 ? "1 agent needs you" : "\(summary.needsApproval) agents need you"
        }
        if summary.running > 0 { return summary.running == 1 ? "1 agent at work" : "\(summary.running) agents at work" }
        return summary.total == 0 ? "Mochi is off duty" : "All caught up"
    }
}
