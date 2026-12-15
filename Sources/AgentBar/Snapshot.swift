import AgentBarCore
import AppKit
import ImageIO
import UniformTypeIdentifiers
import SwiftUI

/// Renders a marketing-quality still of the popover with demo data.
@MainActor
enum Snapshot {
    static let now = Date(timeIntervalSince1970: 1_796_000_000)

    static func demoSessions() -> [AgentSession] {
        func s(_ kind: AgentKind, _ pid: Int32, _ path: String, _ repo: String, _ branch: String, worktree: String? = nil,
               _ state: SessionState, since: TimeInterval, started: TimeInterval, detail: String? = nil) -> AgentSession {
            AgentSession(kind: kind, pid: pid, cwd: path, tty: "ttys00\(pid % 9)",
                         startedAt: now.addingTimeInterval(-started), state: state,
                         stateSince: now.addingTimeInterval(-since), confidence: .exact,
                         git: GitContext(repoName: repo, branch: branch, isLinkedWorktree: worktree != nil,
                                         worktreeRoot: worktree.map { NSHomeDirectory() + "/src/\($0)" } ?? path),
                         detail: detail, sessionID: nil)
        }
        return [
            s(.claude, 4121, NSHomeDirectory() + "/src/atlas-payments", "atlas", "fix/refund-race", worktree: "atlas-payments",
              .needsApproval, since: 47, started: 3_840, detail: "Bash(pnpm db:migrate)"),
            s(.claude, 4188, NSHomeDirectory() + "/src/atlas", "atlas", "main", .running, since: 132, started: 9_120),
            s(.codex, 5230, NSHomeDirectory() + "/src/lumen-ui-palette", "lumen-ui", "feat/command-palette", worktree: "lumen-ui-palette",
              .running, since: 18, started: 1_260),
            s(.claude, 6012, NSHomeDirectory() + "/src/dotfiles", "dotfiles", "main", .waiting, since: 604, started: 22_400),
        ]
    }

    /// Loop the menu bar and the actual SwiftUI header in the README.
    static func animation(to url: URL) {
        let sessions = demoSessions()
        let scenes = [Array(sessions.dropFirst()), sessions, Array(sessions.suffix(1))].map(SessionSummary.init)
        let count = scenes.reduce(0) { $0 + CatPose($1).frames }
        guard let gif = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, count, nil)
        else { exit(1) }
        CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        let playback = CatPlayback()
        for summary in scenes {
            let pose = CatPose(summary)
            for frame in 0..<pose.frames {
                playback.frame = frame
                let content = VStack(spacing: 0) {
                    HStack(spacing: 14) {
                        Image(systemName: "apple.logo")
                        Text("Terminal").bold()
                        Text("Shell")
                        Spacer()
                        Image(decorative: CatArt.menu(pose, frame: frame), scale: 1)
                        Image(systemName: "wifi")
                        Image(systemName: "magnifyingglass")
                        Image(systemName: "switch.2")
                        Text("9:41")
                    }
                    .font(.system(size: 13)).foregroundStyle(Theme.text)
                    .padding(.horizontal, 15).frame(width: 432, height: 30)
                    .background(Theme.paper)
                    Rooftop(summary: summary, pose: pose, playback: playback)
                }.environment(\.colorScheme, .light)
                let renderer = ImageRenderer(content: content)
                renderer.scale = 2
                guard let image = renderer.cgImage else { exit(1) }
                let metadata = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: pose.interval!]]
                CGImageDestinationAddImage(gif, image, metadata as CFDictionary)
            }
        }
        if !CGImageDestinationFinalize(gif) { exit(1) }
    }

    static func render(to url: URL, dark: Bool, empty: Bool) {
        if url.pathExtension == "gif" {
            animation(to: url)
            return
        }
        let model = AppModel()
        let sessions = demoSessions()
        model.showPreview(empty ? [] : sessions, hooksInstalled: true)
        model.selection = model.sessions.first?.id
        let panel = CommandLine.arguments.contains("--panel")
        let scene = Group {
            if panel {
                PopoverView(model: model, actions: PopoverActions(), frozenNow: now)
            } else {
                SnapshotScene(model: model, dark: dark)
            }
        }.environment(\.colorScheme, dark ? .dark : .light)
        let renderer = ImageRenderer(content: scene)
        renderer.scale = panel ? 2 : 1
        guard let cg = renderer.cgImage else { fputs("render failed\n", stderr); exit(1) }
        let rep = NSBitmapImageRep(cgImage: cg)
        do {
            try rep.representation(using: .png, properties: [:])!.write(to: url)
        } catch { fputs("\(error)\n", stderr); exit(1) }
        print("wrote \(url.path) (\(cg.width)×\(cg.height))")
    }
}

