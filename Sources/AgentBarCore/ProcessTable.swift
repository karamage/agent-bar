import Darwin
import Foundation

/// One row of the kernel process table. Cheap to produce: the whole table
/// comes from a single `sysctl(KERN_PROC_ALL)` call.
public struct ProcessInfoRow: Sendable {
    public var pid: Int32
    public var ppid: Int32
    public var comm: String
    public var startedAt: Date
    /// Controlling terminal device, nil for daemons.
    public var tdev: Int32?
}

public struct ProcessTable: Sendable {
    public private(set) var rows: [Int32: ProcessInfoRow] = [:]
    public private(set) var children: [Int32: [Int32]] = [:]

    public init(rows: [ProcessInfoRow]) {
        for r in rows {
            self.rows[r.pid] = r
            children[r.ppid, default: []].append(r.pid)
        }
    }

    /// Snapshot of every process visible to this user.
    public static func snapshot() -> ProcessTable {
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0]
        var size = 0
        guard sysctl(&mib, 4, nil, &size, nil, 0) == 0 else { return ProcessTable(rows: []) }
        // The table can grow between the two calls; leave headroom.
        size += size / 8
        let stride = MemoryLayout<kinfo_proc>.stride
        var buffer = [kinfo_proc](repeating: kinfo_proc(), count: size / stride)
        let ok = buffer.withUnsafeMutableBytes { raw -> Bool in
            var len = raw.count
            return sysctl(&mib, 4, raw.baseAddress, &len, nil, 0) == 0 && { size = len; return true }()
        }
        guard ok else { return ProcessTable(rows: []) }
        let count = size / stride
        var rows: [ProcessInfoRow] = []
        rows.reserveCapacity(count)
        for i in 0..<count {
            let k = buffer[i]
            let pid = k.kp_proc.p_pid
            if pid == 0 { continue }
            let comm = withUnsafeBytes(of: k.kp_proc.p_comm) { raw in
                String(decoding: raw.prefix(while: { $0 != 0 }), as: UTF8.self)
            }
            let tv = k.kp_proc.p_starttime
            let start = Date(timeIntervalSince1970: TimeInterval(tv.tv_sec) + TimeInterval(tv.tv_usec) / 1_000_000)
            let tdev = k.kp_eproc.e_tdev
            rows.append(ProcessInfoRow(pid: pid, ppid: k.kp_eproc.e_ppid, comm: comm,
                                       startedAt: start, tdev: tdev == -1 ? nil : tdev))
        }
        return ProcessTable(rows: rows)
    }

    public func ancestors(of pid: Int32, limit: Int = 32) -> [Int32] {
        var out: [Int32] = []
        var cur = rows[pid]?.ppid ?? 0
        while cur > 1, out.count < limit, let row = rows[cur] {
            out.append(cur)
            cur = row.ppid
        }
        return out
    }

    /// Latest start time among descendants (depth-first, bounded).
    public func newestDescendantStart(of pid: Int32) -> Date? {
        var newest: Date?
        var stack = children[pid] ?? []
        var visited = 0
        while let p = stack.popLast(), visited < 256 {
            visited += 1
            if let r = rows[p] {
                if newest == nil || r.startedAt > newest! { newest = r.startedAt }
                stack.append(contentsOf: children[p] ?? [])
            }
        }
        return newest
    }
}

// MARK: - Per-process details (only called for candidates)

public enum ProcInspect {
    /// Executable path and argv via `KERN_PROCARGS2`.
    public static func arguments(pid: Int32) -> (exec: String, argv: [String])? {
        var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid]
        var size = 0
        guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > MemoryLayout<Int32>.size else { return nil }
        var buf = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 3, &buf, &size, nil, 0) == 0 else { return nil }
        let argc = buf.withUnsafeBytes { $0.load(as: Int32.self) }
        var i = MemoryLayout<Int32>.size
        func readCString() -> String? {
            guard i < size else { return nil }
            let start = i
            while i < size, buf[i] != 0 { i += 1 }
            let s = String(decoding: buf[start..<i], as: UTF8.self)
            return s
        }
        guard let exec = readCString() else { return nil }
        while i < size, buf[i] == 0 { i += 1 }
        var argv: [String] = []
        while argv.count < Int(argc), let a = readCString() {
            argv.append(a)
            i += 1
        }
        return (exec, argv)
    }

    public static func cwd(pid: Int32) -> String? {
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size) == size else { return nil }
        let path = withUnsafeBytes(of: info.pvi_cdir.vip_path) { raw in
            String(decoding: raw.prefix(while: { $0 != 0 }), as: UTF8.self)
        }
        return path.isEmpty ? nil : path
    }

    private static let timebase: (numer: UInt64, denom: UInt64) = {
        var tb = mach_timebase_info_data_t()
        mach_timebase_info(&tb)
        return (UInt64(tb.numer), UInt64(max(tb.denom, 1)))
    }()

    /// Total CPU time consumed, in nanoseconds.
    public static func cpuNanos(pid: Int32) -> UInt64? {
        var info = proc_taskinfo()
        let size = Int32(MemoryLayout<proc_taskinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &info, size) == size else { return nil }
        let ticks = info.pti_total_user &+ info.pti_total_system
        return ticks &* timebase.numer / timebase.denom
    }

    private static let ttyLock = NSLock()
    nonisolated(unsafe) private static var ttyCache: [Int32: String] = [:]

    /// `devname()` scans a device database (~0.7 ms), so results are memoised.
    public static func ttyName(_ dev: Int32) -> String? {
        ttyLock.lock()
        defer { ttyLock.unlock() }
        if let name = ttyCache[dev] { return name }
        guard let p = devname(dev, mode_t(S_IFCHR)) else { return nil }
        let name = String(cString: p)
        ttyCache[dev] = name
        return name
    }

    public static func isAlive(_ pid: Int32) -> Bool {
        kill(pid, 0) == 0 || errno == EPERM
    }
}

enum FileStat {
    /// `stat(2)` mtime: ~40× cheaper than `FileManager.attributesOfItem`.
    static func mtime(_ path: String) -> Date? {
        var st = stat()
        guard stat(path, &st) == 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(st.st_mtimespec.tv_sec) + TimeInterval(st.st_mtimespec.tv_nsec) / 1e9)
    }
}
