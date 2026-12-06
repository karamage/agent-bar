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
    /// Fixed clock for deterministic screenshots.
    var frozenNow: Date?

    var body: some View {
        VStack(spacing: 0) {
            Header(summary: model.summary)
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 12)

            Divider().opacity(0.5)

            if model.sessions.isEmpty {
                EmptyState().padding(.vertical, 34)
            } else {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let now = frozenNow ?? context.date
                    let list = VStack(spacing: 2) {
                        ForEach(Array(model.sessions.enumerated()), id: \.element.id) { index, session in
                            SessionRow(session: session, index: index, now: now,
                                       selected: model.selection == session.id, actions: actions)
                                .onHover { if $0 { model.selection = session.id } }
                        }
                    }
                    .padding(6)
                    if model.sessions.count > 6 {
                        ScrollView(.vertical, showsIndicators: false) { list }.frame(height: 6 * 58 + 12)
                    } else {
                        list
                    }
                }
            }

            Divider().opacity(0.5)
            Footer(hooksInstalled: model.hooksInstalled, actions: actions)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
        }
        .frame(width: 392)
    }
}

// MARK: - Header

private struct Header: View {
    var summary: SessionSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(headline)
                    .font(.system(size: 15, weight: .semibold))
                    .contentTransition(.numericText())
                Spacer()
                Text("AGENTBAR")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(2.2)
                    .foregroundStyle(.tertiary)
            }
            StateBar(summary: summary)
            HStack(spacing: 14) {
                Legend(color: Theme.approval, count: summary.needsApproval, label: "needs you")
                Legend(color: Theme.running, count: summary.running, label: "running")
                Legend(color: Color.secondary.opacity(0.6), count: summary.waiting, label: "waiting")
                Spacer()
            }
        }
        .animation(.snappy(duration: 0.35), value: summary)
    }

    private var headline: String {
        if summary.total == 0 { return "All quiet" }
        if summary.needsApproval > 0 {
            return summary.needsApproval == 1 ? "1 agent needs you" : "\(summary.needsApproval) agents need you"
        }
        if summary.running > 0 { return summary.running == 1 ? "1 agent at work" : "\(summary.running) agents at work" }
        return summary.waiting == 1 ? "1 agent waiting" : "\(summary.waiting) agents waiting"
    }
}

/// A proportional bar: the whole fleet at a glance.
private struct StateBar: View {
    var summary: SessionSummary

    var body: some View {
        GeometryReader { geo in
            let total = max(summary.total, 1)
            let gap: CGFloat = summary.total > 1 ? 3 : 0
            let segments: [(Color, Int)] = [
                (Theme.approval, summary.needsApproval),
                (Theme.running, summary.running),
                (Color.secondary.opacity(0.35), summary.waiting),
            ].filter { $0.1 > 0 }
            let usable = geo.size.width - gap * CGFloat(max(segments.count - 1, 0))
            HStack(spacing: gap) {
                if segments.isEmpty {
                    Capsule().fill(Color.secondary.opacity(0.15))
                } else {
                    ForEach(Array(segments.enumerated()), id: \.offset) { _, seg in
                        Capsule()
                            .fill(seg.0.gradient)
                            .frame(width: usable * CGFloat(seg.1) / CGFloat(total))
                    }
                }
            }
        }
        .frame(height: 4)
    }
}

private struct Legend: View {
    var color: Color
    var count: Int
    var label: String

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text("\(count)").font(.system(size: 11, weight: .semibold).monospacedDigit())
                .contentTransition(.numericText())
            Text(label).font(.system(size: 11)).foregroundStyle(.secondary)
        }
        .opacity(count == 0 ? 0.45 : 1)
    }
}

// MARK: - Row

struct SessionRow: View {
    var session: AgentSession
    var index: Int
    var now: Date
    var selected: Bool
    var actions: PopoverActions

