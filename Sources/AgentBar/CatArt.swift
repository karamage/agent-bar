import AgentBarCore
import AppKit

enum CatArt {
    static let ink: UInt32 = 0x291e38, cream: UInt32 = 0xfff9e6, gold: UInt32 = 0xffa046
    static let peach: UInt32 = 0xff887a, shade: UInt32 = 0xf5c3a4, rust: UInt32 = 0xd66138
    static let palette: [Character: UInt32] = [
        "#": ink, "w": cream, "o": gold, "p": peach, "s": shade, "r": rust, "l": 0xb5a1ed,
        "v": 0x7965a7, "h": 0xf4dfff, "b": 0x514163, "a": 0xff5352
    ]

    /// Dedicated 28 × 18 sprite. The eyes and paws stay legible at one point per pixel.
    static func menu(_ pose: CatPose, frame f: Int) -> CGImage {
        let p = Pixels(28, 18)
        let asleep = pose == .sleeping || pose == .away
        let lift = pose == .calling && [1, 2, 4].contains(f)
        let bob = pose == .typing && f % 4 == 1
        let y = asleep ? (f == 1 ? 4 : 5) : (lift ? 0 : bob ? 2 : 1)
        let tail = pose == .typing ? [0, 1, 2, 1][f / 2 % 4] : 0
        p.stamp(0, 7 + tail, [".###", "#woo#", "#oor#", "#roo#", ".#oo###", "..#rooo#", "...####"], palette)
        p.round(4, 10, 18, 8, 2, ink)
        p.round(5, 11, 16, 6, 1, cream)
        p.stamp(5, y, [
            "..##........##",
            ".#oo#......#ww#",
            ".#opo######wpw#",
            ".#ooooowwwwwww#",
            "#ooooowwwwwwwww#",
            "#oowwwwwwwwwwww#",
            "#wwwwwwwwwwwwww#",
            "#wwwwwwwwwwwwww#",
            "#wppwww##wwwppw#",
            ".#swww#ww#wwws#",
            "..#sswwwwwwss#",
            "...##########"
        ], palette)
        for x in [9, 16] {
            if asleep || (pose == .typing && f == 13) {
                p.box(x - 1, y + 7, 3, 1, ink)
            } else {
                p.box(x, y + 5, 1, 3, ink)
                p.box(x + (x == 9 ? 1 : -1), y + 5, 1, 3, ink)
            }
        }
        if pose == .typing {
            p.stamp(7, 14, ["#################", "#vvvvvvvvvvvvvvv#", "#llllllllllllllv#", ".###############"], palette)
            for (i, x) in [8, 14].enumerated() {
                p.stamp(x, 11 + ((f / 2 + i) % 2) * 2, [".###.", "#www#", "#wsw#", ".###."], palette)
            }
            p.stamp(19, 8, ["..#######", "..#hlllv#", ".#hlllv#", ".#llwlv#", ".#lwwlv#", "#hlllv#", "#llllv#", "######"], palette)
        } else if pose == .calling {
            p.box(7, y + 12, 12, 1, 0xff504c)
            p.box(12, y + 12, 2, 2, gold)
            p.stamp(18, lift ? 8 : 11, [".####", "#wpwp#", "#wppw#", "#wwww#", "#wwws#", ".###"], palette)
            p.stamp(22, lift ? 0 : 1, [".###", "#aaa#", "#aaa#", "#aaa#", ".###", ".#a#", ".###"], palette)
        } else if pose == .sleeping {
            p.stamp(21, f % 2, ["#######", "#wwwww#", "####w##", "..#w#..", ".#w####", "#wwwww#", "#######"], palette)
        } else {
            p.stamp(18, 13, [".####", "#ooor#", "#orro#", ".####"], palette)
        }
        return p.image
    }

    static func face(_ p: Pixels, x: Int, y: Int, closed: Bool = false) {
        // Two asymmetric ears and a marmalade fringe.
        for i in 0..<2 {
            let a = i == 0 ? x + 2 : x + 22
            for j in 0..<13 {
                let dx = min(j, 8)
                let edge = a + (i == 0 ? 0 : 8 - dx)
                p.box(edge, y + j, 4 + dx, 1, ink)
                if j > 1 { p.box(edge + 2, y + j, dx, 1, i == 0 ? gold : cream) }
                if j > 4 { p.box(i == 0 ? a + 3 : a + 12 - dx, y + j, dx - 3, 1, peach) }
            }
        }
        p.round(x, y + 9, 36, 19, 5, ink)
        p.round(x + 2, y + 10, 32, 16, 4, shade)
        p.round(x + 2, y + 9, 32, 15, 4, cream)
        p.box(x + 11, y + 6, 14, 2, ink)
        p.box(x + 10, y + 8, 16, 5, cream)
        for (i, w) in [6, 9, 12, 13, 12, 11, 9, 7, 5, 4, 2].enumerated() {
            p.box(x + [10, 8, 6, 4, 4, 3, 3, 2, 2, 2, 2][i], y + 8 + i, w, 1, gold)
        }
        p.box(x + 8, y + 9, 2, 3, rust)
        p.box(x + 12, y + 8, 2, 3, rust)
        for eye in [x + 9, x + 24] {
            if closed {
                p.box(eye - 1, y + 18, 5, 2, ink)
                p.box(eye, y + 20, 3, 1, ink)
            } else {
                p.box(eye, y + 15, 3, 5, ink)
                p.box(eye, y + 15, 1, 1, 0xffffff)
            }
        }
        for cheek in [x + 4, x + 27] {
            p.box(cheek, y + 20, 5, 2, peach)
        }
        p.stamp(x + 14, y + 18, ["...##...", "#..##..#", ".##..##."], palette)
        for side in [x - 1, x + 33] {
            p.box(side, y + 18, 4, 1, ink)
            p.box(side, y + 22, 4, 1, ink)
        }
    }

