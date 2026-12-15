import AgentBarCore
import AppKit

enum CatArt {
    static let ink: UInt32 = 0x291e38
    static let cream: UInt32 = 0xfffdf5
    static let gold: UInt32 = 0xffbe55
    static let peach: UInt32 = 0xffa6b0
    static let earPink: UInt32 = 0xffc8cf
    static let shade: UInt32 = 0xf2e0d0
    static let rust: UInt32 = 0xd66138
    static let palette: [Character: UInt32] = [
        "#": ink,
        "w": cream,
        "H": 0xffffff,
        "o": gold,
        "p": peach,
        "e": earPink,
        "s": shade,
        "r": rust,
        "l": 0xc7b6f7,
        "v": 0x8d78bf,
        "h": 0xf3e8ff,
        "a": 0xff6266,
        "c": 0xff6e6a,
    ]

    /// Dedicated 28 × 18 yurukyara mochi-cat sprite for the menu bar.
    static func menu(_ pose: CatPose, frame f: Int) -> CGImage {
        let p = Pixels(28, 18)
        let asleep = pose == .sleeping || pose == .away
        let lift = pose == .calling && [1, 2, 4].contains(f)
        let bob = pose == .typing && f % 4 == 1
        let blink = asleep || (pose == .typing && f == 13)

        if asleep {
            // Unified melted mochi loaf — no overlapping body seams or side flaps.
            p.stamp(0, 12, [
                ".##..",
                "#ww#.",
                "#www#",
                ".#sw#",
                "..###",
            ], palette)
            if f == 1 {
                p.stamp(3, 6, [
                    "..#...........#..",
                    ".#w##.......##w#.",
                    ".#www#######www#.",
                    "#wwwwwwwwwwwwwww#",
                    "#wwwwwwwwwwwwwww#",
                    "#ww##w#w#w#w##ww#",
                    "#wppwww#w#wwwppw#",
                    "#wwwwwwwwwwwwwww#",
                    "#swwwwwwwwwwwwws#",
                    ".#sssssssssssss#.",
                    "..#############..",
                ], palette)
            } else {
                p.stamp(3, 7, [
                    "..#...........#..",
                    ".#w##.......##w#.",
                    ".#www#######www#.",
                    "#wwwwwwwwwwwwwww#",
                    "#wwwwwwwwwwwwwww#",
                    "#ww##w#w#w#w##ww#",
                    "#wppwww#w#wwwppw#",
                    "#swwwwwwwwwwwwws#",
                    ".#sssssssssssss#.",
                    "..#############..",
                ], palette)
            }
            if pose == .sleeping {
                p.stamp(21, f % 2, [
                    "#######",
                    "#wwwww#",
                    "####w##",
                    "..#w#..",
                    ".#w####",
                    "#wwwww#",
                    "#######",
                ], palette)
            } else {
                // Cute tucked front paws when off duty.
                p.stamp(6, 15, [".##.", "#ww#", ".##."], palette)
                p.stamp(13, 15, [".##.", "#ww#", ".##."], palette)
            }
            return p.image
        }

        let y = lift ? 0 : (bob ? 2 : 1)
        let tailY = (lift ? 8 : 9) + (pose == .typing ? [0, 1, 1, 0][f / 2 % 4] : 0)

        // Small curved white mochi tail on the left.
        p.stamp(0, tailY, [
            ".##..",
            "#ww#.",
            "#www#",
            ".#sw#",
            "..###",
        ], palette)

        // Plump squishy mochi body under the head.
        let bodyY = lift ? 9 : 10
        p.stamp(4, bodyY, [
            ".###############.",
            "#wwwwwwwwwwwwwww#",
            "#wwwwwwwwwwwwwww#",
            "#wwwwwwwwwwwwwww#",
            "#wwwwwwwwwwwwwww#",
            "#swwwwwwwwwwwwws#",
            ".#sssssssssssss#.",
            "..#############..",
        ], palette)
        if lift {
            p.stamp(5, 16, [".#sssssssssss#.", "..###########.."], palette)
        }

        // Round mochi head with cute cat ears and happy ω mouth.
        p.stamp(3, y, [
            "..#...........#..",
            ".#w##.......##w#.",
            ".#www#######www#.",
            "#wwwwwwwwwwwwwww#",
            "#wwwwwwwwwwwwwww#",
            "#wwwwwwwwwwwwwww#",
            "#wwwww#w#w#wwwww#",
            "#wppwww#w#wwwppw#",
            ".#swwwwwwwwwwws#.",
            "..#sssssssssss#..",
            "...###########...",
        ], palette)

        // Pure round bead eyes (open) or gentle blink.
        for ex in [6, 15] {
            if blink {
                p.box(ex, y + 6, 2, 1, ink)
            } else {
                p.box(ex, y + 5, 2, 2, ink)
            }
        }

        if pose == .typing {
            // Pastel-lavender mini laptop and alternating tapping paws.
            p.stamp(6, 14, [
                "##################",
                "#lllllllllllllllv#",
                "#vvvvvvvvvvvvvvv#.",
                ".###############..",
            ], palette)
            for (i, px) in [7, 13].enumerated() {
                p.stamp(px, 12 + ((f / 2 + i) % 2) * 2, [
                    ".##.",
                    "#ww#",
                    ".##.",
                ], palette)
            }
            p.stamp(19, 8, [
                "..#######",
                "..#hlllv#",
                ".#hllllv#",
                ".#llwllv#",
                ".#lwwwlv#",
                "#hllllv#.",
                "#lllllv#.",
                "#######..",
            ], palette)
        } else if pose == .calling {
            // Simple coral collar + tiny gold bell.
            p.box(7, y + 10, 9, 1, 0xff6266)
            p.box(11, y + 10, 2, 2, gold)
            // Raised stubby paw with pink bean pad.
            p.stamp(17, lift ? 7 : 10, [
                ".###.",
                "#wpw#",
                "#www#",
                "#www#",
                ".###.",
            ], palette)
            // Coral exclamation alert.
            p.stamp(22, lift ? 0 : 1, [
                ".###.",
                "#aaa#",
                "#aaa#",
                "#aaa#",
                ".###.",
                ".#a#.",
                ".###.",
            ], palette)
        }
        return p.image
    }