private struct SnapshotScene: View {
    @ObservedObject var model: AppModel
    var dark: Bool
    private var color: Color { Theme.text }

    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [Theme.adaptive(0xff998c, 0x242046), Theme.adaptive(0xffdda3, 0x9267ad),
                                    Theme.adaptive(0xffedb8, 0xe78380)], startPoint: .top, endPoint: .bottom)
            Image(decorative: Skyline.draw(w: 480, h: 126, night: dark, compact: false), scale: 1)
                .resizable().interpolation(.none).frame(width: 1440, height: 378).offset(x: -112, y: 100).frame(width: 1200)
            VStack(spacing: 0) {
                menu
                HStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 26) {
                        Image(decorative: Wordmark.draw(dark ? CatArt.cream : CatArt.ink), scale: 1)
                            .resizable().interpolation(.none).frame(width: 504, height: 90)
                        Text("A menu bar cat for\nClaude Code & Codex.")
                            .font(.system(size: 40, weight: .heavy, design: .rounded)).tracking(-1)
                        HStack(spacing: 34) {
                            ForEach([CatPose.typing, .calling, .sleeping], id: \.rawValue) { pose in
                                VStack(spacing: 10) {
                                    Image(decorative: CatArt.menu(pose, frame: 0), scale: 1)
                                        .resizable().interpolation(.none).frame(width: 84, height: 54)
                                    Text(pose == .typing ? "Running" : pose == .calling ? "Needs you" : "Idle")
                                        .font(.system(size: 17, weight: .bold, design: .monospaced))
                                }
                            }
                        }
                        .padding(.top, 8)
                    }
                    .foregroundStyle(color)
                    .padding(.leading, 116)
                    .padding(.bottom, 94)
                    Spacer()
                    PopoverView(model: model, actions: PopoverActions(), frozenNow: Snapshot.now)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.4)))
                        .compositingGroup()
                        .shadow(color: .black.opacity(0.3), radius: 22, y: 14)
                        .padding(.trailing, 92)
                        .padding(.bottom, 38)
                }
                .frame(maxHeight: .infinity)
            }
        }
        .frame(width: 1200, height: 630).clipped()
    }

    private var menu: some View {
        HStack(spacing: 20) {
            Image(systemName: "apple.logo")
            Text("Terminal").bold()
            ForEach(["Shell", "Edit", "View", "Window", "Help"], id: \.self) { Text($0) }
            Spacer()
            Image(decorative: CatArt.menu(CatPose(model.summary), frame: 0), scale: 1)
                .resizable().interpolation(.none).frame(width: 42, height: 27)
                .padding(.horizontal, 10).padding(.vertical, 3)
                .background(.white.opacity(0.3), in: RoundedRectangle(cornerRadius: 7))
            Image(systemName: "battery.100percent")
            Image(systemName: "wifi")
            Image(systemName: "magnifyingglass")
            Image(systemName: "switch.2")
            Text("Sun 9:41").fontWeight(.medium)
        }
        .font(.system(size: 16)).foregroundStyle(color)
        .padding(.horizontal, 25).frame(height: 40)
        .background(dark ? Color.black.opacity(0.35) : Color.white.opacity(0.45))
    }
}
