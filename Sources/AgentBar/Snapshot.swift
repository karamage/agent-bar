import AgentBarCore
import AppKit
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

    static func render(to url: URL, dark: Bool, empty: Bool) {
        let model = AppModel()
        model.showPreview(empty ? [] : demoSessions(), hooksInstalled: true)
        model.selection = empty ? nil : model.sessions[1].id

        let scene = SnapshotScene(model: model, dark: dark)
            .environment(\.colorScheme, dark ? .dark : .light)
        let renderer = ImageRenderer(content: scene)
        renderer.scale = 2
        guard let cg = renderer.cgImage else { fputs("render failed\n", stderr); exit(1) }
        let rep = NSBitmapImageRep(cgImage: cg)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
        print("wrote \(url.path) (\(cg.width)×\(cg.height))")
    }
}

/// Wallpaper + menu bar + popover, composed like a real desktop crop.
private struct SnapshotScene: View {
    @ObservedObject var model: AppModel
    var dark: Bool

    var body: some View {
        ZStack(alignment: .top) {
            wallpaper
            tagline
            VStack(spacing: 0) {
                menuBar
                HStack {
                    Spacer()
                    popover
                        .padding(.trailing, 44)
                        .padding(.top, 8)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(width: 1000, height: 520)
    }

    private var tagline: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Every agent.\nOne glance.")
                .font(.system(size: 54, weight: .bold))
                .tracking(-1.6)
                .lineSpacing(-4)
            Text("Claude Code, Codex and friends —\nrunning, idle or waiting on you,\nright in your menu bar.")
                .font(.system(size: 17, weight: .regular))
                .foregroundStyle(.secondary)
                .lineSpacing(3)
            HStack(spacing: 8) {
                ForEach(["100% Swift", "1.3 MB app", "11 MB RAM"], id: \.self) { t in
                    Text(t)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .padding(.horizontal, 9).padding(.vertical, 5)
                        .background(Capsule().strokeBorder(Color.primary.opacity(0.25), lineWidth: 1))
                }
            }
            .padding(.top, 6)
        }
        .foregroundStyle(dark ? .white : .black)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(.leading, 64)
        .padding(.top, 30)
    }

    private var wallpaper: some View {
        ZStack {
            LinearGradient(colors: dark
                           ? [Color(red: 0.06, green: 0.07, blue: 0.10), Color(red: 0.12, green: 0.10, blue: 0.16)]
                           : [Color(red: 0.93, green: 0.92, blue: 0.95), Color(red: 0.86, green: 0.89, blue: 0.95)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [Theme.running.opacity(dark ? 0.22 : 0.25), .clear],
                           center: UnitPoint(x: 0.15, y: 0.9), startRadius: 10, endRadius: 520)
            RadialGradient(colors: [Theme.approval.opacity(dark ? 0.18 : 0.22), .clear],
                           center: UnitPoint(x: 0.95, y: 0.05), startRadius: 10, endRadius: 460)
        }
    }

    private var menuBar: some View {
        HStack(spacing: 16) {
            Image(systemName: "apple.logo").font(.system(size: 13, weight: .semibold))
            Text("Terminal").font(.system(size: 13, weight: .bold))
            ForEach(["Shell", "Edit", "View", "Window", "Help"], id: \.self) {
                Text($0).font(.system(size: 13))
            }
            Spacer()
            Image(nsImage: StatusIcon.image(for: model.sessions, dark: dark, blinkPhase: true))
                .padding(.horizontal, 7).padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.14)))
            Image(systemName: "wifi").font(.system(size: 13))
            Image(systemName: "magnifyingglass").font(.system(size: 13))
            Image(systemName: "switch.2").font(.system(size: 13))
            Text("Sun 9:41").font(.system(size: 13, weight: .medium))
        }
        .foregroundStyle(dark ? .white : .black)
        .padding(.horizontal, 16)
        .frame(height: 30)
        .background(dark ? Color.black.opacity(0.35) : Color.white.opacity(0.45))
    }

    private var popover: some View {
        PopoverView(model: model, actions: PopoverActions(), frozenNow: Snapshot.now)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(dark ? Color(red: 0.16, green: 0.16, blue: 0.18).opacity(0.97) : Color(white: 0.985).opacity(0.97))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.white.opacity(dark ? 0.12 : 0.6), lineWidth: 0.5)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: .black.opacity(dark ? 0.55 : 0.18), radius: 30, y: 16)
    }
}