    /// Draws wide-set bead eyes, rosy cheeks, and tiny ω smile inside a face at (x, y).
    private static func expression(_ p: Pixels, x: Int, y: Int, closed: Bool) {
        for ex in [x + 8, x + 24] {
            if closed {
                p.stamp(ex - 1, y + 16, [
                    "#...#",
                    ".###.",
                ], palette)
            } else {
                // Clean pure 3×3 bead eyes — classic simple yurukyara cuteness.
                p.box(ex, y + 15, 3, 3, ink)
            }
        }
        for cx in [x + 4, x + 27] {
            p.stamp(cx, y + 18, [
                ".pp.",
                "pppp",
            ], palette)
        }
        p.stamp(x + 14, y + 17, [
            "#..#..#",
            ".##.##.",
        ], palette)
    }

    /// Plump 35 × 26 yurukyara mochi-cat face (used in portrait and app icon).
    static func face(_ p: Pixels, x: Int, y: Int, closed: Bool = false) {
        p.stamp(x, y + 1, [
            ".....##.....................##.....",
            "....####...................####....",
            "....##ww##...............##ww##....",
            "...##wwew##..#########..##weww##...",
            "...##wweww###############wweww##...",
            "..##wwwwwwwwwwwwwwwwwwwwwwwwwww##..",
            "..##wwwwwwwwwwwwwwwwwwwwwwwwwww##..",
            ".##wwwwwwwwwwwwwwwwwwwwwwwwwwwww##.",
            ".##wwwwwwwwwwwwwwwwwwwwwwwwwwwww##.",
            ".##wwwwwwwwwwwwwwwwwwwwwwwwwwwww##.",
            "##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
            "##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
            "##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
            "##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
            "##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
            "##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
            "##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
            "##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
            "##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
            ".##wwwwwwwwwwwwwwwwwwwwwwwwwwwww##.",
            ".##swwwwwwwwwwwwwwwwwwwwwwwwwwws##.",
            "..##sswwwwwwwwwwwwwwwwwwwwwwwss##..",
            "...##ssswwwwwwwwwwwwwwwwwwwsss##...",
            "....###sssssssssssssssssssss###....",
            "......#####sssssssssssss#####......",
            ".........#################.........",
        ], palette)
        expression(p, x: x, y: y, closed: closed)
    }

