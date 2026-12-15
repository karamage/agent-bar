import AppKit

/// Top-left origin, straight-edged blocks, sRGB. Also used to draw the site assets.
final class Pixels {
    let width: Int
    let height: Int
    private var data: [UInt32]

    init(_ width: Int, _ height: Int) {
        self.width = width
        self.height = height
        data = Array(repeating: 0, count: width * height)
    }

    func box(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ rgb: UInt32) {
        let x0 = max(0, x), x1 = min(width, x + w)
        let y0 = max(0, y), y1 = min(height, y + h)
        guard x1 > x0, y1 > y0 else { return }
        let pixel = (rgb << 8 | 255).bigEndian
        for row in y0..<y1 {
            for col in x0..<x1 { data[row * width + col] = pixel }
        }
    }

    func round(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ cut: Int, _ rgb: UInt32) {
        for i in 0..<h {
            let d = max(0, cut - min(i, h - 1 - i))
            box(x + d, y + i, w - 2 * d, 1, rgb)
        }
    }

    func stamp(_ x: Int, _ y: Int, _ rows: [String], _ palette: [Character: UInt32]) {
        for (dy, row) in rows.enumerated() {
            for (dx, ch) in row.enumerated() {
                if let color = palette[ch] { box(x + dx, y + dy, 1, 1, color) }
            }
        }
    }

    var image: CGImage {
        let buffer = data.withUnsafeBytes { Data($0) }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: CGDataProvider(data: buffer as CFData)!, decode: nil,
                       shouldInterpolate: false, intent: .defaultIntent)!
    }
}
