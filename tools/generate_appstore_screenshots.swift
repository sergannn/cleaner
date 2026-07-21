import AppKit

struct Shot {
    let fileName: String
    let headline: String
    let subhead: String
    let title: String
    let rows: [(String, String, String)]
    let footer: String
}

let outputDirectory = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "screenshots/appstore/en-US/APP_IPHONE_67")
try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

let width = 1290
let height = 2796

let shots = [
    Shot(
        fileName: "01-clean-library.png",
        headline: "Clean your camera roll",
        subhead: "Find clutter without subscriptions or hidden paywalls.",
        title: "Photo Cleaner",
        rows: [
            ("Similar Photos", "Review groups and keep the best shot", "128"),
            ("Screenshots", "Clear old receipts, chats, and saves", "342"),
            ("Large Videos", "Spot videos taking the most space", "18")
        ],
        footer: "Local scan. Nothing uploaded."
    ),
    Shot(
        fileName: "02-similar-photos.png",
        headline: "Review similar photos",
        subhead: "Compare nearby shots and delete only what you choose.",
        title: "Similar Photos",
        rows: [
            ("6 similar photos", "Best photo kept automatically", "5 selected"),
            ("4 similar photos", "Tap any photo to change selection", "3 selected"),
            ("3 similar photos", "Simple cleanup, no swipe game", "2 selected")
        ],
        footer: "You stay in control before anything is deleted."
    ),
    Shot(
        fileName: "03-free-up-space.png",
        headline: "Free up space fast",
        subhead: "Screenshots and large videos are easy to review.",
        title: "Ready to Delete",
        rows: [
            ("Selected items", "Similar photos, screenshots, videos", "86"),
            ("Estimated cleanup", "Large files are shown first", "2.4 GB"),
            ("Privacy", "Works on device with Photos access", "Local")
        ],
        footer: "Free clean is focused on one job: storage cleanup."
    )
]

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
    NSColor(calibratedRed: r / 255, green: g / 255, blue: b / 255, alpha: a)
}

let ink = color(18, 24, 38)
let muted = color(92, 103, 118)
let blue = color(0, 122, 255)
let teal = color(16, 185, 129)
let orange = color(245, 158, 11)
let paper = color(247, 249, 252)
let line = color(224, 230, 238)

func font(_ size: CGFloat, weight: NSFont.Weight = .regular) -> NSFont {
    NSFont.systemFont(ofSize: size, weight: weight)
}

func screenRect(_ rect: CGRect) -> CGRect {
    CGRect(x: rect.minX, y: CGFloat(height) - rect.minY - rect.height, width: rect.width, height: rect.height)
}

func drawText(_ text: String, rect: CGRect, size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor = ink, align: NSTextAlignment = .left) {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = align
    paragraph.lineSpacing = 8
    let attributes: [NSAttributedString.Key: Any] = [
        .font: font(size, weight: weight),
        .foregroundColor: color,
        .paragraphStyle: paragraph
    ]
    NSString(string: text).draw(in: screenRect(rect), withAttributes: attributes)
}

func roundedRect(_ rect: CGRect, radius: CGFloat, fill: NSColor, stroke: NSColor? = nil, lineWidth: CGFloat = 1) {
    let path = NSBezierPath(roundedRect: screenRect(rect), xRadius: radius, yRadius: radius)
    fill.setFill()
    path.fill()
    if let stroke {
        stroke.setStroke()
        path.lineWidth = lineWidth
        path.stroke()
    }
}