    var body: some View {
        Button { actions.focus(session) } label: {
            HStack(alignment: .top, spacing: 11) {
                Monogram(kind: session.kind, state: session.state)
                    .padding(.top, 1)

                VStack(alignment: .leading, spacing: 4) {
                    // Line 1 — where: repo + branch            state + time in state
                    HStack(spacing: 6) {
                        Text(session.title)
                            .font(.system(size: 13, weight: .semibold))
                            .lineLimit(1)
                            .layoutPriority(2)
                        if let branch = session.git?.branch {
                            BranchChip(branch: branch, isWorktree: session.git?.isLinkedWorktree == true)
                        }
                        Spacer(minLength: 6)
                        HStack(spacing: 5) {
                            StatusDot(state: session.state, now: now)
                            Text(stateLabel)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(session.state == .waiting ? Color.secondary : Theme.color(for: session.state))
                            Text(Clock.timer(now.timeIntervalSince(session.stateSince)))
                                .font(Theme.mono.monospacedDigit())
                                .foregroundStyle(.primary.opacity(session.state == .waiting ? 0.55 : 0.9))
                        }
                        .fixedSize()
                        .layoutPriority(3)
                    }
                    // Line 2 — path                              session age
                    HStack(spacing: 6) {
                        Text(session.displayPath)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 6)
                        HStack(spacing: 4) {
                            if index < 9 {
                                Text("⌘\(index + 1)")
                                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                                    .padding(.horizontal, 4).padding(.vertical, 1)
                                    .background(RoundedRectangle(cornerRadius: 3).strokeBorder(.tertiary, lineWidth: 0.5))
                                    .opacity(selected ? 1 : 0)
                            }
                            Text("up \(Clock.compact(now.timeIntervalSince(session.startedAt)))")
                                .font(.system(size: 10.5).monospacedDigit())
                        }
                        .foregroundStyle(.tertiary)
                        .fixedSize()
                    }
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)

                    // Line 3 (approval only) — what it wants to do
                    if session.state == .needsApproval {
                        HStack(spacing: 5) {
                            Image(systemName: "hand.raised.fill").font(.system(size: 9, weight: .bold))
                            Text(session.detail ?? "Waiting for permission")
                                .font(.system(size: 11, weight: .medium, design: session.detail == nil ? .default : .monospaced))
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                        .foregroundStyle(Theme.approval)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Theme.approval.opacity(0.14)))
                        .padding(.top, 1)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background(RowBackground(selected: selected, state: session.state))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .help("\(session.kind.displayName) · pid \(session.pid)\(session.tty.map { " · \($0)" } ?? "")\n\(session.cwd)\n"
              + (session.confidence == .exact ? "State reported by hooks" : "State inferred from transcript and process activity"))
        .contextMenu {
            Button("Switch to Terminal") { actions.focus(session) }
            Button("Reveal in Finder") { actions.reveal(session) }
            Button("Copy Path") { actions.copyPath(session) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(session.kind.displayName), \(session.title), \(session.state.label)")
        .accessibilityHint("Switches to the terminal running this agent")
    }

    private var stateLabel: String {
        switch session.state {
        case .needsApproval: return "Needs you"
        case .running: return "Running"
        case .waiting: return "Idle"
        }
    }
}

private struct RowBackground: View {
    var selected: Bool
    var state: SessionState

    var body: some View {
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(selected ? Color.primary.opacity(0.075) : Color.clear)
            if state == .needsApproval {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(LinearGradient(colors: [Theme.approval.opacity(0.16), Theme.approval.opacity(0.0)],
                                         startPoint: .leading, endPoint: .trailing))
                Capsule().fill(Theme.approval).frame(width: 3).padding(.vertical, 10)
            }
        }
        .animation(.easeOut(duration: 0.12), value: selected)
    }
}

private struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

/// Agent monogram tile. The ring echoes the state colour.
private struct Monogram: View {
    var kind: AgentKind
    var state: SessionState

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Theme.tint(for: kind).gradient.opacity(0.95))
            Text(kind.monogram)
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
        }
        .frame(width: 30, height: 30)
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Theme.approval.opacity(state == .needsApproval ? 0.95 : 0), lineWidth: 1.5)
                .padding(-3)
        )
        .saturation(state == .waiting ? 0.35 : 1)
        .opacity(state == .waiting ? 0.8 : 1)
    }
}

private struct BranchChip: View {
    var branch: String
    var isWorktree: Bool

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: isWorktree ? "square.stack.3d.up.fill" : "arrow.triangle.branch")
                .font(.system(size: 8.5, weight: .semibold))
            Text(branch).lineLimit(1).truncationMode(.middle)
        }
        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
        .foregroundStyle(isWorktree ? Color.primary.opacity(0.75) : Color.secondary)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Capsule().fill(Color.primary.opacity(isWorktree ? 0.1 : 0.06)))
        .help(isWorktree ? "Linked git worktree on \(branch)" : "Branch \(branch)")
    }
}

/// Solid for idle and running (with a soft halo); approval blinks once per
/// second, driven by the shared 1 Hz clock instead of a perpetual animation,
/// so an open popover costs a few frames per second rather than 120.
struct StatusDot: View {
    var state: SessionState
    var now: Date

    var body: some View {
        let lit = state != .needsApproval || Int(now.timeIntervalSince1970) % 2 == 0
        Circle()
            .fill(state == .waiting ? Color.secondary.opacity(0.5) : Theme.color(for: state))
            .frame(width: 7, height: 7)
            .shadow(color: state == .waiting ? .clear : Theme.color(for: state).opacity(0.7), radius: 3)
            .opacity(lit ? 1 : 0.3)
            .animation(.easeInOut(duration: 0.25), value: lit)
    }
}

// MARK: - Empty & footer

private struct EmptyState: View {
    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 4) {
                ForEach(0..<3) { i in
                    Capsule().fill(Color.secondary.opacity(0.25 + Double(i) * 0.12))
                        .frame(width: 4, height: 14 + CGFloat(i) * 4)
                }
            }
            Text("No agents running")
                .font(.system(size: 13, weight: .semibold))
            Text("Start `claude` or `codex` in any terminal.\nAgentBar will pick it up within seconds.")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct Footer: View {
    var hooksInstalled: Bool
    var actions: PopoverActions

    var body: some View {
        HStack(spacing: 8) {
            if hooksInstalled {
                Label("Precise mode", systemImage: "bolt.fill")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .help("Claude Code hooks are installed: approvals are detected instantly and exactly.")
            } else {
                Button(action: actions.enablePreciseMode) {
                    Label("Enable precise mode", systemImage: "bolt")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.running)
                }
                .buttonStyle(.borderless)
                .help("Installs lightweight Claude Code hooks for exact, instant approval detection.")
            }
            Spacer()
            Text("⌃⌥A")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.tertiary)
            Button(action: actions.showSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Settings")
        }
    }
}
