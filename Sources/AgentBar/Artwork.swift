import AgentBarCore
import AppKit

/// Export the same pixels the app displays, including one horizontal strip per animation.
enum Artwork {
    static func export(to directory: URL) throws {
        func write(_ image: CGImage, _ name: String) throws {
            let rep = NSBitmapImageRep(cgImage: image)
            try rep.representation(using: .png, properties: [:])!.write(to: directory.appendingPathComponent(name + ".png"))
        }
        for pose in CatPose.allCases {
            for mini in [false, true] {
                let w = mini ? 28 : 76, h = mini ? 18 : 48
                let c = CGContext(data: nil, width: w * pose.frames, height: h, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                for i in 0..<pose.frames {
                    let image = mini ? CatArt.menu(pose, frame: i) : CatArt.portrait(pose, frame: i)
                    c.draw(image, in: CGRect(x: w * i, y: 0, width: w, height: h))
                }
                try write(c.makeImage()!, (mini ? "mini-" : "") + pose.rawValue)
            }
        }
        try write(Wordmark.draw(CatArt.ink), "nekobar")
        try write(Skyline.draw(w: 480, h: 126, night: false, compact: false), "city")
        let face = Pixels(40, 30)
        CatArt.face(face, x: 2, y: 1)
        try write(face.image, "mochi")
    }
}
