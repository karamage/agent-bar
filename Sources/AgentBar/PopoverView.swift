import AgentBarCore
import SwiftUI

struct PopoverActions {
    var focus: (AgentSession) -> Void = { _ in }
    var reveal: (AgentSession) -> Void = { _ in }
    var copyPath: (AgentSession) -> Void = { _ in }
    var enablePreciseMode: () -> Void = {}
    var showSettings: () -> Void = {}
}

struct PopoverView: View {
    @ObservedObject var model: AppModel
    var actions: PopoverActions
    var frozenNow: Date?
    @AppStorage("hotkey") private var hotkey = true

    var body: some View {
        VStack(spacing: 0) {
            Rooftop(summary: model.summary, pose: model.pose, playback: model.playback)
            if model.sessions.isEmpty {
                VStack(spacing: 7) {
                    Text("No agents yet").font(.system(size: 16, weight: .bold, design: .rounded))
                    Text("Run `claude` or `codex` in your terminal.\nMochi will wake up in a few seconds.")
                        .font(.system(size: 13)).foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center).lineSpacing(3)
                    HStack(spacing: 9) {
                        preview(.typing, "Running")
                        preview(.calling, "Needs you")
                        preview(.sleeping, "Idle")
                    }.padding(.top, 7)
                }.padding(.vertical, 24)
            } else {
                HStack {
                    counter(.needsApproval, model.summary.needsApproval)
                    Spacer()
                    counter(.running, model.summary.running)
                    Spacer()
                    counter(.waiting, model.summary.waiting)
                }
                .padding(.horizontal, 23).padding(.vertical, 13)
                rule.padding(.horizontal, 16)
                if let frozenNow {
                    rows(frozenNow)
                } else {
                    TimelineView(.periodic(from: .now, by: 1)) { rows($0.date) }
                }
            }
            rule
            footer
        }
        .frame(width: 432)
        .foregroundStyle(Theme.text)
        .background(Theme.paper)
    }

    private func preview(_ pose: CatPose, _ label: String) -> some View {
        let active = model.previewPose == pose
        return Button {
            model.previewPose = active ? nil : pose
        } label: {
            Label(label, systemImage: active ? "stop.fill" : "play.fill")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .padding(.horizontal, 11).padding(.vertical, 7)
                .foregroundStyle(active ? Theme.paper : Theme.text)
                .background(active ? Theme.text : Theme.muted.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
        .help(active ? "Stop preview" : "Preview this pose in the menu bar")
        .accessibilityLabel((active ? "Stop preview " : "Preview ") + label)
    }

    private var rule: some View {
        Rectangle().fill(Theme.muted.opacity(0.22)).frame(height: 1)
    }

    private func counter(_ state: SessionState, _ count: Int) -> some View {
        HStack(spacing: 6) {
            Image(systemName: state.symbol).foregroundStyle(Theme.color(for: state))
            Text("\(count)").monospacedDigit().fontWeight(.heavy)
            Text(state.shortLabel).foregroundStyle(Theme.muted)
        }.font(.system(size: 12, weight: .semibold, design: .rounded))
    }

    @ViewBuilder private func rows(_ now: Date) -> some View {
        let list = VStack(spacing: 2) {
            ForEach(Array(model.sessions.enumerated()), id: \.element.id) { index, session in
                SessionRow(session: session, index: index, now: now,
                           selected: model.selection == session.id, actions: actions)
                    .onHover { if $0 { model.selection = session.id } }
                    .id(session.id)
            }
        }.padding(8)
        if model.sessions.count > 4 {
            ScrollViewReader { proxy in
                ScrollView { list }.frame(height: 346)
                    .onChange(of: model.selection) { _, id in
                        if let id { proxy.scrollTo(id) }
                    }
            }
        } else {
            list
        }
    }

    private var footer: some View {
        HStack(spacing: 9) {
            if model.hooksInstalled {
                Label("Precise mode on", systemImage: "bolt.fill").foregroundStyle(Theme.running)
                    .help("Claude Code hooks are installed.")
            } else {
                Button(action: actions.enablePreciseMode) {
                    Label("Enable precise mode", systemImage: "bolt")
                }
                .help("Install Claude Code hooks to detect permission requests instantly.")
            }
            Spacer()
            if hotkey { Text("⌃⌥A").help("Toggle NekoBar") }
            Button(action: actions.showSettings) {
                Image(systemName: "gearshape").font(.system(size: 15))
                    .frame(width: 26, height: 26).contentShape(Rectangle())
            }
            .accessibilityLabel("Settings").help("Settings")
        }
        .buttonStyle(.plain)
        .font(.system(size: 12, weight: .semibold, design: .rounded))
        .foregroundStyle(Theme.muted)
        .padding(.leading, 19).padding(.trailing, 13).padding(.vertical, 8)
    }
}

private extension SessionState {
    var symbol: String {
        switch self {
        case .needsApproval: return "exclamationmark.bubble.fill"
        case .running: return "play.fill"
        case .waiting: return "moon.fill"
        }
    }

    var shortLabel: String { self == .waiting ? "Idle" : label }
}

private struct SessionRow: View {
    var session: AgentSession
    var index: Int
    var now: Date
    var selected: Bool
    var actions: PopoverActions

    private var tint: Color { Theme.color(for: session.state) }
    private var approval: Bool { session.state == .needsApproval }

    var body: some View {
        Button { actions.focus(session) } label: {
            HStack(alignment: .top, spacing: 11) {
                Text(session.kind.monogram)
                    .font(.system(size: 13, weight: .heavy, design: .monospaced))
                    .foregroundStyle(Theme.tint(for: session.kind))
                    .frame(width: 35, height: 35)
                    .background(Theme.tint(for: session.kind).opacity(0.14), in: RoundedRectangle(cornerRadius: 9))
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Text(session.title)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .truncationMode(.middle).layoutPriority(1)
                        if let branch = session.git?.branch {
                            let linked = session.git?.isLinkedWorktree == true
                            HStack(spacing: 3) {
                                Image(systemName: linked ? "square.stack.3d.up.fill" : "arrow.triangle.branch")
                                    .font(.system(size: 10))
                                Text(branch).truncationMode(.middle)
                            }
                            .font(Theme.mono)
                            .foregroundStyle(Theme.muted)
                            .help(linked ? "Linked worktree on \(branch)" : "Branch \(branch)")
                        }
                        Spacer(minLength: 0)
                        Text(session.state.shortLabel)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(tint)
                            .padding(.horizontal, 7).padding(.vertical, 2)
                            .background(tint.opacity(0.10), in: Capsule())
                            .fixedSize()
                        Text(Clock.timer(now.timeIntervalSince(session.stateSince)))
                            .font(Theme.mono).fixedSize()
                    }
                    HStack(spacing: 6) {
                        Text(session.displayPath).truncationMode(.middle)
                        Spacer(minLength: 0)
                        if selected && index < 9 { Text("⌘\(index + 1)").fontWeight(.bold).fixedSize() }
                        Text("up \(Clock.compact(now.timeIntervalSince(session.startedAt)))").fixedSize()
                    }
                    .font(.system(size: 11.5)).foregroundStyle(Theme.muted)
                    if approval {
                        HStack(spacing: 5) {
                            Image(systemName: "hand.raised.fill")
                            Text(session.detail ?? "Waiting for permission")
                        }.font(Theme.mono).foregroundStyle(tint).padding(.top, 2)
                    }
                }
                .lineLimit(1)
            }
            .padding(.horizontal, 11).padding(.vertical, 10)
            .background((approval ? tint : Theme.muted).opacity(selected ? 0.12 : approval ? 0.07 : 0),
                        in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(tint.opacity(selected ? 0.43 : 0)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("\(session.kind.displayName) · pid \(session.pid)\(session.tty.map { " · \($0)" } ?? "")\n\(session.cwd)\n"
              + (session.confidence == .exact ? "State reported by hooks" : "State inferred from transcript and process activity"))
        .contextMenu {
            Button("Switch to Terminal") { actions.focus(session) }
            Button("Reveal in Finder") { actions.reveal(session) }
            Button("Copy Path") { actions.copyPath(session) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(session.kind.displayName), \(session.title), \(session.state.label), \(session.detail ?? "")")
        .accessibilityHint("Switches to the terminal running this agent")
    }
}