    /// 76 × 48 rooftop portrait of Mochi in each state.
    static func portrait(_ pose: CatPose, frame f: Int) -> CGImage {
        let p = Pixels(76, 48)
        let sleep = pose == .sleeping || pose == .away

        func paw(_ px: Int, _ py: Int) {
            p.stamp(px, py, [
                "..#####..",
                ".##www##.",
                "##wwwww##",
                "##wwwww##",
                "##wswww##",
                ".##sss##.",
                "..#####..",
            ], palette)
        }

        if sleep {
            // Unified squishy mochi loaf — seamlessly melts into the rooftop!
            let y = f == 1 ? 18 : 19
            // Small curled mochi tail tucked gently on the left.
            p.stamp(4, 34, [
                "...####.....",
                "..##ww##....",
                ".##wwww##...",
                ".##wwww##...",
                ".##wwwww##..",
                "..##swwww##.",
                "...##sswww##",
                "....###sss##",
                "......######",
            ], palette)
            // Single seamless wide mochi loaf with cute cat ears on top.
            p.stamp(11, y + 1, [
                "......##.....................##......",
                ".....####...................####.....",
                ".....##ww##...............##ww##.....",
                "....##wwew##..#########..##weww##....",
                "....##wweww###############wweww##....",
                "...##wwwwwwwwwwwwwwwwwwwwwwwwwww##...",
                "...##wwwwwwwwwwwwwwwwwwwwwwwwwww##...",
                "..##wwwwwwwwwwwwwwwwwwwwwwwwwwwww##..",
                "..##wwwwwwwwwwwwwwwwwwwwwwwwwwwww##..",
                ".##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##.",
                ".##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##.",
                ".##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##.",
                "##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
                "##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
                "##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
                "##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
                "##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
                "##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
                "##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
                "##wwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
                "##swwwwwwwwwwwwwwwwwwwwwwwwwwwwwwws##",
                "##sswwwwwwwwwwwwwwwwwwwwwwwwwwwwwss##",
                ".##sswwwwwwwwwwwwwwwwwwwwwwwwwwwss##.",
                ".##ssswwwwwwwwwwwwwwwwwwwwwwwwwsss##.",
                "..###sssssssssssssssssssssssssss###..",
                "....#####sssssssssssssssssss#####....",
                ".......#######################.......",
            ], palette)
            if y == 18 {
                // Keep bottom planted on the rooftop while breathing up 1px.
                p.stamp(12, 43, [
                    "##ssswwwwwwwwwwwwwwwwwwwwwwwwwsss##",
                    ".###sssssssssssssssssssssssssss###.",
                    "...#####sssssssssssssssssss#####...",
                    "......#######################......",
                ], palette)
            }
            expression(p, x: 12, y: y + 1, closed: true)
            paw(18, 40)
            paw(33, 40)
            if pose == .sleeping {
                for i in 0...1 {
                    let zx = 50 + i * 11
                    let zy = 12 - i * 8 - (f + i) % 3
                    p.stamp(zx, zy, [
                        "########",
                        "#wwwwww#",
                        "####ww##",
                        "..#ww#..",
                        ".#ww#...",
                        "##ww####",
                        "#wwwwww#",
                        "########",
                    ], palette)
                }
            }
            return p.image
        }

        let wave = pose == .calling && [1, 2, 4].contains(f)
        let y = wave ? 2 : (pose == .typing && f % 4 == 1 ? 6 : 5)
        let sway = pose == .typing ? [0, 1, 2, 2, 1, 0, 0, 1][f % 8] : 0

        // Cute small soft curved mochi tail on the left.
        p.stamp(4 + sway, wave ? 24 : 26, [
            "...####.....",
            "..##ww##....",
            ".##wwww##...",
            ".##wwww##...",
            ".##wwww##...",
            ".##wwwww##..",
            "..##wwww##..",
            "..##wwwww##.",
            "...##swwww##",
            "....##sswww#",
            ".....###sss#",
            ".......#####",
        ], palette)

        // Upright chubby daifuku-mochi sitting body.
        p.stamp(13, wave ? 22 : 24, [
            ".......###################.......",
            ".....####wwwwwwwwwwwwwww####.....",
            "...###wwwwwwwwwwwwwwwwwwwww###...",
            "..##wwwwwwwwwwwwwwwwwwwwwwwww##..",
            ".##wwwwwwwwwwwwwwwwwwwwwwwwwww##.",
            ".##wwwwwwwwwwwwwwwwwwwwwwwwwww##.",
            "##wwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
            "##wwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
            "##wwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
            "##wwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
            "##wwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
            "##wwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
            "##wwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
            "##wwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
            "##wwwwwwwwwwwwwwwwwwwwwwwwwwwww##",
            "##swwwwwwwwwwwwwwwwwwwwwwwwwwws##",
            "##sswwwwwwwwwwwwwwwwwwwwwwwwwss##",
            ".##sswwwwwwwwwwwwwwwwwwwwwwwss##.",
            ".##ssswwwwwwwwwwwwwwwwwwwwwsss##.",
            "..###sssssssssssssssssssssss###..",
            "....####sssssssssssssssss####....",
            ".......###################.......",
            "..........#############..........",
        ], palette)
        if wave {
            // Keep plump base smoothly grounded when hopping happily.
            p.stamp(13, 41, [
                ".##sswwwwwwwwwwwwwwwwwwwwwwwss##.",
                ".##ssswwwwwwwwwwwwwwwwwwwwwsss##.",
                "..###sssssssssssssssssssssss###..",
                "....####sssssssssssssssss####....",
                ".......###################.......",
                "..........#############..........",
            ], palette)
        }

        // Draw Mochi's face smoothly over the upper body.
        face(p, x: 12, y: y, closed: pose == .typing && f == 13)

        if pose == .typing {
            // Clean pastel-lavender laptop on the right.
            p.round(21, 41, 49, 6, 1, ink)
            p.box(23, 42, 44, 2, 0xc7b6f7)
            p.box(23, 44, 44, 1, 0x8d78bf)
            for i in 0..<5 { p.box(25 + i * 4, 40, 3, 1, ink) }

            // Cute alternating stubby tapping paws.
            paw(22, 32 + (f / 2 % 2) * 3)
            paw(34, 35 - (f / 2 % 2) * 3)

            // Slanted laptop lid with a tiny cute paw-print emblem.
            for j in 0..<22 {
                let lx = 50 - j / 4
                p.box(lx, j + 22, 24, 1, ink)
                if (2...19).contains(j) {
                    p.box(lx + 2, j + 22, 20, 1, 0x8d78bf)
                    p.box(lx + 3, j + 22, 19, 1, 0xc7b6f7)
                    p.box(lx + 3, j + 22, j == 2 ? 19 : 1, 1, 0xf3e8ff)
                }
            }
            p.stamp(55, 29, [
                "..ww.ww..",
                "..ww.ww..",
                "w.......w",
                "w..www..w",
                "..wwwww..",
                ".wwwwwww.",
                ".www.www.",
            ], palette)
            // Tiny joyful typing sparkles above the laptop.
            if f % 4 < 2 {
                p.box(58, 13 - f % 2, 2, 4, cream)
                p.box(65, 17 - f % 2, 3, 2, cream)
            }
        } else if pose == .calling {
            // Cute simple coral ribbon + tiny round gold bell.
            p.stamp(19, y + 26, [
                ".##################.",
                "##cccccccccccccccc##",
                "##cccccccccccccccc##",
                ".##################.",
            ], palette)
            p.stamp(26, y + 28, [
                ".#####.",
                "##woo##",
                "#ooooo#",
                "##ooo##",
                ".#####.",
            ], palette)

            // Resting left paw.
            paw(18, 39)

            // Soft rounded beckoning right paw with cute pink toe beans!
            let h = wave ? 23 : 29
            p.round(41, h, 11, 45 - h, 3, ink)
            p.round(43, h + 2, 7, 41 - h, 2, cream)
            p.stamp(43, h + 4, [
                ".p.p.p.",
                ".......",
                "..ppp..",
                ".ppppp.",
            ], palette)

            // Soft round coral exclamation speech bubble.
            p.stamp(54, y + 1, [
                "....#########....",
                "..###aaaaaaa###..",
                ".##aaaaaaaaaaa##.",
                ".##aaaawwwaaaa##.",
                "##aaaaawwwaaaaa##",
                "##aaaaawwwaaaaa##",
                "##aaaaawwwaaaaa##",
                "##aaaaawwwaaaaa##",
                "##aaaaawwwaaaaa##",
                "##aaaaawwwaaaaa##",
                "##aaaaaaaaaaaaa##",
                "##aaaaawwwaaaaa##",
                "##aaaaawwwaaaaa##",
                ".##aaaaaaaaaaa##.",
                ".##aaaaaaaaaaa##.",
                ".##aa#########...",
                "##aa##...........",
                "####.............",
            ], palette)
        }
        return p.image
    }
}