    static func portrait(_ pose: CatPose, frame f: Int) -> CGImage {
        let p = Pixels(76, 48)
        let sleep = pose == .sleeping || pose == .away
        let wave = pose == .calling && [1, 2, 4].contains(f)
        let y = sleep ? (f == 1 ? 15 : 16) : wave ? 1 : (pose == .typing && f % 4 == 1 ? 6 : 5)
        let sway = pose == .typing ? [0, 1, 2, 3, 3, 2, 1, 0][f % 8] : 0
        // Tail curls around behind the left haunch.
        p.round(5, 34, 24, 13, 5, ink)
        p.round(7, 36, 20, 9, 4, gold)
        p.round(2 + sway, 24, 11, 17, 4, ink)
        p.round(4 + sway, 26, 7, 15, 3, gold)
        p.box(4 + sway, 31, 7, 3, rust)
        p.box(5 + sway, 37, 6, 3, rust)
        p.round(5 + sway, 26, 5, 4, 1, cream)
        p.round(12, sleep ? 26 : 22, 39, sleep ? 21 : 25, 9, ink)
        p.round(14, sleep ? 28 : 24, 35, sleep ? 17 : 21, 8, gold)
        p.round(22, 28, 26, 17, 6, cream)
        p.box(15, 36, 5, 2, rust)
        p.box(15, 40, 4, 2, rust)
        face(p, x: 15, y: y, closed: sleep || (pose == .typing && f == 13))
        func paw(_ x: Int, _ y: Int) {
            p.round(x, y, 11, 9, 3, ink)
            p.round(x + 2, y + 2, 7, 5, 2, cream)
            p.box(x + 5, y + 5, 1, 2, shade)
        }
        if pose == .typing {
            p.round(22, 41, 48, 6, 1, ink)
            p.box(24, 42, 43, 2, 0xc3a9ef)
            p.box(24, 44, 43, 1, 0x74618f)
            for i in 0..<5 { p.box(26 + i * 4, 40, 3, 1, ink) }
            paw(24, 31 + (f / 2 % 2) * 4)
            paw(36, 35 - (f / 2 % 2) * 4)
            for j in 0..<22 {
                let x = 49 - j / 4
                p.box(x, j + 22, 25, 1, ink)
                if (2...19).contains(j) {
                    p.box(x + 2, j + 22, 21, 1, 0x8871ba)
                    p.box(x + 3, j + 22, 20, 1, 0xc4b1fa)
                    p.box(x + 3, j + 22, j == 2 ? 20 : 1, 1, 0xf3ddff)
                }
            }
            p.stamp(55, 29, ["..ww.ww..", "..ww.ww..", "w.......w", "w..www..w", "..wwwww..", ".wwwwwww.", ".www.www."], palette)
            if f % 4 < 2 {
                p.box(58, 13 - f % 2, 2, 5, cream)
                p.box(65, 17 - f % 2, 3, 2, cream)
            }
        } else {
            paw(22, 38)
            if pose == .calling {
                p.round(20, y + 27, 26, 5, 2, ink)
                p.box(22, y + 28, 22, 2, 0xff504c)
                p.round(30, y + 29, 7, 6, 2, ink)
                p.round(31, y + 30, 5, 4, 1, gold)
                p.box(32, y + 30, 2, 1, cream)
                let h = wave ? 21 : 28
                p.round(43, h, 14, 45 - h, 4, ink)
                p.round(45, h + 2, 10, 41 - h, 3, cream)
                p.stamp(46, h + 3, ["...pp...", "pp.pp.pp", "pp....pp", "...pp...", "..pppp..", "..pppp.."], palette)
                p.round(55, y, 17, 19, 4, ink)
                p.round(57, y + 2, 13, 15, 3, 0xff504c)
                p.box(62, y + 4, 3, 7, cream)
                p.box(62, y + 13, 3, 2, cream)
                p.stamp(54, y + 15, ["..#aa", ".#aa#", ".#a#", "###"], palette)
            } else {
                paw(37, 38)
                if pose == .sleeping {
                    for i in 0...1 {
                        let x = 52 + i * 11, yy = 11 - i * 8 - (f + i) % 3
                        p.stamp(x, yy, ["########", "#wwwwww#", "####ww##", "..#ww#..", ".#ww#...", "##ww####", "#wwwwww#", "########"], palette)
                    }
                }
            }
        }
        return p.image
    }
}