func drawPhoneFrame(in rect: CGRect, shot: Shot, accent: NSColor) {
    roundedRect(rect, radius: 70, fill: .white, stroke: color(205, 213, 224), lineWidth: 3)
    roundedRect(CGRect(x: rect.midX - 115, y: rect.minY + 34, width: 230, height: 36), radius: 18, fill: color(22, 26, 35))

    let content = rect.insetBy(dx: 52, dy: 90)
    drawText("9:41", rect: CGRect(x: content.minX, y: content.minY, width: 140, height: 42), size: 30, weight: .semibold)
    drawText("100%", rect: CGRect(x: content.maxX - 120, y: content.minY, width: 120, height: 42), size: 26, weight: .semibold, align: .right)

    drawText(shot.title, rect: CGRect(x: content.minX, y: content.minY + 95, width: content.width, height: 72), size: 46, weight: .bold)

    let scanRect = CGRect(x: content.minX, y: content.minY + 195, width: content.width, height: 160)
    roundedRect(scanRect, radius: 28, fill: color(239, 246, 255), stroke: color(198, 223, 255))
    drawText("Storage cleanup", rect: CGRect(x: scanRect.minX + 34, y: scanRect.minY + 28, width: scanRect.width - 68, height: 42), size: 26, weight: .semibold, color: blue)
    drawText("Scan similar photos, screenshots, and large videos.", rect: CGRect(x: scanRect.minX + 34, y: scanRect.minY + 76, width: scanRect.width - 68, height: 64), size: 28, color: muted)

    var y = scanRect.maxY + 34
    for (index, row) in shot.rows.enumerated() {
        let rowRect = CGRect(x: content.minX, y: y, width: content.width, height: 150)
        roundedRect(rowRect, radius: 24, fill: .white, stroke: line)
        let dotColor = [blue, teal, orange][index % 3]
        roundedRect(CGRect(x: rowRect.minX + 28, y: rowRect.minY + 42, width: 66, height: 66), radius: 18, fill: dotColor)
        drawText(row.0, rect: CGRect(x: rowRect.minX + 118, y: rowRect.minY + 28, width: rowRect.width - 260, height: 40), size: 30, weight: .semibold)
        drawText(row.1, rect: CGRect(x: rowRect.minX + 118, y: rowRect.minY + 76, width: rowRect.width - 260, height: 50), size: 24, color: muted)
        drawText(row.2, rect: CGRect(x: rowRect.maxX - 150, y: rowRect.minY + 54, width: 120, height: 46), size: 28, weight: .bold, color: dotColor, align: .right)
        y += 176
    }

    let deleteRect = CGRect(x: content.minX, y: content.maxY - 170, width: content.width, height: 86)
    roundedRect(deleteRect, radius: 24, fill: accent)
    drawText("Delete Selected", rect: deleteRect.insetBy(dx: 32, dy: 22), size: 30, weight: .semibold, color: .white, align: .center)
}

for (index, shot) in shots.enumerated() {
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: width,
        pixelsHigh: height,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    bitmap.size = NSSize(width: width, height: height)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let fullRect = CGRect(x: 0, y: 0, width: width, height: height)
    paper.setFill()
    fullRect.fill()

    let topBand = CGRect(x: 0, y: 0, width: width, height: 840)
    roundedRect(topBand.insetBy(dx: -50, dy: -90), radius: 0, fill: color(232, 244, 255))
    roundedRect(CGRect(x: 92, y: 118, width: 130, height: 130), radius: 32, fill: blue)
    drawText("FC", rect: CGRect(x: 92, y: 146, width: 130, height: 76), size: 48, weight: .bold, color: .white, align: .center)
    drawText(shot.headline, rect: CGRect(x: 92, y: 295, width: 1106, height: 190), size: 76, weight: .bold)
    drawText(shot.subhead, rect: CGRect(x: 92, y: 495, width: 1030, height: 112), size: 38, color: muted)

    let phoneRect = CGRect(x: 185, y: 720, width: 920, height: 1760)
    drawPhoneFrame(in: phoneRect, shot: shot, accent: index == 1 ? teal : blue)

    drawText(shot.footer, rect: CGRect(x: 92, y: 2550, width: 1106, height: 70), size: 34, weight: .semibold, color: muted, align: .center)

    NSGraphicsContext.restoreGraphicsState()

    guard let png = bitmap.representation(using: .png, properties: [:]) else {
        fatalError("Failed to encode \(shot.fileName)")
    }
    try png.write(to: outputDirectory.appendingPathComponent(shot.fileName))
}

print("Generated \(shots.count) screenshots in \(outputDirectory.path)")
