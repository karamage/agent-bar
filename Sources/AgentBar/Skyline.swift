import AppKit

/// A little rooftop at golden hour. Layout uses integer coordinates so the same
/// buildings can fill a 2x popover or extend to the edges of the website.
enum Skyline {
    struct Dice {
        var seed: UInt32 = 319
        mutating func roll(_ n: Int) -> Int {
            seed = seed &* 1664525 &+ 1013904223
            return Int(seed >> 8) % n
        }
    }

    static func draw(w: Int, h: Int, night: Bool, compact: Bool) -> CGImage {
        let p = Pixels(w, h)
        var dice = Dice()
        let ground = h - (compact ? 6 : 17)
        let ink: UInt32 = night ? 0x251f42 : 0x392944
        let far: UInt32 = night ? 0x76639d : 0xfcad87
        let mid: UInt32 = night ? 0x514e89 : 0xdf8380
        let near: UInt32 = night ? 0x383466 : 0xad5a71
        let lit: UInt32 = night ? 0xffce93 : 0xffdf9b
        let trim: UInt32 = night ? 0xa987c9 : 0xffaf72
        let sun: UInt32 = night ? 0xfff5ce : 0xfff6c5
        let scale = compact ? 1 : 2
        let sx = compact ? w * 58 / 100 : w * 78 / 100
        let sy = ground - (compact ? 23 : 42)
        let radius = compact ? 9 : 16
        for j in -radius...radius {
            let a = Int(sqrt(Double(radius * radius - j * j)).rounded())
            p.box(sx - a, sy + j, a * 2 + 1, 1, sun)
        }
        if compact {
            for (x, y) in [(99, 32), (107, 18), (194, 11), (82, 38)] {
                p.round(x, y, 25, 3, 1, sun)
                p.round(x + 4, y - 2, 11, 4, 1, sun)
                p.round(x + 8, y - 4, 8, 4, 1, sun)
                p.box(x - 5, y + 4, 8, 1, sun)
            }
        }
        for layer in 0..<3 {
            let wall = [far, mid, near][layer]
            var x = -3
            while x < w {
                let bw = 5 + dice.roll(7 + layer * 3) * scale
                let rise = compact ? 0 : Int(pow(abs(2 * Double(x) / Double(w) - 1), 1.8) * 26)
                let y = ground - (10 - layer * 3 + dice.roll(7)) * scale - rise
                p.box(x, y, bw, ground - y, wall)
                p.box(x + 2, y - 2, bw / 2, 3, wall)
                if dice.roll(3) == 1 { p.box(x + 3, y - 6, 1, 6, wall) }
                if layer > 0 {
                    p.box(x + bw - 2, y, 2, ground - y, layer == 1 ? far : mid)
                    for row in stride(from: y + 2, to: ground, by: 4) {
                        for col in stride(from: x + 2, to: x + bw - 3, by: 4) {
                            if dice.roll(4) > 0 { p.box(col, row, 2, 2, dice.roll(4) == 1 ? lit : far) }
                        }
                    }
                }
                x += bw + dice.roll(3)
            }
            if layer == 0 && !compact { tower(p, x: w / 4, floor: ground, color: near, light: lit) }
        }

        // Power lines curve between telephone poles.
        if !compact {
            for (x, side) in [(63, -1), (w - 53, 1)] {
                let top = side == -1 ? 24 : 40
                for j in 0..<3 {
                    for dx in -70...116 {
                        let u = Double(dx) / 115
                        let dy = dx < 0 ? (dx / 3 + dx * dx / 240)
                            : Int(u * (64 + Double(j * 2)) + u * (1 - u) * 66)
                        p.box(x - side * dx, top + 4 + dy + 5 * j, 1, 2, near)
                    }
                }
                if side == -1 {
                    // A pair of sparrows on the outermost wire.
                    for dx in [-32, -21] {
                        let y = top + 4 + dx / 3 + dx * dx / 240
                        p.stamp(x + dx, y - 6, ["...##.", "..####", "..###.", ".####.", "####..", "..#..."], ["#": ink])
                    }
                }
                p.box(x - 1, top, 4, ground - top, ink)
                p.box(x, top, 1, ground - top, near)
                for y in [top + 3, top + 13] {
                    p.box(x - 9, y, 20, 2, ink)
                    for dx in [-8, -4, 6, 9] { p.box(x + dx, y - 3, 1, 3, ink) }
                }
                p.box(x - 6, top + 18, 5, 9, ink)
                p.box(x + 3, top + 21, 3, 6, ink)
            }
            for x in stride(from: 0, through: w, by: 21) {
                p.box(x, ground - 12, 2, 12, ink)
            }
            p.box(0, ground - 12, w, 2, ink)
            p.box(0, ground - 13, w, 1, trim)
            // Leafy silhouettes, with sunlit tips.
            for i in 0..<w {
                let edge = min(i, w - i)
                let height = max(0, 29 - edge / 4 + dice.roll(6))
                if height == 0 { continue }
                p.round(i - 2, ground - height, 6, height + 3, 2, ink)
                if dice.roll(3) == 0 {
                    p.box(i, ground - height, 3, 2, near)
                    p.box(i + 2, ground - height - 2, 2, 2, trim)
                }
            }
        }
        p.box(0, ground, w, h - ground, ink)
        p.box(0, ground, w, 1, lit)
        p.box(0, ground + 1, w, compact ? 2 : 5, near)
        for x in stride(from: -12, to: w, by: 31) {
            p.box(x, ground + 1, 1, 5, ink)
            p.box(x + 1, ground + 1, 12, 1, trim)
            p.box(x + 8, ground + 3, 10, 1, mid)
            if !compact {
                p.box(x + 4, ground + 8, 28, 1, near)
                p.box(x + 3, ground + 9, 1, 5, near)
            }
        }
        return p.image
    }

    private static func tower(_ p: Pixels, x: Int, floor: Int, color: UInt32, light: UInt32) {
        let y = floor - 74
        p.box(x, y, 1, 32, color)
        p.box(x - 1, y + 10, 3, 24, color)
        for i in [12, 18, 24] { p.box(x - 1, y + i, 3, 3, light) }
        for j in 0..<44 {
            let offset = 1 + j * j / 125
            for s in [-1, 1] { p.box(x + s * offset - 1, y + 30 + j, 3, 1, color) }
            if j % 6 == 0 { p.box(x - offset, y + 30 + j, offset * 2, 2, color) }
        }
        for i in [28, 43] {
            let r = i == 28 ? 4 : 7
            p.box(x - r, y + i, 2 * r + 1, 6, color)
            p.box(x - r, y + i + 2, 2 * r + 1, 2, light)
        }
    }
}
