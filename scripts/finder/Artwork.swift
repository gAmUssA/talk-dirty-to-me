// Render or verify a two-resolution Finder background. Emit JSON on success and fail on invalid art.
import AppKit

struct InstallerArtwork {
    static let size = NSSize(width: 768, height: 512)
    static let canvas = NSRect(origin: .zero, size: size)
    static let ink = NSColor(srgbRed: 0.12, green: 0.09, blue: 0.09, alpha: 1)
    static let vermilion = NSColor(srgbRed: 0.81, green: 0.11, blue: 0.04, alpha: 1)

    static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data("\(message)\n".utf8))
        exit(1)
    }

    static func label(_ text: String, at top: CGFloat, font: NSFont, color: NSColor, tracking: CGFloat) {
        let string = NSAttributedString(
            string: text,
            attributes: [.font: font, .foregroundColor: color, .kern: tracking]
        )
        let bounds = string.size()
        guard bounds.width < size.width - 100 else { fail("Installer text exceeds the available space.") }
        string.draw(at: NSPoint(x: round((size.width - bounds.width) / 2), y: size.height - top - bounds.height))
    }

    static func drawArrow() {
        let center = NSPoint(x: size.width / 2, y: size.height - 245)
        let path = NSBezierPath()
        path.lineWidth = 5
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        for (index, amplitude) in [3.0, 10, 18, 7, 12, 4].enumerated() {
            let offset = center.x - 62 + CGFloat(index) * 10
            path.move(to: NSPoint(x: offset, y: center.y - amplitude))
            path.line(to: NSPoint(x: offset, y: center.y + amplitude))
        }
        path.move(to: NSPoint(x: center.x - 2, y: center.y))
        path.line(to: NSPoint(x: center.x + 61, y: center.y))
        path.move(to: NSPoint(x: center.x + 46, y: center.y + 15))
        path.line(to: NSPoint(x: center.x + 61, y: center.y))
        path.line(to: NSPoint(x: center.x + 46, y: center.y - 15))
        vermilion.setStroke()
        path.stroke()
    }

    static func draw(_ wave: NSImage, scale: Int) -> NSBitmapImageRep {
        guard
            let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale, pixelsHigh: Int(size.height) * scale,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
            ),
            let context = NSGraphicsContext(bitmapImageRep: rep),
            let italic = NSFont(name: "Georgia-Italic", size: 22)
        else { fail("Cannot prepare the installer canvas or fonts.") }

        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = context
        context.cgContext.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
        context.imageInterpolation = .high
        wave.draw(in: canvas)
        label("Talk Dirty to Me", at: 35, font: .systemFont(ofSize: 48, weight: .heavy), color: ink, tracking: 0)
        label(
            "Drag the app to Applications.", at: 103, font: .systemFont(ofSize: 21, weight: .medium),
            color: ink, tracking: -0.25
        )
        label("Перетащите приложение в «Программы».", at: 131, font: italic, color: vermilion, tracking: 0)
        drawArrow()
        rep.size = size
        return rep
    }

    static func render(_ output: URL) throws {
        guard let image = NSImage(contentsOfFile: "Resources/Installer/Wave.png"),
            let source = image.representations.first, source.pixelsWide == 1536, source.pixelsHigh == 1024
        else { fail("Restore the 1536 by 1024 installer wave artwork.") }
        let images = [1, 2].map { draw(image, scale: $0) }
        guard let data = NSBitmapImageRep.tiffRepresentationOfImageReps(in: images, using: .lzw, factor: 1)
        else { fail("Cannot write the multi-resolution installer TIFF.") }
        try data.write(to: output, options: .atomic)
    }

    static func verify(_ output: URL) throws {
        let images = NSBitmapImageRep.imageReps(with: try Data(contentsOf: output))
        guard images.map(\.pixelsWide) == [768, 1536], images.map(\.pixelsHigh) == [512, 1024],
            images.allSatisfy({ $0.size == size })
        else { fail("The installer needs both resolutions at 768 by 512 points.") }
    }

    static func run(_ arguments: [String]) throws {
        guard arguments.count == 3, ["render", "verify"].contains(arguments[1])
        else { fail("Expected render OUTPUT or verify INPUT.") }
        let url = URL(fileURLWithPath: arguments[2])
        if arguments[1] == "render" { try render(url) }
        try verify(url)
        print(#"{"width":768,"height":512,"scales":[1,2]}"#)
    }
}

do {
    try InstallerArtwork.run(CommandLine.arguments)
} catch {
    InstallerArtwork.fail("Cannot prepare installer background. \(error.localizedDescription)")
}
