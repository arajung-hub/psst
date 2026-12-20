import AppKit
import ApplicationServices
import QuartzCore

func L(_ key: String) -> String { NSLocalizedString(key, comment: "") }

struct DeviceState: Equatable {
    let microphoneOn: Bool
    let cameraOn: Bool
    let meetingActive: Bool

    static let quiet = DeviceState(
        microphoneOn: false,
        cameraOn: false,
        meetingActive: true
    )
}

enum IndicatorKind: String, CaseIterable, Hashable {
    case quiet
    case microphone
    case camera
    case live
    case permissionNeeded

    init(state: DeviceState) {
        if state.microphoneOn && state.cameraOn {
            self = .live
        } else if state.microphoneOn {
            self = .microphone
        } else if state.cameraOn {
            self = .camera
        } else {
            self = .quiet
        }
    }

    var filename: String {
        switch self {
        case .quiet: return "quiet"
        case .microphone: return "microphone-on"
        case .camera: return "camera-on"
        case .live: return "live"
        case .permissionNeeded: return "permission-needed"
        }
    }

    var isUrgent: Bool {
        self == .microphone || self == .camera || self == .live
    }
}

enum MonitorObservation: Equatable {
    case noMeeting
    case permissionNeeded
    case state(DeviceState)
}

enum ZoomDevice: Equatable {
    case microphone
    case camera
}

enum VisualStyle: String, Equatable {
    case basic
    case animal

    var displayName: String {
        switch self {
        case .basic: return L("기본형")
        case .animal: return L("동물형")
        }
    }

    var panelSize: NSSize {
        switch self {
        case .basic: return NSSize(width: basicCapsuleWidth(), height: 50)
        case .animal: return NSSize(width: 132, height: 88)
        }
    }
}

enum BasicVariant: String, CaseIterable {
    case capsule
    case dualTiles = "dual-tiles"
    case iconBar = "icon-bar"
    case statusRing = "status-ring"

    var displayName: String {
        switch self {
        case .capsule: return L("상태 캡슐")
        case .dualTiles: return L("듀얼 타일")
        case .iconBar: return L("아이콘 바")
        case .statusRing: return L("상태 링")
        }
    }

    var detail: String {
        switch self {
        case .capsule: return L("상태를 문구로 또렷하게")
        case .dualTiles: return L("마이크와 카메라를 따로")
        case .iconBar: return L("작은 공간에 아이콘만")
        case .statusRing: return L("둥근 링으로 가볍게")
        }
    }

    var panelSize: NSSize {
        switch self {
        case .capsule: return NSSize(width: basicCapsuleWidth(), height: 50)
        case .dualTiles: return NSSize(width: 162, height: 66)
        case .iconBar: return NSSize(width: 90, height: 46)
        case .statusRing: return NSSize(width: 86, height: 86)
        }
    }
}

extension IndicatorKind {
    var microphoneOn: Bool { self == .microphone || self == .live }
    var cameraOn: Bool { self == .camera || self == .live }

    var displayName: String {
        switch self {
        case .quiet: return L("모두 꺼짐")
        case .microphone: return L("마이크만 켜짐")
        case .camera: return L("카메라만 켜짐")
        case .live: return L("둘 다 켜짐")
        case .permissionNeeded: return L("접근성 권한 필요")
        }
    }
}

struct CharacterProfile: Hashable {
    let id: String
    let displayName: String
    let assetName: String
    let scale: CGFloat

    static let all: [CharacterProfile] = [
        CharacterProfile(id: "capybara", displayName: L("카피바라"), assetName: "capybara", scale: 0.96),
        CharacterProfile(id: "hamster", displayName: L("햄스터"), assetName: "hamster", scale: 0.96),
        CharacterProfile(id: "maltese", displayName: L("말티즈"), assetName: "maltese", scale: 1.04),
        CharacterProfile(id: "teal-dragon", displayName: L("청록 용공룡"), assetName: "teal-dragon", scale: 1.01),
        CharacterProfile(id: "siamese-cat", displayName: L("샴고양이"), assetName: "siamese-cat", scale: 1.00),
        CharacterProfile(id: "fox", displayName: L("여우"), assetName: "fox", scale: 0.98),
        CharacterProfile(id: "lop-rabbit", displayName: L("롭이어 토끼"), assetName: "lop-rabbit", scale: 1.02),
        CharacterProfile(id: "duck", displayName: L("오리"), assetName: "duck", scale: 1.03),
        CharacterProfile(id: "axolotl", displayName: L("아홀로틀"), assetName: "axolotl", scale: 0.97),
        CharacterProfile(id: "penguin", displayName: L("펭귄"), assetName: "penguin", scale: 1.02),
        CharacterProfile(id: "turtle", displayName: L("거북이"), assetName: "turtle", scale: 0.96),
        CharacterProfile(id: "seal", displayName: L("물범"), assetName: "seal", scale: 0.97),
    ]

    static var defaultCharacter: CharacterProfile { all[0] }

    static func character(withID id: String?) -> CharacterProfile? {
        guard let id else { return nil }
        return all.first { $0.id == id }
    }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        let red = CGFloat((hex >> 16) & 0xff) / 255
        let green = CGFloat((hex >> 8) & 0xff) / 255
        let blue = CGFloat(hex & 0xff) / 255
        self.init(red: red, green: green, blue: blue, alpha: alpha)
    }
}

private func loadCharacterImage(
    _ character: CharacterProfile,
    useActiveExpression: Bool = false
) -> NSImage? {
    let subdirectory = useActiveExpression ? "CharactersActive" : "Characters"
    guard let url = Bundle.main.url(
        forResource: character.assetName,
        withExtension: "png",
        subdirectory: subdirectory
    ) else {
        if useActiveExpression {
            return loadCharacterImage(character)
        }
        return nil
    }
    return NSImage(contentsOf: url)
}

private var trimmedCharacterCache: [String: CGImage] = [:]

/// Menu bar icons are tiny, so the transparent margin around each drawing is cut away first.
private func trimmedCharacterImage(
    _ character: CharacterProfile,
    useActiveExpression: Bool
) -> CGImage? {
    let key = "\(character.assetName)-\(useActiveExpression)"
    if let cached = trimmedCharacterCache[key] { return cached }
    guard let image = loadCharacterImage(character, useActiveExpression: useActiveExpression),
          let source = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
    let width = source.width
    let height = source.height
    guard let context = CGContext(
        data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return source }
    context.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))
    guard let data = context.data else { return source }
    let pixels = data.bindMemory(to: UInt8.self, capacity: width * height * 4)
    var minX = width, minY = height, maxX = -1, maxY = -1
    for y in 0..<height {
        for x in 0..<width where pixels[(y * width + x) * 4 + 3] > 40 {
            if x < minX { minX = x }
            if x > maxX { maxX = x }
            if y < minY { minY = y }
            if y > maxY { maxY = y }
        }
    }
    guard maxX >= minX, maxY >= minY,
          let cropped = context.makeImage()?.cropping(
              to: CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
          ) else { return source }
    trimmedCharacterCache[key] = cropped
    return cropped
}

private func aspectFit(imageSize: NSSize, in rect: NSRect) -> NSRect {
    guard imageSize.width > 0, imageSize.height > 0 else { return rect }
    let scale = min(rect.width / imageSize.width, rect.height / imageSize.height)
    let size = NSSize(width: imageSize.width * scale, height: imageSize.height * scale)
    return NSRect(
        x: rect.midX - size.width / 2,
        y: rect.midY - size.height / 2,
        width: size.width,
        height: size.height
    )
}

final class IndicatorView: NSView {
    private(set) var kind: IndicatorKind = .quiet
    private(set) var character: CharacterProfile
    private var animationTimer: Timer?
    private var animationStart = Date()
    private var cachedImages: [String: NSImage] = [:]

    override var isFlipped: Bool { true }

    init(frame frameRect: NSRect, character: CharacterProfile) {
        self.character = character
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.masksToBounds = false
        startAnimation()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        animationTimer?.invalidate()
    }

    func apply(_ nextKind: IndicatorKind, character nextCharacter: CharacterProfile? = nil) {
        kind = nextKind
        if let nextCharacter {
            character = nextCharacter
        }
        animationStart = Date()
        needsDisplay = true
    }

    private func image(for profile: CharacterProfile, kind: IndicatorKind) -> NSImage? {
        let useActiveExpression = kind == .microphone || kind == .camera || kind == .live
        let cacheKey = "\(profile.id)-\(useActiveExpression ? "active" : "resting")"
        if let cached = cachedImages[cacheKey] {
            return cached
        }
        guard let loaded = loadCharacterImage(
            profile,
            useActiveExpression: useActiveExpression
        ) else { return nil }
        cachedImages[cacheKey] = loaded
        return loaded
    }

    private func startAnimation() {
        animationTimer?.invalidate()
        animationTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            self?.needsDisplay = true
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard let image = image(for: character, kind: kind) else { return }

        let time = Date().timeIntervalSince(animationStart)
        let motion = animationValues(at: time)
        var target = aspectFit(imageSize: image.size, in: bounds.insetBy(dx: 1.5, dy: 1.5))
        let scaledWidth = target.width * character.scale
        let scaledHeight = target.height * character.scale
        target = NSRect(
            x: target.midX - scaledWidth / 2 + motion.offsetX,
            y: target.midY - scaledHeight / 2 + motion.offsetY,
            width: scaledWidth,
            height: scaledHeight
        )

        guard let context = NSGraphicsContext.current else { return }
        context.saveGraphicsState()
        context.imageInterpolation = .high

        let transform = NSAffineTransform()
        transform.translateX(by: bounds.midX, yBy: bounds.midY)
        transform.rotate(byDegrees: motion.rotation)
        transform.scale(by: motion.scale)
        transform.translateX(by: -bounds.midX, yBy: -bounds.midY)
        transform.concat()

        context.cgContext.setShadow(
            offset: CGSize(width: 0, height: -1),
            blur: 5,
            color: NSColor.black.withAlphaComponent(0.12).cgColor
        )
        image.draw(
            in: target,
            from: .zero,
            operation: .sourceOver,
            fraction: 1,
            respectFlipped: true,
            hints: [.interpolation: NSImageInterpolation.high]
        )
        context.restoreGraphicsState()

        if kind == .camera || kind == .live {
            drawCameraSignal(at: time)
        }
        if kind == .microphone || kind == .live {
            drawMicrophoneSignal(at: time)
        }
        if kind == .permissionNeeded {
            drawPermissionBadge()
        }
    }

    private func animationValues(at time: TimeInterval) -> (
        offsetX: CGFloat,
        offsetY: CGFloat,
        rotation: CGFloat,
        scale: CGFloat
    ) {
        // 15% quicker than 0.5.3, as asked on 12/20.
        let t = CGFloat(time) * 1.15
        switch kind {
        case .quiet:
            return (
                sin(t * 0.72 + 0.7) * 0.7,
                sin(t * 1.18) * 1.8,
                sin(t * 0.72) * 0.55,
                1 + sin(t * 1.18 + 0.45) * 0.007
            )
        case .microphone:
            return (
                sin(t * 0.9 + 0.8) * 0.7,
                sin(t * 1.42) * 1.7,
                sin(t * 0.95) * 0.75,
                1 + sin(t * 1.42 + 0.4) * 0.009
            )
        case .camera:
            return (
                sin(t * 0.75 + 1.1) * 0.7,
                sin(t * 1.15) * 1.7,
                sin(t * 0.7) * 0.48,
                1 + sin(t * 1.15 + 0.3) * 0.007
            )
        case .live:
            return (
                sin(t * 1.05 + 0.9) * 0.8,
                sin(t * 1.6) * 1.9,
                sin(t * 1.0) * 0.85,
                1 + sin(t * 1.6 + 0.5) * 0.010
            )
        case .permissionNeeded:
            return (0, 0, 0, 1)
        }
    }

    private func drawCameraSignal(at time: TimeInterval) {
        let pulse = 0.88 + CGFloat((sin(time * 2.8) + 1) / 2) * 0.12
        let diameter: CGFloat = 8.2 * pulse
        let dotRect = NSRect(
            x: bounds.maxX - 30 - diameter / 2,
            y: 7 - diameter / 2 + 4.1,
            width: diameter,
            height: diameter
        )

        guard let context = NSGraphicsContext.current else { return }
        context.saveGraphicsState()
        context.cgContext.setShadow(
            offset: .zero,
            blur: 6,
            color: NSColor(hex: 0xf04444, alpha: 0.75).cgColor
        )
        NSColor(hex: 0xf04444).setFill()
        NSBezierPath(ovalIn: dotRect).fill()
        context.restoreGraphicsState()
    }

    private func drawMicrophoneSignal(at time: TimeInterval) {
        let center = NSPoint(x: bounds.maxX - 18, y: bounds.midY + 1)
        let alpha = 0.78 + CGFloat((sin(time * 3.0) + 1) / 2) * 0.22
        NSColor(hex: 0xff6f61, alpha: alpha).setStroke()

        for index in 0..<3 {
            let radius = CGFloat(5 + index * 5)
            let path = NSBezierPath()
            path.lineWidth = index == 0 ? 2.6 : 2.1
            path.lineCapStyle = .round
            path.appendArc(
                withCenter: center,
                radius: radius,
                startAngle: 300,
                endAngle: 60,
                clockwise: false
            )
            path.stroke()
        }
    }

    private func drawPermissionBadge() {
        let badgeRect = NSRect(x: bounds.maxX - 31, y: 5, width: 25, height: 25)
        NSColor(hex: 0xe5992b).setFill()
        NSBezierPath(ovalIn: badgeRect).fill()

        let stemWidth: CGFloat = 2.5
        let stemHeight: CGFloat = 8.2
        let gap: CGFloat = 1.6
        let dotSize: CGFloat = 3
        let totalHeight = stemHeight + gap + dotSize
        let top = badgeRect.midY - totalHeight / 2

        NSColor.white.setFill()
        let stemRect = NSRect(
            x: badgeRect.midX - stemWidth / 2,
            y: top,
            width: stemWidth,
            height: stemHeight
        )
        NSBezierPath(
            roundedRect: stemRect,
            xRadius: stemWidth / 2,
            yRadius: stemWidth / 2
        ).fill()

        let dotRect = NSRect(
            x: badgeRect.midX - dotSize / 2,
            y: top + stemHeight + gap,
            width: dotSize,
            height: dotSize
        )
        NSBezierPath(ovalIn: dotRect).fill()
    }
}

private func basicBackgroundColor(for kind: IndicatorKind) -> NSColor {
    switch kind {
    case .quiet:
        return NSColor(hex: 0x242630, alpha: 0.94)
    case .microphone:
        return NSColor(hex: 0xf04452, alpha: 0.94)
    case .camera:
        return NSColor(hex: 0x6956e8, alpha: 0.94)
    case .live:
        return NSColor(hex: 0xe51f3b, alpha: 0.94)
    case .permissionNeeded:
        return NSColor(hex: 0xd99028, alpha: 0.94)
    }
}

private func drawGlassSurface(
    in rect: NSRect,
    radius: CGFloat,
    tint: NSColor,
    glow: NSColor? = nil,
    pulse: CGFloat = 0
) {
    guard let context = NSGraphicsContext.current else { return }
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)

    context.saveGraphicsState()
    context.cgContext.setShadow(
        offset: CGSize(width: 0, height: -2),
        blur: 8,
        color: NSColor.black
            .withAlphaComponent(glow == nil ? 0.14 : 0.11 + pulse * 0.015)
            .cgColor
    )
    tint.setFill()
    path.fill()
    context.cgContext.setShadow(offset: .zero, blur: 0)

    NSGradient(colorsAndLocations:
        (NSColor.white.withAlphaComponent(0.055), 0.0),
        (NSColor.white.withAlphaComponent(0.012), 0.42),
        (NSColor.white.withAlphaComponent(0.0), 1.0)
    )?.draw(in: path, angle: -90)

    let highlightRect = NSRect(
        x: rect.minX + 8,
        y: rect.minY + 4,
        width: max(0, rect.width - 16),
        height: max(4, rect.height * 0.32)
    )
    let highlight = NSBezierPath(
        roundedRect: highlightRect,
        xRadius: min(radius, highlightRect.height / 2),
        yRadius: min(radius, highlightRect.height / 2)
    )
    NSColor.white.withAlphaComponent(0.01).setFill()
    highlight.fill()

    let border = NSBezierPath(
        roundedRect: rect.insetBy(dx: 0.6, dy: 0.6),
        xRadius: max(0, radius - 0.6),
        yRadius: max(0, radius - 0.6)
    )
    border.lineWidth = 1.2
    NSColor.white.withAlphaComponent(0.28).setStroke()
    border.stroke()

    let innerBorder = NSBezierPath(
        roundedRect: rect.insetBy(dx: 2.1, dy: 2.1),
        xRadius: max(0, radius - 2.1),
        yRadius: max(0, radius - 2.1)
    )
    innerBorder.lineWidth = 0.7
    NSColor.white.withAlphaComponent(0.05).setStroke()
    innerBorder.stroke()
    context.restoreGraphicsState()
}

private func drawBasicSymbol(
    named name: String,
    in rect: NSRect,
    pointSize: CGFloat,
    color: NSColor,
    contentScale: CGFloat = 1
) {
    let symbolName = name == "exclamationmark.triangle.fill" ? "exclamationmark.triangle" : name
    guard let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil) else { return }
    let configuration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .bold)
        .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
    let configured = image.withSymbolConfiguration(configuration) ?? image
    let imageSize = configured.size
    guard imageSize.width > 0, imageSize.height > 0 else { return }

    let scale = min(rect.width / imageSize.width, rect.height / imageSize.height)
    var target = NSRect(
        x: rect.midX - imageSize.width * scale * contentScale / 2,
        y: rect.midY - imageSize.height * scale * contentScale / 2,
        width: imageSize.width * scale * contentScale,
        height: imageSize.height * scale * contentScale
    )
    if name == "video.fill" || name == "video.slash.fill" {
        let height = target.height * 0.78
        target = NSRect(x: target.minX, y: rect.midY - height / 2, width: target.width, height: height)
    }
    configured.draw(in: target)
}

private func drawBasicText(
    _ text: String,
    at point: NSPoint,
    size: CGFloat,
    weight: NSFont.Weight,
    color: NSColor,
    letterSpacing: CGFloat = 0
) {
    let attributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: color,
        .kern: letterSpacing,
    ]
    NSAttributedString(string: text, attributes: attributes).draw(at: point)
}

private func drawBasicOffSymbol(named name: String, in rect: NSRect, background: NSColor) {
    let iconColor = NSColor.white.withAlphaComponent(0.55)
    drawBasicSymbol(
        named: name,
        in: rect,
        pointSize: 17,
        color: iconColor,
        contentScale: name == "video.fill" ? 0.9 : 1
    )

    let start = NSPoint(x: rect.minX + 4, y: rect.maxY - 3)
    let end = NSPoint(x: rect.maxX - 3, y: rect.minY + 4)

    let cutout = NSBezierPath()
    cutout.move(to: start)
    cutout.line(to: end)
    cutout.lineWidth = 3.3
    cutout.lineCapStyle = .round
    background.setStroke()
    cutout.stroke()

    let slash = NSBezierPath()
    slash.move(to: start)
    slash.line(to: end)
    slash.lineWidth = 1.5
    slash.lineCapStyle = .round
    iconColor.setStroke()
    slash.stroke()
}

/// The capsule is as wide as its longest state needs in the current language, and the
/// same width in every state so the window never jumps. It used to be a fixed 204pt,
/// which left a wide empty gap in "모두 꺼짐" (12/20 feedback: too long and awkward).
func basicCapsuleWidth() -> CGFloat {
    func width(_ text: String) -> CGFloat {
        NSAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .bold),
        ]).size().width
    }
    let quiet = 64 + 12 + width(L("모두 꺼짐")) + 12 + 8 + 14
    let deviceOn = [L("마이크 켜짐"), L("카메라 켜짐")].map { 45 + width($0) + 12 + 30 }.max() ?? 0
    let permission = 45 + width(L("권한 필요")) + 16
    let live: CGFloat = 143
    return ceil(max(quiet, deviceOn, permission, live)) + 6
}

private func drawBasicCapsule(kind: IndicatorKind, in bounds: NSRect, pulse: CGFloat) {
    let outerRect = bounds.insetBy(dx: 3, dy: 3)
    let radius = outerRect.height / 2
    let background = basicBackgroundColor(for: kind)

    if kind.isUrgent {
        let expansion = 2 + pulse * 3
        let glowRect = outerRect.insetBy(dx: -expansion, dy: -expansion)
        let glow = NSBezierPath(
            roundedRect: glowRect,
            xRadius: glowRect.height / 2,
            yRadius: glowRect.height / 2
        )
        let glowColor = kind == .camera ? NSColor(hex: 0x806cff) : NSColor(hex: 0xff314f)
        glowColor.withAlphaComponent(0.008 + pulse * 0.012).setFill()
        glow.fill()
    }

    let glassGlow: NSColor? = kind.isUrgent
        ? (kind == .camera ? NSColor(hex: 0x806cff) : NSColor(hex: 0xff314f))
        : nil
    drawGlassSurface(
        in: outerRect,
        radius: radius,
        tint: background,
        glow: glassGlow,
        pulse: pulse
    )

    func iconRect(_ x: CGFloat) -> NSRect {
        NSRect(x: x, y: outerRect.midY - 10, width: 21, height: 20)
    }

    switch kind {
    case .quiet:
        drawBasicOffSymbol(named: "mic.fill", in: iconRect(outerRect.minX + 14), background: background)
        drawBasicOffSymbol(named: "video.fill", in: iconRect(outerRect.minX + 43), background: background)
        // The green dot sits as far from the right edge as the mic icon sits from the left,
        // and the label is centered in the space between the camera icon and the dot.
        let dotX = outerRect.maxX - 14 - 8
        let quietLabel = L("모두 꺼짐")
        let labelWidth = NSAttributedString(string: quietLabel, attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .bold),
        ]).size().width
        let gapStart = outerRect.minX + 43 + 21
        let labelX = max(gapStart + 4, gapStart + (dotX - gapStart - labelWidth) / 2)
        drawBasicText(
            quietLabel,
            at: NSPoint(x: labelX, y: outerRect.midY - 9),
            size: 13,
            weight: .bold,
            color: NSColor.white.withAlphaComponent(0.78)
        )
        NSColor(hex: 0x63c99b).setFill()
        NSBezierPath(
            ovalIn: NSRect(x: dotX, y: outerRect.midY - 4, width: 8, height: 8)
        ).fill()

    case .microphone, .camera, .permissionNeeded:
        let symbol: String
        let label: String
        switch kind {
        case .microphone:
            symbol = "mic.fill"
            label = L("마이크 켜짐")
        case .camera:
            symbol = "video.fill"
            label = L("카메라 켜짐")
        default:
            symbol = "exclamationmark.triangle.fill"
            label = L("권한 필요")
        }
        drawBasicSymbol(
            named: symbol,
            in: iconRect(outerRect.minX + 14),
            pointSize: 17,
            color: .white,
            contentScale: symbol == "video.fill" ? 0.9 : 1
        )
        drawBasicText(
            label,
            at: NSPoint(x: outerRect.minX + 45, y: outerRect.midY - 9),
            size: 13,
            weight: .bold,
            color: .white
        )
        if kind != .permissionNeeded {
            drawBasicText(
                "ON",
                at: NSPoint(x: outerRect.maxX - 30, y: outerRect.midY - 7),
                size: 9,
                weight: .heavy,
                color: NSColor.white.withAlphaComponent(0.8),
                letterSpacing: 1.1
            )
        }

    case .live:
        NSColor.white.setFill()
        NSBezierPath(
            ovalIn: NSRect(x: outerRect.minX + 14, y: outerRect.midY - 4, width: 8, height: 8)
        ).fill()
        drawBasicText(
            "LIVE",
            at: NSPoint(x: outerRect.minX + 30, y: outerRect.midY - 10),
            size: 14,
            weight: .heavy,
            color: .white,
            letterSpacing: 1.2
        )
        drawBasicSymbol(
            named: "mic.fill",
            in: iconRect(outerRect.maxX - 63),
            pointSize: 14,
            color: .white,
            contentScale: 0.9
        )
        drawBasicSymbol(
            named: "video.fill",
            in: iconRect(outerRect.maxX - 35),
            pointSize: 14,
            color: .white,
            contentScale: 0.9
        )
    }
}

private func drawCenteredText(
    _ text: String, in rect: NSRect, size: CGFloat, weight: NSFont.Weight, color: NSColor
) {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    NSAttributedString(string: text, attributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: color,
        .paragraphStyle: paragraph,
    ]).draw(in: rect)
}

private func drawDeviceSymbol(
    microphone: Bool, on: Bool, in rect: NSRect, color: NSColor, background: NSColor
) {
    let name = microphone ? "mic.fill" : "video.fill"
    if on {
        drawBasicSymbol(named: name, in: rect, pointSize: 17, color: color)
    } else {
        drawBasicOffSymbol(named: name, in: rect, background: background)
    }
}

private func drawBasicIndicator(
    kind: IndicatorKind, variant: BasicVariant = .capsule, in bounds: NSRect, pulse: CGFloat
) {
    if variant == .capsule {
        drawBasicCapsule(kind: kind, in: bounds, pulse: pulse)
        return
    }

    let dark = NSColor(hex: 0x242630, alpha: 0.94)
    let micColor = NSColor(hex: 0xf04452, alpha: 0.94)
    let cameraColor = NSColor(hex: 0x6956e8, alpha: 0.94)
    let rect = bounds.insetBy(dx: 3, dy: 3)
    let permission = kind == .permissionNeeded

    switch variant {
    case .capsule:
        break
    case .dualTiles:
        let gap: CGFloat = 6
        let tileWidth = (rect.width - gap) / 2
        for index in 0..<2 {
            let microphone = index == 0
            let on = microphone ? kind.microphoneOn : kind.cameraOn
            let background = permission ? NSColor(hex: 0xd99028) : (on ? (microphone ? micColor : cameraColor) : dark)
            let tile = NSRect(x: rect.minX + CGFloat(index) * (tileWidth + gap), y: rect.minY, width: tileWidth, height: rect.height)
            drawGlassSurface(
                in: tile,
                radius: 15,
                tint: background,
                glow: on ? background : nil,
                pulse: pulse
            )
            let icon = NSRect(x: tile.midX - 11, y: tile.minY + 7, width: 22, height: 23)
            if permission {
                drawBasicSymbol(named: "exclamationmark.triangle.fill", in: icon, pointSize: 17, color: .white)
            } else {
                drawDeviceSymbol(microphone: microphone, on: on, in: icon, color: .white, background: background)
            }
            drawCenteredText(
                permission ? L("권한 필요") : L(microphone ? (on ? "마이크 켬" : "마이크 끔") : (on ? "카메라 켬" : "카메라 끔")),
                in: NSRect(x: tile.minX, y: tile.minY + 36, width: tile.width, height: 16),
                size: 10, weight: .semibold, color: .white.withAlphaComponent(on || permission ? 1 : 0.7)
            )
        }
    case .iconBar:
        // One pill with just the two icons inside, no circles (12/20 feedback).
        // A device that is on gets its color on the icon itself; off stays a grey slashed icon.
        let pillTint = permission ? NSColor(hex: 0xd99028) : dark
        drawGlassSurface(
            in: rect,
            radius: rect.height / 2,
            tint: pillTint,
            glow: kind.isUrgent ? (kind == .camera ? cameraColor : micColor) : nil,
            pulse: pulse
        )
        let iconSize = NSSize(width: 22, height: 23)
        if permission {
            // One warning is enough; two side by side only repeats it.
            drawBasicSymbol(
                named: "exclamationmark.triangle.fill",
                in: NSRect(x: rect.midX - iconSize.width / 2, y: rect.midY - iconSize.height / 2,
                           width: iconSize.width, height: iconSize.height),
                pointSize: 16, color: .white
            )
            break
        }
        let gap: CGFloat = 8
        let startX = rect.midX - (iconSize.width * 2 + gap) / 2
        for index in 0..<2 {
            let microphone = index == 0
            let on = microphone ? kind.microphoneOn : kind.cameraOn
            let icon = NSRect(
                x: startX + CGFloat(index) * (iconSize.width + gap),
                y: rect.midY - iconSize.height / 2,
                width: iconSize.width,
                height: iconSize.height
            )
            let color = NSColor(hex: microphone ? 0xff5a68 : 0x8f80ff)
            drawDeviceSymbol(microphone: microphone, on: on, in: icon, color: color, background: pillTint)
        }
    case .statusRing:
        let circle = aspectFit(imageSize: NSSize(width: 1, height: 1), in: rect)
        let glassCircle = circle.insetBy(dx: 4, dy: 4)
        drawGlassSurface(
            in: glassCircle,
            radius: glassCircle.width / 2,
            tint: dark,
            glow: kind.isUrgent ? (kind == .camera ? cameraColor : micColor) : nil,
            pulse: pulse
        )
        let center = NSPoint(x: circle.midX, y: circle.midY)
        let radius = circle.width / 2 - 3
        for index in 0..<2 {
            let microphone = index == 0
            let on = microphone ? kind.microphoneOn : kind.cameraOn
            let color = permission ? NSColor(hex: 0xd99028) : (on ? (microphone ? micColor : cameraColor) : NSColor(hex: 0x505058))
            let arc = NSBezierPath()
            arc.appendArc(withCenter: center, radius: radius, startAngle: microphone ? 98 : 278, endAngle: microphone ? 262 : 442, clockwise: false)
            arc.lineWidth = 5 + (on ? pulse * 0.6 : 0)
            arc.lineCapStyle = .round
            color.setStroke()
            arc.stroke()
        }
        if permission {
            drawBasicSymbol(named: "exclamationmark.triangle.fill", in: circle.insetBy(dx: 26, dy: 26), pointSize: 20, color: .white)
        } else {
            for index in 0..<2 {
                let microphone = index == 0
                let on = microphone ? kind.microphoneOn : kind.cameraOn
                let icon = NSRect(x: circle.midX + (microphone ? -26 : 4), y: circle.midY - 16, width: 22, height: 22)
                drawDeviceSymbol(microphone: microphone, on: on, in: icon, color: microphone ? micColor : cameraColor, background: dark)
            }
            drawCenteredText(
                kind == .quiet ? "OFF" : "ON",
                in: NSRect(x: circle.minX, y: circle.midY + 12, width: circle.width, height: 13),
                size: 9, weight: .heavy, color: .white.withAlphaComponent(0.8)
            )
        }
    }
}

private final class BasicIndicatorView: NSView {
    private(set) var kind: IndicatorKind = .quiet
    private(set) var variant: BasicVariant = .capsule
    private var animationStart = Date()
    private var animationTimer: Timer?

    override var isFlipped: Bool { true }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.masksToBounds = false
        animationTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 24.0, repeats: true) { [weak self] _ in
            self?.needsDisplay = true
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        animationTimer?.invalidate()
    }

    func apply(_ nextKind: IndicatorKind, variant nextVariant: BasicVariant? = nil) {
        if let nextVariant { variant = nextVariant }
        guard kind != nextKind || nextVariant != nil else { return }
        kind = nextKind
        animationStart = Date()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let time = CGFloat(Date().timeIntervalSince(animationStart))
        let pulse = (sin(time * 3.1) + 1) / 2
        let floatY: CGFloat
        switch kind {
        case .quiet:
            floatY = sin(time * 1.18) * 1.8
        case .microphone:
            floatY = sin(time * 1.42) * 1.7
        case .camera:
            floatY = sin(time * 1.15) * 1.7
        case .live:
            floatY = sin(time * 1.6) * 1.9
        case .permissionNeeded:
            floatY = 0
        }

        guard let context = NSGraphicsContext.current else { return }
        context.saveGraphicsState()
        let transform = NSAffineTransform()
        transform.translateX(by: bounds.midX, yBy: bounds.midY + floatY)
        transform.translateX(by: -bounds.midX, yBy: -bounds.midY)
        transform.concat()
        drawBasicIndicator(kind: kind, variant: variant, in: bounds, pulse: pulse)
        context.restoreGraphicsState()
    }
}

private final class FirstClickButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// A flat, light pill: no bezel line, just a soft fill so it sits quietly under the animal.
private final class SoftPillButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override var intrinsicContentSize: NSSize {
        let text = (title as NSString).size(withAttributes: [.font: font ?? .systemFont(ofSize: 11)])
        return NSSize(width: ceil(text.width) + 22, height: 24)
    }

    override func draw(_ dirtyRect: NSRect) {
        let pressed = isHighlighted
        let fill = NSColor.labelColor.withAlphaComponent(pressed ? 0.14 : (isEnabled ? 0.07 : 0.04))
        fill.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2).fill()
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font ?? .systemFont(ofSize: 11),
            .foregroundColor: isEnabled ? NSColor.labelColor : NSColor.secondaryLabelColor,
        ]
        let size = (title as NSString).size(withAttributes: attributes)
        (title as NSString).draw(
            at: NSPoint(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2),
            withAttributes: attributes
        )
    }
}

/// What the turn-off controls show: which devices are on, which one is being turned off, and a failure note.
struct DeviceControlState: Equatable {
    var microphoneOn = false
    var cameraOn = false
    var busy: ZoomDevice?
    var message: String?

    var hasContent: Bool { microphoneOn || cameraOn || message != nil }
}

/// A small tray under the status window. It only offers turning off what is on.
private final class DeviceControlTray {
    let panel: NSPanel
    var onTurnOff: ((ZoomDevice) -> Void)?

    private let stack = NSStackView()
    private let microphoneButton = SoftPillButton(title: "", target: nil, action: nil)
    private let cameraButton = SoftPillButton(title: "", target: nil, action: nil)
    private let messageLabel = NSTextField(labelWithString: "")
    private let target = ButtonTarget()

    private final class ButtonTarget: NSObject {
        var handler: ((Int) -> Void)?
        @objc func pressed(_ sender: NSButton) { handler?(sender.tag) }
    }

    init() {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 160, height: 36),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true

        let background = NSView()
        background.wantsLayer = true
        background.layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.94).cgColor
        background.layer?.cornerRadius = 18
        background.layer?.masksToBounds = true
        panel.contentView = background

        for (button, tag) in [(microphoneButton, 0), (cameraButton, 1)] {
            button.isBordered = false
            button.font = .systemFont(ofSize: 11, weight: .medium)
            button.tag = tag
            button.target = target
            button.action = #selector(ButtonTarget.pressed(_:))
        }
        messageLabel.font = .systemFont(ofSize: 11, weight: .medium)
        messageLabel.textColor = .secondaryLabelColor
        messageLabel.alignment = .center

        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 6
        stack.edgeInsets = NSEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.setViews([messageLabel, microphoneButton, cameraButton], in: .leading)
        background.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: background.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: background.trailingAnchor),
            stack.topAnchor.constraint(equalTo: background.topAnchor),
            stack.bottomAnchor.constraint(equalTo: background.bottomAnchor),
            stack.heightAnchor.constraint(greaterThanOrEqualToConstant: 36),
        ])

        target.handler = { [weak self] tag in
            self?.onTurnOff?(tag == 0 ? .microphone : .camera)
        }
    }

    func apply(_ state: DeviceControlState) {
        microphoneButton.isHidden = !state.microphoneOn
        cameraButton.isHidden = !state.cameraOn
        microphoneButton.title = state.busy == .microphone ? L("끄는 중") : L("마이크 끄기")
        cameraButton.title = state.busy == .camera ? L("끄는 중") : L("카메라 끄기")
        microphoneButton.isEnabled = state.busy == nil
        cameraButton.isEnabled = state.busy == nil
        microphoneButton.invalidateIntrinsicContentSize()
        cameraButton.invalidateIntrinsicContentSize()
        messageLabel.stringValue = state.message ?? ""
        messageLabel.isHidden = state.message == nil
        let side: CGFloat = state.message == nil ? 6 : 16
        stack.edgeInsets = NSEdgeInsets(top: 6, left: side, bottom: 6, right: side)
        stack.layoutSubtreeIfNeeded()
        panel.setContentSize(stack.fittingSize)
    }
}

final class IndicatorPanelController: NSWindowController, NSWindowDelegate {
    private let animalView: IndicatorView
    private let basicView: BasicIndicatorView
    private let tray = DeviceControlTray()
    private var controlState = DeviceControlState()
    private var hideTrayWork: DispatchWorkItem?
    var onTurnOff: ((ZoomDevice) -> Void)? {
        get { tray.onTurnOff }
        set { tray.onTurnOff = newValue }
    }
    private var didRestorePosition = false
    private var currentKind: IndicatorKind = .quiet
    private var currentStyle: VisualStyle
    private var currentCharacter: CharacterProfile
    private var currentBasicVariant: BasicVariant

    init(style: VisualStyle, character: CharacterProfile, basicVariant: BasicVariant) {
        currentStyle = style
        currentCharacter = character
        currentBasicVariant = basicVariant
        animalView = IndicatorView(
            frame: NSRect(origin: .zero, size: VisualStyle.animal.panelSize),
            character: character
        )
        basicView = BasicIndicatorView(
            frame: NSRect(origin: .zero, size: basicVariant.panelSize)
        )

        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: style == .basic ? basicVariant.panelSize : style.panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .transient,
            .ignoresCycle,
        ]
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.contentView = style == .basic ? basicView : animalView

        super.init(window: panel)
        panel.delegate = self

        for view in [animalView, basicView, tray.panel.contentView].compactMap({ $0 }) {
            view.addTrackingArea(NSTrackingArea(
                rect: .zero,
                options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                owner: self,
                userInfo: nil
            ))
        }
    }

    func updateControls(_ state: DeviceControlState) {
        controlState = state
        tray.apply(state)
        if state.message != nil {
            showTray()
        } else if !state.hasContent {
            hideTray()
        } else if tray.panel.isVisible {
            positionTray()
        } else if isMouseOverIndicatorOrTray() {
            showTray()
        }
    }

    override func mouseEntered(with event: NSEvent) {
        hideTrayWork?.cancel()
        showTray()
    }

    override func mouseExited(with event: NSEvent) {
        scheduleTrayHide()
    }

    private func scheduleTrayHide() {
        hideTrayWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            if self.isMouseOverIndicatorOrTray() {
                self.scheduleTrayHide()
            } else if self.controlState.message == nil {
                self.hideTray()
            }
        }
        hideTrayWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: work)
    }

    private func isMouseOverIndicatorOrTray() -> Bool {
        let point = NSEvent.mouseLocation
        if let window, window.isVisible, window.frame.contains(point) { return true }
        return tray.panel.isVisible && tray.panel.frame.insetBy(dx: -4, dy: -8).contains(point)
    }

    private func showTray() {
        guard let window, window.isVisible, controlState.hasContent else { return }
        positionTray()
        if tray.panel.parent == nil { window.addChildWindow(tray.panel, ordered: .above) }
        tray.panel.orderFrontRegardless()
    }

    private func hideTray() {
        hideTrayWork?.cancel()
        if let parent = tray.panel.parent { parent.removeChildWindow(tray.panel) }
        tray.panel.orderOut(nil)
    }

    private func positionTray() {
        guard let window else { return }
        let frame = window.frame
        let size = tray.panel.frame.size
        var origin = NSPoint(x: round(frame.midX - size.width / 2), y: frame.minY - size.height - 6)
        if let visible = (window.screen ?? NSScreen.main)?.visibleFrame {
            if origin.y < visible.minY { origin.y = frame.maxY + 6 }
            origin.x = max(visible.minX + 4, min(origin.x, visible.maxX - size.width - 4))
        }
        tray.panel.setFrameOrigin(origin)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show(_ kind: IndicatorKind, style: VisualStyle, character: CharacterProfile, basicVariant: BasicVariant) {
        guard let window else { return }
        currentKind = kind
        currentStyle = style
        currentCharacter = character
        currentBasicVariant = basicVariant
        applyPresentation(to: window, animated: window.isVisible)
        window.orderFrontRegardless()
        if !didRestorePosition {
            restoreOrPlaceWindow()
            didRestorePosition = true
        }
    }

    func setPresentation(style: VisualStyle, character: CharacterProfile, basicVariant: BasicVariant) {
        currentStyle = style
        currentCharacter = character
        currentBasicVariant = basicVariant
        guard let window else { return }
        applyPresentation(to: window, animated: window.isVisible)
    }

    func hidePanel() {
        hideTray()
        window?.orderOut(nil)
    }

    private func applyPresentation(to window: NSWindow, animated: Bool) {
        let oldFrame = window.frame
        let size = currentStyle == .basic ? currentBasicVariant.panelSize : currentStyle.panelSize
        let nextFrame = NSRect(
            x: oldFrame.maxX - size.width,
            y: oldFrame.maxY - size.height,
            width: size.width,
            height: size.height
        )

        if currentStyle == .basic {
            basicView.frame = NSRect(origin: .zero, size: size)
            basicView.apply(currentKind, variant: currentBasicVariant)
            window.contentView = basicView
        } else {
            animalView.frame = NSRect(origin: .zero, size: size)
            animalView.apply(currentKind, character: currentCharacter)
            window.contentView = animalView
        }

        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.2
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                window.animator().setFrame(nextFrame, display: true)
            }
        } else {
            window.setFrame(nextFrame, display: true)
        }
    }

    private func restoreOrPlaceWindow() {
        guard let window else { return }
        let defaults = UserDefaults.standard
        if defaults.object(forKey: "pets.origin.x") != nil,
           defaults.object(forKey: "pets.origin.y") != nil {
            let origin = NSPoint(
                x: defaults.double(forKey: "pets.origin.x"),
                y: defaults.double(forKey: "pets.origin.y")
            )
            window.setFrameOrigin(origin)
            return
        }

        guard let screen = NSScreen.main else { return }
        let visible = screen.visibleFrame
        window.setFrameOrigin(NSPoint(
            x: visible.maxX - window.frame.width - 22,
            y: visible.maxY - window.frame.height - 90
        ))
    }

    func windowDidMove(_ notification: Notification) {
        guard let origin = window?.frame.origin else { return }
        let defaults = UserDefaults.standard
        defaults.set(origin.x, forKey: "pets.origin.x")
        defaults.set(origin.y, forKey: "pets.origin.y")
    }
}

final class ZoomStatusMonitor {
    var onObservation: ((MonitorObservation) -> Void)?

    private var timer: Timer?
    private var lastObservation: MonitorObservation?
    private var lastKnownState = DeviceState(
        microphoneOn: false,
        cameraOn: false,
        meetingActive: false
    )
    private var didRequestPermission = false

    func start() {
        stop()
        lastObservation = nil
        scan()
        timer = Timer.scheduledTimer(withTimeInterval: 0.85, repeats: true) { [weak self] _ in
            self?.scan()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func openAccessibilitySettings() {
        let urlString = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        guard let url = URL(string: urlString) else { return }
        NSWorkspace.shared.open(url)
    }

    private func scan() {
        guard let zoom = NSWorkspace.shared.runningApplications.first(where: isZoomApplication) else {
            publish(.noMeeting)
            return
        }

        guard AXIsProcessTrusted() else {
            if !didRequestPermission {
                didRequestPermission = true
                let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
                let options = [key: true] as CFDictionary
                _ = AXIsProcessTrustedWithOptions(options)
            }
            publish(.permissionNeeded)
            return
        }

        let root = AXUIElementCreateApplication(zoom.processIdentifier)
        var remainingNodes = 1_200
        var labels: [String] = []
        var preferredLabels: [String] = []
        // Zoom's own meeting menu remains available when its toolbar is hidden.
        var menuBarValue: CFTypeRef?
        if AXUIElementCopyAttributeValue(root, kAXMenuBarAttribute as CFString, &menuBarValue) == .success,
           let menuBarValue {
            collectLabels(
                from: unsafeBitCast(menuBarValue, to: AXUIElement.self),
                depth: 0,
                remainingNodes: &remainingNodes,
                into: &labels,
                preferredLabels: &preferredLabels
            )
        }
        collectLabels(
            from: root,
            depth: 0,
            remainingNodes: &remainingNodes,
            into: &labels,
            preferredLabels: &preferredLabels
        )

        let result = inferState(from: labels, preferredLabels: preferredLabels)
        guard result.meetingActive else {
            publish(.noMeeting)
            return
        }

        lastKnownState = result
        publish(.state(result))
    }

    /// Presses Zoom's own "Mute Audio" or "Stop Video" control, only in the turning-off direction.
    /// Psst never turns a device on. The completion reports whether Zoom really turned it off.
    func turnOff(_ device: ZoomDevice, completion: @escaping (Bool) -> Void) {
        guard AXIsProcessTrusted(),
              let zoom = NSWorkspace.shared.runningApplications.first(where: isZoomApplication) else {
            completion(false)
            return
        }
        let root = AXUIElementCreateApplication(zoom.processIdentifier)
        guard let target = turnOffTarget(for: device, in: root),
              AXUIElementPerformAction(target, kAXPressAction as CFString) == .success else {
            completion(false)
            return
        }

        var attempts = 0
        func verify() {
            attempts += 1
            scan()
            let stillOn = device == .microphone ? lastKnownState.microphoneOn : lastKnownState.cameraOn
            if !stillOn || lastObservation == .noMeeting {
                completion(true)
            } else if attempts < 8 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: verify)
            } else {
                completion(false)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: verify)
    }

    private func turnOffTarget(for device: ZoomDevice, in root: AXUIElement) -> AXUIElement? {
        let marker = device == .microphone ? "onMuteAudio:" : "onMuteVideo:"
        var remainingNodes = 1_500
        var identifiedFound = false
        var identified: AXUIElement?
        var labelled: AXUIElement?

        func string(_ element: AXUIElement, _ attribute: String) -> String {
            var value: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return "" }
            return value as? String ?? ""
        }

        func visit(_ element: AXUIElement, depth: Int) {
            guard remainingNodes > 0, depth <= 10, !identifiedFound else { return }
            remainingNodes -= 1
            let role = string(element, kAXRoleAttribute)
            if ["AXButton", "AXCheckBox", "AXMenuItem"].contains(role) {
                let labels = [kAXTitleAttribute, kAXDescriptionAttribute]
                    .map { string(element, $0) }
                    .filter { !$0.isEmpty }
                if string(element, kAXIdentifierAttribute).contains(marker) {
                    // Zoom's own menu command. Its title tells which way it would switch.
                    identifiedFound = true
                    if labels.contains(where: { Self.labelTurnsOff(device, $0, allowBareJapanese: true) }) {
                        identified = element
                    }
                    return
                }
                if labelled == nil,
                   labels.contains(where: { Self.labelTurnsOff(device, $0, allowBareJapanese: false) }) {
                    labelled = element
                }
            }
            var childrenValue: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &childrenValue) == .success,
                  let children = childrenValue as? [AXUIElement] else { return }
            for child in children {
                visit(child, depth: depth + 1)
                if remainingNodes <= 0 || identifiedFound { break }
            }
        }

        var menuBarValue: CFTypeRef?
        if AXUIElementCopyAttributeValue(root, kAXMenuBarAttribute as CFString, &menuBarValue) == .success,
           let menuBarValue {
            visit(unsafeBitCast(menuBarValue, to: AXUIElement.self), depth: 0)
        }
        if !identifiedFound { visit(root, depth: 0) }
        return identifiedFound ? identified : labelled
    }

    /// True only when pressing a control with this label would turn the device off.
    /// Anything about other people, everyone, or turning on is never pressed.
    static func labelTurnsOff(_ device: ZoomDevice, _ raw: String, allowBareJapanese: Bool) -> Bool {
        let label = raw.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let excluded = [
            "all", "everyone", "other", "participant", "ask",
            "모두", "다른 사람", "참가자", "요청",
            "全員", "参加者", "求める",
        ]
        if excluded.contains(where: label.contains) { return false }
        switch device {
        case .microphone:
            let turnsOn = [
                "unmute", "muted", "join audio",
                "음소거 해제", "음소거됨", "오디오 참가",
                "ミュート解除", "オーディオに参加",
            ]
            if turnsOn.contains(where: label.contains) { return false }
            let turnsOff = ["mute audio", "mute my audio", "mute microphone", "오디오 음소거", "마이크 음소거"]
            return turnsOff.contains(where: label.contains) || (allowBareJapanese && label == "ミュート")
        case .camera:
            let turnsOn = ["start video", "turn on video", "비디오 시작", "카메라 켜기", "ビデオの開始"]
            if turnsOn.contains(where: label.contains) { return false }
            let turnsOff = ["stop video", "turn off video", "비디오 중지", "카메라 끄기", "ビデオの停止"]
            return turnsOff.contains(where: label.contains)
        }
    }

    private func isZoomApplication(_ application: NSRunningApplication) -> Bool {
        let bundleIdentifier = application.bundleIdentifier?.lowercased() ?? ""
        let name = application.localizedName?.lowercased() ?? ""
        return bundleIdentifier == "us.zoom.xos"
            || bundleIdentifier.contains("zoom")
            || name == "zoom"
            || name == "zoom workplace"
    }

    private func collectLabels(
        from element: AXUIElement,
        depth: Int,
        remainingNodes: inout Int,
        into labels: inout [String],
        preferredLabels: inout [String]
    ) {
        guard remainingNodes > 0, depth <= 10 else { return }
        remainingNodes -= 1

        func stringAttribute(_ attribute: CFString) -> String {
            var value: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, attribute, &value) == .success else { return "" }
            return value as? String ?? ""
        }
        let role = stringAttribute(kAXRoleAttribute as CFString)
        let identifier = stringAttribute(kAXIdentifierAttribute as CFString)
        let priority = labelPriority(role: role, identifier: identifier)
        let attributes: [CFString] = [
            kAXTitleAttribute as CFString,
            kAXDescriptionAttribute as CFString,
            kAXHelpAttribute as CFString,
            kAXValueAttribute as CFString,
        ]

        // Gallery descriptions include other people's mute states. Never use them.
        for attribute in priority == 0 ? [] : attributes {
            var value: CFTypeRef?
            if AXUIElementCopyAttributeValue(element, attribute, &value) == .success,
               let string = value as? String,
               !string.isEmpty {
                labels.append(string)
                if priority == 2 { preferredLabels.append(string) }
            }
        }

        var childrenValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            element,
            kAXChildrenAttribute as CFString,
            &childrenValue
        ) == .success,
        let children = childrenValue as? [AXUIElement] else {
            return
        }

        for child in children {
            collectLabels(
                from: child,
                depth: depth + 1,
                remainingNodes: &remainingNodes,
                into: &labels,
                preferredLabels: &preferredLabels
            )
            if remainingNodes <= 0 { break }
        }
    }

    func labelPriority(role: String, identifier: String) -> Int {
        if identifier.contains("onMuteAudio:") || identifier.contains("onMuteVideo:") { return 2 }
        return ["AXButton", "AXCheckBox", "AXMenuItem"].contains(role) ? 1 : 0
    }

    func inferState(from rawLabels: [String], preferredLabels: [String] = []) -> DeviceState {
        func normalized(_ source: [String]) -> [String] { source
            .map { $0.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { label in
                let excluded = [
                    "mute all",
                    "unmute all",
                    "ask to unmute",
                    "모두 음소거",
                    "참가자",
                    "全員",
                    "参加者",
                    "ミュート解除を求める",
                ]
                return !excluded.contains(where: label.contains)
            }
        }
        let labels = normalized(rawLabels)
        let preferred = normalized(preferredLabels)

        let micOnStatePatterns = ["audio unmuted", "microphone unmuted", "음소거 해제됨"]
        let micOffStatePatterns = ["audio muted", "microphone muted", "음소거됨"]

        let micOffPatterns = [
            "unmute my audio",
            "unmute audio",
            "unmute microphone",
            "마이크 음소거 해제",
            "오디오 음소거 해제",
            "join audio",
            "오디오 참가",
            "ミュート解除",
            "オーディオに参加",
        ]
        let micOnPatterns = [
            "mute my audio",
            "mute audio",
            "mute microphone",
            "마이크 음소거",
            "오디오 음소거",
            "ミュート",
        ]
        let cameraOffPatterns = [
            "start video",
            "turn on video",
            "비디오 시작",
            "카메라 켜기",
            "ビデオの開始",
        ]
        let cameraOnPatterns = [
            "stop video",
            "turn off video",
            "비디오 중지",
            "카메라 끄기",
            "ビデオの停止",
        ]

        func microphoneState(_ source: [String]) -> Bool? {
            if containsAny(source, patterns: micOnStatePatterns) { return true }
            if containsAny(source, patterns: micOffStatePatterns) { return false }
            if containsAny(source, patterns: micOffPatterns) { return false }
            if containsAny(source, patterns: micOnPatterns) { return true }
            return nil
        }
        let microphone = microphoneState(preferred) ?? microphoneState(labels)

        func cameraState(_ source: [String]) -> Bool? {
            if containsAny(source, patterns: cameraOffPatterns) { return false }
            if containsAny(source, patterns: cameraOnPatterns) { return true }
            return nil
        }
        let camera = cameraState(preferred) ?? cameraState(labels)

        let meetingActive = microphone != nil || camera != nil
        return DeviceState(
            microphoneOn: microphone ?? lastKnownState.microphoneOn,
            cameraOn: camera ?? lastKnownState.cameraOn,
            meetingActive: meetingActive
        )
    }

    private func containsAny(_ labels: [String], patterns: [String]) -> Bool {
        labels.contains { label in
            patterns.contains { pattern in
                label == pattern || label.contains(pattern)
            }
        }
    }

    private func publish(_ observation: MonitorObservation) {
        guard observation != lastObservation else { return }
        lastObservation = observation
        onObservation?(observation)
    }
}

private func makeCharacterIcon(
    character: CharacterProfile,
    kind: IndicatorKind,
    phase: CGFloat = 0,
    size fixedSize: NSSize? = nil
) -> NSImage {
    let useActive = kind == .microphone || kind == .camera || kind == .live
    let trimmed = trimmedCharacterImage(character, useActiveExpression: useActive)
    // The icon hugs the animal. Room on the right is added only while a dot, bars or badge is shown.
    let size: NSSize = fixedSize ?? {
        let animalHeight: CGFloat = 20
        var animalWidth: CGFloat = 26
        if let trimmed, trimmed.height > 0 {
            animalWidth = min(30, (animalHeight * CGFloat(trimmed.width) / CGFloat(trimmed.height)).rounded(.up))
        }
        return NSSize(width: animalWidth + (kind == .quiet ? 0 : 9), height: 22)
    }()
    let result = NSImage(size: size, flipped: false) { rect in
        NSGraphicsContext.saveGraphicsState()
        let motionAmount: CGFloat = kind == .permissionNeeded ? 0 : 1
        let offsetX = sin(phase * 0.58 + 0.7) * 0.35 * motionAmount
        let offsetY = sin(phase * 0.92) * 0.8 * motionAmount
        let useActiveExpression = kind == .microphone || kind == .camera || kind == .live
        if let image = trimmedCharacterImage(character, useActiveExpression: useActiveExpression) {
            // The right 9 points stay free for the camera dot and microphone bars.
            let imageRect = aspectFit(
                imageSize: NSSize(width: image.width, height: image.height),
                in: NSRect(
                    x: rect.minX + offsetX,
                    y: rect.minY + 1 + offsetY,
                    width: rect.width - (kind == .quiet ? 0 : 9),
                    height: rect.height - 2
                )
            )
            NSGraphicsContext.current?.cgContext.interpolationQuality = .high
            NSGraphicsContext.current?.cgContext.draw(image, in: imageRect)
        }

        if kind == .camera || kind == .live {
            let pulse = 0.86 + (sin(phase * 2.5) + 1) * 0.09
            let diameter = 4.8 * pulse
            let dotRect = NSRect(
                x: rect.maxX - 5.6 - diameter / 2,
                y: rect.maxY - 5.2 - diameter / 2,
                width: diameter,
                height: diameter
            )
            NSGraphicsContext.current?.cgContext.setShadow(
                offset: .zero,
                blur: 2.8,
                color: NSColor(hex: 0xf04444, alpha: 0.65).cgColor
            )
            NSColor(hex: 0xf04444).setFill()
            NSBezierPath(ovalIn: dotRect).fill()
            NSGraphicsContext.current?.cgContext.setShadow(offset: .zero, blur: 0)
        }
        if kind == .microphone || kind == .live {
            NSColor(hex: 0xff6f61).setFill()
            for index in 0..<3 {
                let wave = (sin(phase * 2.7 + CGFloat(index) * 1.45) + 1) / 2
                let height = 2.4 + wave * 4.2
                let bar = NSRect(
                    x: rect.maxX - 8.1 + CGFloat(index) * 2.35,
                    y: 1.6,
                    width: 1.45,
                    height: height
                )
                NSBezierPath(roundedRect: bar, xRadius: 0.72, yRadius: 0.72).fill()
            }
        }
        if kind == .permissionNeeded {
            NSColor(hex: 0xe5992b).setFill()
            let badgeRect = NSRect(x: rect.maxX - 9.2, y: rect.maxY - 9.2, width: 7.4, height: 7.4)
            NSBezierPath(ovalIn: badgeRect).fill()

            NSColor.white.setFill()
            NSBezierPath(
                roundedRect: NSRect(x: badgeRect.midX - 0.65, y: badgeRect.midY - 1.1, width: 1.3, height: 3.2),
                xRadius: 0.65,
                yRadius: 0.65
            ).fill()
            NSBezierPath(ovalIn: NSRect(x: badgeRect.midX - 0.7, y: badgeRect.minY + 1.1, width: 1.4, height: 1.4)).fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        return true
    }
    result.isTemplate = false
    return result
}

private func makeBasicStatusIcon(
    kind: IndicatorKind,
    phase: CGFloat = 0,
    size: NSSize = NSSize(width: 32, height: 20)
) -> NSImage {
    let result = NSImage(size: size, flipped: false) { _ in
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let offColor = NSColor(hex: 0x969ba1)

        // Microphone: three resting dots or three softly moving coral bars.
        if kind.microphoneOn {
            NSColor(hex: 0xff7965).setFill()
            let baseline: CGFloat = 4.0
            let restingHeights: [CGFloat] = [7.1, 14.0, 10.0]
            for index in 0..<3 {
                let motion = sin(phase * 2.3 + CGFloat(index) * 0.55) * 0.55
                let height = restingHeights[index] + motion
                let bar = NSRect(x: 1.1 + CGFloat(index) * 4.4, y: baseline, width: 2.9, height: height)
                NSBezierPath(roundedRect: bar, xRadius: 1.45, yRadius: 1.45).fill()
            }
        } else {
            offColor.setFill()
            for index in 0..<3 {
                NSBezierPath(ovalIn: NSRect(x: 1.0 + CGFloat(index) * 4.4, y: 4.0, width: 2.9, height: 2.9)).fill()
            }
        }

        // Camera: a hollow ring when off, a solid red dot when on.
        let cameraRect = NSRect(x: 20.4, y: 5.1, width: 10.2, height: 10.2)
        let circle = NSBezierPath(ovalIn: cameraRect)
        if kind == .permissionNeeded {
            NSColor(hex: 0xe5992b).setFill()
            circle.fill()
            NSColor.white.setFill()
            NSBezierPath(roundedRect: NSRect(x: 24.85, y: 9.8, width: 1.3, height: 3.6), xRadius: 0.65, yRadius: 0.65).fill()
            NSBezierPath(ovalIn: NSRect(x: 24.8, y: 7.2, width: 1.4, height: 1.4)).fill()
        } else if kind.cameraOn {
            NSColor(hex: 0xf04452).setFill()
            circle.fill()
        } else {
            offColor.setStroke()
            circle.lineWidth = 1.3
            circle.stroke()
        }
        return true
    }
    result.isTemplate = false
    return result
}

private func makeBasicPreviewImage(kind: IndicatorKind, variant: BasicVariant) -> NSImage {
    let size = variant.panelSize
    let image = NSImage(size: size, flipped: true) { rect in
        drawBasicIndicator(kind: kind, variant: variant, in: rect, pulse: 0.65)
        return true
    }
    image.isTemplate = false
    return image
}

private func makeCharacterThumbnail(
    _ character: CharacterProfile,
    kind: IndicatorKind = .live,
    size: NSSize = NSSize(width: 58, height: 43)
) -> NSImage {
    let image = NSImage(size: size, flipped: false) { rect in
        guard let source = loadCharacterImage(
            character,
            useActiveExpression: kind.isUrgent
        ) else { return true }
        let target = aspectFit(imageSize: source.size, in: rect.insetBy(dx: 2, dy: 1.5))
        source.draw(
            in: target,
            from: .zero,
            operation: .sourceOver,
            fraction: 1,
            respectFlipped: false,
            hints: [.interpolation: NSImageInterpolation.high]
        )
        return true
    }
    image.isTemplate = false
    return image
}

/// A faint card border picked from the view's own light or dark mode. The system separator
/// color came out dark when the window was rendered off screen for the site.
private func cardBorderColor(for appearance: NSAppearance) -> NSColor {
    appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        ? NSColor.white.withAlphaComponent(0.14)
        : NSColor.black.withAlphaComponent(0.09)
}

private final class CharacterChoiceButton: NSButton {
    let character: CharacterProfile
    private var thumbnail: NSImage?

    override var isFlipped: Bool { true }

    var isChosen: Bool = false {
        didSet { updateAppearance() }
    }

    init(character: CharacterProfile) {
        self.character = character
        super.init(frame: .zero)
        title = ""
        thumbnail = makeCharacterThumbnail(character)
        isBordered = false
        setButtonType(.momentaryPushIn)
        focusRingType = .none
        wantsLayer = true
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 116),
            heightAnchor.constraint(equalToConstant: 76),
        ])
        updateAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(kind: IndicatorKind) {
        thumbnail = makeCharacterThumbnail(character, kind: kind)
        needsDisplay = true
        setAccessibilityLabel("\(character.displayName), \(kind.displayName)")
    }

    private func updateAppearance() {
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let card = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 12, yRadius: 12)
        let fill: NSColor
        if isHighlighted {
            fill = NSColor.controlAccentColor.withAlphaComponent(isChosen ? 0.16 : 0.07)
        } else {
            fill = isChosen
                ? NSColor.controlAccentColor.withAlphaComponent(0.13)
                : NSColor.controlBackgroundColor.withAlphaComponent(0.96)
        }
        fill.setFill()
        card.fill()

        (isChosen ? NSColor.controlAccentColor : cardBorderColor(for: effectiveAppearance)).setStroke()
        card.lineWidth = isChosen ? 2 : 1
        card.stroke()

        if let thumbnail {
            let imageArea = NSRect(x: 8, y: 7, width: bounds.width - 16, height: 42)
            thumbnail.draw(
                in: aspectFit(imageSize: thumbnail.size, in: imageArea),
                from: .zero,
                operation: .sourceOver,
                fraction: 1,
                respectFlipped: true,
                hints: [.interpolation: NSImageInterpolation.high]
            )
        }

        drawCenteredText(
            character.displayName,
            in: NSRect(x: 5, y: 55, width: bounds.width - 10, height: 16),
            size: 11,
            weight: .semibold,
            color: .labelColor
        )
    }
}

private final class BasicChoiceButton: NSButton {
    let variant: BasicVariant
    var kind: IndicatorKind = .quiet { didSet { needsDisplay = true } }
    var isChosen = false { didSet { needsDisplay = true } }
    override var isFlipped: Bool { true }

    init(variant: BasicVariant) {
        self.variant = variant
        super.init(frame: .zero)
        title = ""
        isBordered = false
        setButtonType(.momentaryPushIn)
        focusRingType = .none
        wantsLayer = true
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 244),
            heightAnchor.constraint(equalToConstant: 112),
        ])
        setAccessibilityLabel("\(variant.displayName), \(variant.detail)")
        toolTip = variant.detail
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ dirtyRect: NSRect) {
        let card = NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: 13, yRadius: 13)
        (isChosen ? NSColor.controlAccentColor.withAlphaComponent(0.075) : NSColor.controlBackgroundColor.withAlphaComponent(0.65)).setFill()
        card.fill()
        (isChosen ? NSColor.controlAccentColor : cardBorderColor(for: effectiveAppearance)).setStroke()
        card.lineWidth = isChosen ? 1.8 : 1
        card.stroke()

        let image = makeBasicPreviewImage(kind: kind, variant: variant)
        let area = NSRect(x: 15, y: 10, width: bounds.width - 30, height: 58)
        image.draw(in: aspectFit(imageSize: image.size, in: area), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high])
        drawCenteredText(variant.displayName, in: NSRect(x: 12, y: 75, width: bounds.width - 24, height: 16), size: 12, weight: .semibold, color: .labelColor)
        drawCenteredText(variant.detail, in: NSRect(x: 12, y: 94, width: bounds.width - 24, height: 14), size: 10, weight: .regular, color: .secondaryLabelColor)
        if isChosen {
            let badge = NSRect(x: bounds.width - 24, y: 9, width: 14, height: 14)
            NSColor.controlAccentColor.setFill()
            NSBezierPath(ovalIn: badge).fill()
            let check = NSBezierPath()
            check.move(to: NSPoint(x: badge.minX + 3.5, y: badge.minY + 7))
            check.line(to: NSPoint(x: badge.minX + 6, y: badge.minY + 9.5))
            check.line(to: NSPoint(x: badge.minX + 10.5, y: badge.minY + 4.5))
            check.lineWidth = 1.6
            check.lineCapStyle = .round
            check.lineJoinStyle = .round
            NSColor.white.setStroke()
            check.stroke()
        }
    }
}

private final class StatusBadgeView: NSView {
    private let dotView = NSView()
    private let textLabel = NSTextField(labelWithString: "")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = 13
        translatesAutoresizingMaskIntoConstraints = false

        dotView.wantsLayer = true
        dotView.layer?.cornerRadius = 4
        dotView.translatesAutoresizingMaskIntoConstraints = false

        textLabel.font = .systemFont(ofSize: 11, weight: .semibold)
        textLabel.translatesAutoresizingMaskIntoConstraints = false

        addSubview(dotView)
        addSubview(textLabel)
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 26),
            dotView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            dotView.centerYAnchor.constraint(equalTo: centerYAnchor),
            dotView.widthAnchor.constraint(equalToConstant: 8),
            dotView.heightAnchor.constraint(equalToConstant: 8),
            textLabel.leadingAnchor.constraint(equalTo: dotView.trailingAnchor, constant: 6),
            textLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            textLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(kind: IndicatorKind, observation: MonitorObservation) {
        let presentation: (String, NSColor)
        switch kind {
        case .quiet:
            presentation = (L("모두 꺼짐"), NSColor(hex: 0x7e8792))
        case .microphone:
            presentation = (L("마이크 켜짐"), NSColor(hex: 0xff6f61))
        case .camera:
            presentation = (L("카메라 켜짐"), NSColor(hex: 0x6956e8))
        case .live:
            presentation = (L("마이크와 카메라 켜짐"), NSColor(hex: 0xf04444))
        case .permissionNeeded:
            presentation = (L("접근성 권한 필요"), NSColor(hex: 0xe5992b))
        }

        switch observation {
        case .noMeeting:
            textLabel.stringValue = L("Zoom 회의 없음")
        case .permissionNeeded:
            textLabel.stringValue = L("접근성 권한 필요")
        case .state:
            textLabel.stringValue = "Zoom, \(presentation.0)"
        }
        textLabel.textColor = presentation.1
        dotView.layer?.backgroundColor = presentation.1.cgColor
        layer?.backgroundColor = presentation.1.withAlphaComponent(0.11).cgColor
    }
}

private final class CharacterPickerViewController: NSViewController {
    private let subtitle = NSTextField(labelWithString: "")
    /// First launch only: the subtitle points at the menu bar icon, so people learn where Psst lives.
    var showsOnboardingHint = false {
        didSet { applyOnboardingHint() }
    }

    private func applyOnboardingHint() {
        if showsOnboardingHint {
            subtitle.stringValue = L("메뉴바의 이 아이콘을 누르면 언제든 이 창이 열려요")
            subtitle.font = .systemFont(ofSize: 11, weight: .semibold)
            subtitle.textColor = .labelColor
        } else {
            subtitle.stringValue = L("화면에 떠 있는 표시기의 모양을 골라요")
            subtitle.font = .systemFont(ofSize: 11)
            subtitle.textColor = .secondaryLabelColor
        }
    }

    var onSelectCharacter: ((CharacterProfile) -> Void)?
    var onSelectStyle: ((VisualStyle) -> Void)?
    var onSelectBasicVariant: ((BasicVariant) -> Void)?
    var onOpenAccessibility: (() -> Void)?
    var onSetAnalytics: ((Bool) -> Void)?
    /// Whether anonymous stats are on, shown as a switch in the footer (12/21: a setting that is
    /// only on or off should look like a switch, not a button that opens a dialog).
    var analyticsEnabled = false { didSet { analyticsSwitch.state = analyticsEnabled ? .on : .off } }
    var analyticsAvailable = true { didSet { analyticsSwitch.isEnabled = analyticsAvailable } }
    private let analyticsSwitch = NSSwitch()
    var onSendFeedback: (() -> Void)?
    var onQuit: (() -> Void)?
    var onTurnOff: ((ZoomDevice) -> Void)?

    private var selectedCharacter: CharacterProfile
    private var selectedStyle: VisualStyle
    private var selectedBasicVariant: BasicVariant
    private var currentKind: IndicatorKind
    private var observation: MonitorObservation
    private var choiceButtons: [CharacterChoiceButton] = []
    private var basicButtons: [BasicChoiceButton] = []
    private let statusBadge = StatusBadgeView()
    private let styleControl = NSSegmentedControl(labels: [L("기본형  4종"), L("동물형  12종")], trackingMode: .selectOne, target: nil, action: nil)
    private let visualContainer = NSView()
    private let animalRows = NSStackView()
    private let basicRows = NSStackView()
    private let modeHelp = NSTextField(wrappingLabelWithString: "")
    private let microphoneOffButton = NSButton(title: "", target: nil, action: nil)
    private let cameraOffButton = NSButton(title: "", target: nil, action: nil)
    private var controlState = DeviceControlState()

    init(character: CharacterProfile, style: VisualStyle, basicVariant: BasicVariant, kind: IndicatorKind, observation: MonitorObservation = .noMeeting) {
        selectedCharacter = character
        selectedStyle = style
        selectedBasicVariant = basicVariant
        currentKind = kind
        self.observation = observation
        super.init(nibName: nil, bundle: nil)
        preferredContentSize = NSSize(width: 540, height: 452)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func loadView() {
        let root = NSView(frame: NSRect(origin: .zero, size: preferredContentSize))
        root.wantsLayer = true
        root.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        view = root

        let title = NSTextField(labelWithString: "Psst")
        title.font = .systemFont(ofSize: 17, weight: .bold)
        subtitle.lineBreakMode = .byTruncatingTail
        subtitle.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        applyOnboardingHint()
        let heading = NSStackView(views: [title, subtitle])
        heading.orientation = .vertical
        heading.alignment = .leading
        heading.spacing = 3
        for (button, action) in [
            (microphoneOffButton, #selector(turnOffMicrophone)),
            (cameraOffButton, #selector(turnOffCamera)),
        ] {
            button.bezelStyle = .rounded
            button.controlSize = .small
            button.target = self
            button.action = action
        }
        let header = NSStackView(views: [heading, spacer(), microphoneOffButton, cameraOffButton, statusBadge])
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 10

        for rows in [animalRows, basicRows] {
            rows.orientation = .vertical
            rows.alignment = .centerX
            rows.spacing = 10
            rows.translatesAutoresizingMaskIntoConstraints = false
        }
        for rowStart in stride(from: 0, to: CharacterProfile.all.count, by: 4) {
            let row = NSStackView()
            row.orientation = .horizontal
            row.spacing = 12
            for index in rowStart..<min(rowStart + 4, CharacterProfile.all.count) {
                let button = CharacterChoiceButton(character: CharacterProfile.all[index])
                button.tag = index
                button.target = self
                button.action = #selector(selectCharacter(_:))
                choiceButtons.append(button)
                row.addArrangedSubview(button)
            }
            animalRows.addArrangedSubview(row)
        }
        for rowStart in stride(from: 0, to: BasicVariant.allCases.count, by: 2) {
            let row = NSStackView()
            row.orientation = .horizontal
            row.spacing = 12
            for index in rowStart..<min(rowStart + 2, BasicVariant.allCases.count) {
                let button = BasicChoiceButton(variant: BasicVariant.allCases[index])
                button.target = self
                button.action = #selector(selectBasicVariant(_:))
                basicButtons.append(button)
                row.addArrangedSubview(button)
            }
            basicRows.addArrangedSubview(row)
        }

        configure(styleControl, action: #selector(selectStyle(_:)))
        // The tabs and both card grids share the same 500pt column so their left and right
        // edges line up (12/21 feedback: the tabs used to stop short of the cards).
        styleControl.segmentDistribution = .fillEqually

        visualContainer.translatesAutoresizingMaskIntoConstraints = false
        visualContainer.addSubview(animalRows)
        visualContainer.addSubview(basicRows)
        NSLayoutConstraint.activate([
            visualContainer.heightAnchor.constraint(equalToConstant: 256),
            animalRows.centerXAnchor.constraint(equalTo: visualContainer.centerXAnchor),
            animalRows.centerYAnchor.constraint(equalTo: visualContainer.centerYAnchor),
            basicRows.centerXAnchor.constraint(equalTo: visualContainer.centerXAnchor),
            basicRows.centerYAnchor.constraint(equalTo: visualContainer.centerYAnchor),
        ])

        let separator = NSBox()
        separator.boxType = .separator
        modeHelp.font = .systemFont(ofSize: 11)
        modeHelp.textColor = .secondaryLabelColor
        modeHelp.translatesAutoresizingMaskIntoConstraints = false
        modeHelp.heightAnchor.constraint(equalToConstant: 32).isActive = true

        let settingsButton = NSButton(title: L("접근성 설정"), target: self, action: #selector(openAccessibility))
        settingsButton.bezelStyle = .rounded
        settingsButton.controlSize = .small
        let analyticsLabel = NSTextField(labelWithString: L("익명 통계"))
        analyticsLabel.font = .systemFont(ofSize: 11)
        analyticsLabel.textColor = .secondaryLabelColor
        analyticsSwitch.controlSize = .mini
        analyticsSwitch.target = self
        analyticsSwitch.action = #selector(toggleAnalytics(_:))
        analyticsSwitch.state = analyticsEnabled ? .on : .off
        analyticsSwitch.isEnabled = analyticsAvailable
        let analyticsTip = L("앱 실행과 선택한 표시 스타일만 보내요. 이름, Zoom 회의 정보, 마이크와 카메라 상태는 보내지 않아요.")
        analyticsLabel.toolTip = analyticsTip
        analyticsSwitch.toolTip = analyticsTip
        analyticsSwitch.setAccessibilityLabel(L("익명 통계"))
        let analyticsToggle = NSStackView(views: [analyticsLabel, analyticsSwitch])
        analyticsToggle.orientation = .horizontal
        analyticsToggle.alignment = .centerY
        analyticsToggle.spacing = 6
        let feedbackButton = NSButton(title: L("의견 보내기"), target: self, action: #selector(sendFeedback))
        feedbackButton.bezelStyle = .rounded
        feedbackButton.controlSize = .small
        let quitButton = NSButton(title: L("종료"), target: self, action: #selector(quitApplication))
        quitButton.bezelStyle = .rounded
        quitButton.controlSize = .small
        let credit = NSTextField(labelWithString: "© 2026 Ara Jung")
        credit.font = .systemFont(ofSize: 9, weight: .medium)
        credit.textColor = .tertiaryLabelColor
        credit.toolTip = "Designed and built by Ara Jung"
        let footer = NSStackView(views: [settingsButton, feedbackButton, analyticsToggle, spacer(), credit, quitButton])
        footer.orientation = .horizontal
        footer.alignment = .centerY
        footer.spacing = 8
        footer.setCustomSpacing(16, after: feedbackButton)

        let content = NSStackView(views: [header, styleControl, visualContainer, separator, modeHelp, footer])
        content.orientation = .vertical
        content.alignment = .leading
        content.spacing = 10
        content.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 20),
            content.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -20),
            content.topAnchor.constraint(equalTo: root.topAnchor, constant: 18),
            content.bottomAnchor.constraint(lessThanOrEqualTo: root.bottomAnchor, constant: -12),
        ])
        for child in [header, styleControl, visualContainer, separator, modeHelp, footer] {
            child.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
        }
        refresh(character: selectedCharacter, style: selectedStyle, basicVariant: selectedBasicVariant, kind: currentKind, observation: observation)
    }

    private func spacer() -> NSView {
        let view = NSView()
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return view
    }

    private func configure(_ control: NSSegmentedControl, action: Selector) {
        control.segmentStyle = .rounded
        control.target = self
        control.action = action
        control.translatesAutoresizingMaskIntoConstraints = false
    }

    func refresh(character: CharacterProfile, style: VisualStyle, basicVariant: BasicVariant, kind: IndicatorKind, observation: MonitorObservation) {
        selectedCharacter = character
        selectedStyle = style
        selectedBasicVariant = basicVariant
        currentKind = kind
        self.observation = observation
        guard isViewLoaded else { return }

        for button in choiceButtons {
            button.isChosen = button.character.id == character.id
            button.update(kind: kind)
        }
        for button in basicButtons {
            button.isChosen = button.variant == basicVariant
            button.kind = kind
            button.setAccessibilityValue(button.isChosen ? L("선택됨") : L("선택 안 됨"))
        }
        styleControl.selectedSegment = style == .basic ? 0 : 1
        basicRows.isHidden = style != .basic
        animalRows.isHidden = style != .animal
        statusBadge.update(kind: kind, observation: observation)

        switch observation {
        case .noMeeting:
            modeHelp.stringValue = L("Zoom 회의가 시작되면 표시기가 자동으로 나타나요.\n상태를 읽으려면 접근성 권한을 켜 주세요.")
        case .permissionNeeded:
            modeHelp.stringValue = L("Zoom 상태를 읽으려면 접근성 권한이 필요해요.\n아래의 접근성 설정에서 권한을 켜 주세요.")
        case .state:
            modeHelp.stringValue = L("켜져 있는 마이크와 카메라는 여기서 바로 끌 수 있어요.\n켜는 건 Zoom에서 해요.")
        }
        applyControls()
    }

    func updateControls(_ state: DeviceControlState) {
        controlState = state
        guard isViewLoaded else { return }
        applyControls()
        if let message = state.message {
            modeHelp.stringValue = message
        } else {
            refresh(character: selectedCharacter, style: selectedStyle, basicVariant: selectedBasicVariant, kind: currentKind, observation: observation)
        }
    }

    private func applyControls() {
        microphoneOffButton.isHidden = !controlState.microphoneOn
        cameraOffButton.isHidden = !controlState.cameraOn
        microphoneOffButton.title = controlState.busy == .microphone ? L("끄는 중") : L("마이크 끄기")
        cameraOffButton.title = controlState.busy == .camera ? L("끄는 중") : L("카메라 끄기")
        microphoneOffButton.isEnabled = controlState.busy == nil
        cameraOffButton.isEnabled = controlState.busy == nil
        if let message = controlState.message { modeHelp.stringValue = message }
    }

    @objc private func turnOffMicrophone() { onTurnOff?(.microphone) }
    @objc private func turnOffCamera() { onTurnOff?(.camera) }

    @objc private func selectCharacter(_ sender: CharacterChoiceButton) { onSelectCharacter?(sender.character) }
    @objc private func selectBasicVariant(_ sender: BasicChoiceButton) { onSelectBasicVariant?(sender.variant) }
    @objc private func selectStyle(_ sender: NSSegmentedControl) { onSelectStyle?(sender.selectedSegment == 0 ? .basic : .animal) }

    @objc private func openAccessibility() { onOpenAccessibility?() }
    @objc private func toggleAnalytics(_ sender: NSSwitch) { onSetAnalytics?(sender.state == .on) }

    /// --diagnose-stats-switch: clicks the real switch, the same way a person does.
    func clickAnalyticsSwitch() { analyticsSwitch.performClick(nil) }
    var analyticsSwitchIsOn: Bool { analyticsSwitch.state == .on }
    @objc private func sendFeedback() { onSendFeedback?() }
    @objc private func quitApplication() { onQuit?() }
}


final class AppDelegate: NSObject, NSApplicationDelegate {
    private let monitor = ZoomStatusMonitor()
    private let analytics = AnonymousAnalytics.shared
    private var selectedCharacter: CharacterProfile
    private var visualStyle: VisualStyle
    private var basicVariant: BasicVariant
    private lazy var panelController = IndicatorPanelController(
        style: visualStyle,
        character: selectedCharacter,
        basicVariant: basicVariant
    )
    private var statusItem: NSStatusItem?
    private var currentKind: IndicatorKind = .quiet
    private var currentObservation: MonitorObservation = .noMeeting
    private var statusAnimationTimer: Timer?
    private let statusAnimationStart = Date()
    private let pickerPopover = NSPopover()
    private var pickerController: CharacterPickerViewController?
    private var turningOff: ZoomDevice?
    private var controlMessage: String?
    private var clearMessageWork: DispatchWorkItem?

    override init() {
        let storedID = UserDefaults.standard.string(forKey: "pets.character.id")
        selectedCharacter = CharacterProfile.character(withID: storedID) ?? .defaultCharacter
        let storedStyle = UserDefaults.standard.string(forKey: "companion.visual.style")
        visualStyle = VisualStyle(rawValue: storedStyle ?? "") ?? .animal
        basicVariant = BasicVariant(rawValue: UserDefaults.standard.string(forKey: "companion.basic.variant") ?? "") ?? .capsule
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        // Only one Psst at a time. A second copy (opened twice, or another Psst.app on disk)
        // asks the running one to open its settings window and quits, so the menu bar never
        // shows two animals (12/21).
        if !CommandLine.arguments.contains(where: { $0.hasPrefix("--") }),
           let bundleID = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
               .contains(where: { $0 != NSRunningApplication.current && !$0.isTerminated }) {
            DistributedNotificationCenter.default().postNotificationName(
                AppDelegate.showPickerNotification, object: nil, userInfo: nil, deliverImmediately: true)
            NSApp.terminate(nil)
            return
        }
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(showPickerFromAnotherLaunch),
            name: AppDelegate.showPickerNotification, object: nil)
        // Use the icon file in this bundle directly. macOS can keep showing an older cached
        // icon in alerts after the app is replaced in place (12/21: the feedback window
        // showed the old mic and camera icon).
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let icon = NSImage(contentsOf: url) {
            NSApp.applicationIconImage = icon
        }
        configureStatusItem()
        configureMonitor()
        applyLaunchArguments()
        configureAnalytics()
        if !(analytics.isConfigured && !analytics.isSuppressed && analytics.consent == nil) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                self?.showOnboardingIfNeeded()
            }
        }
    }

    static let showPickerNotification = Notification.Name("com.arajung.psst.showPicker")
    private static let onboardingShownKey = "psst.onboarding.shown"

    /// Opening Psst again while it runs (Finder, Launchpad, Spotlight) shows the settings window
    /// instead of doing nothing, since the app has no Dock icon or window of its own.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showPicker()
        return false
    }

    @objc private func showPickerFromAnotherLaunch() {
        DispatchQueue.main.async { [weak self] in self?.showPicker() }
    }

    /// First launch: open the settings window under the menu bar icon once, with a line that
    /// says the icon opens it, because people did not notice the app lives in the menu bar.
    private func showOnboardingIfNeeded() {
        guard !CommandLine.arguments.contains(where: { $0.hasPrefix("--") }),
              !UserDefaults.standard.bool(forKey: AppDelegate.onboardingShownKey) else { return }
        UserDefaults.standard.set(true, forKey: AppDelegate.onboardingShownKey)
        showPicker(onboarding: true)
    }

    private func configureStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.autosaveName = "Psst.MenuBar"
        item.isVisible = true
        if let button = item.button {
            button.imagePosition = .imageOnly
            button.toolTip = "Psst"
            button.target = self
            button.action = #selector(togglePicker)
            button.sendAction(on: [.leftMouseUp])
        }
        statusItem = item
        configurePicker()
        startStatusAnimation()
        updateStatusIcon()
    }

    deinit {
        statusAnimationTimer?.invalidate()
    }

    private func configurePicker() {
        let controller = CharacterPickerViewController(
            character: selectedCharacter,
            style: visualStyle,
            basicVariant: basicVariant,
            kind: currentKind,
            observation: currentObservation
        )
        controller.onSelectCharacter = { [weak self] character in
            self?.selectCharacter(character)
        }
        controller.onSelectStyle = { [weak self] style in
            self?.selectVisualStyle(style)
        }
        controller.onSelectBasicVariant = { [weak self] variant in
            self?.selectBasicVariant(variant)
        }
        controller.onOpenAccessibility = { [weak self] in
            self?.monitor.openAccessibilitySettings()
        }
        controller.analyticsAvailable = analytics.isConfigured
        controller.analyticsEnabled = analytics.consent == true
        controller.onSetAnalytics = { [weak self] enabled in
            guard let self else { return }
            guard enabled else {
                self.analytics.setConsent(false)
                return
            }
            // Turning stats on asks first, with what is and is not sent, like the first launch.
            self.pickerPopover.performClose(nil)
            NSApp.activate(ignoringOtherApps: true)
            let confirmed = WelcomePanel.analyticsConsent().runModal()
            self.analytics.setConsent(confirmed)
            if confirmed { self.trackAppOpen() }
            self.refreshPicker()
            self.showPicker()
        }
        controller.onSendFeedback = { [weak self] in
            self?.pickerPopover.performClose(nil)
            self?.presentFeedback()
        }
        controller.onQuit = {
            NSApp.terminate(nil)
        }
        controller.onTurnOff = { [weak self] device in
            self?.turnOff(device)
        }
        panelController.onTurnOff = { [weak self] device in
            self?.turnOff(device)
        }

        pickerPopover.behavior = .transient
        pickerPopover.animates = true
        pickerPopover.contentSize = controller.preferredContentSize
        pickerPopover.contentViewController = controller
        pickerController = controller
    }

    private func startStatusAnimation() {
        statusAnimationTimer?.invalidate()
        statusAnimationTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 12.0, repeats: true) { [weak self] _ in
            self?.updateStatusIcon()
        }
    }

    private func configureMonitor() {
        monitor.onObservation = { [weak self] observation in
            DispatchQueue.main.async {
                guard let self else { return }
                self.currentObservation = observation
                switch observation {
                case .noMeeting:
                    self.currentKind = .quiet
                    self.panelController.hidePanel()
                case .permissionNeeded:
                    self.currentKind = .permissionNeeded
                    self.panelController.show(
                        .permissionNeeded,
                        style: self.visualStyle,
                        character: self.selectedCharacter,
                        basicVariant: self.basicVariant
                    )
                case .state(let state):
                    self.currentKind = IndicatorKind(state: state)
                    self.panelController.show(
                        self.currentKind,
                        style: self.visualStyle,
                        character: self.selectedCharacter,
                        basicVariant: self.basicVariant
                    )
                }
                self.refreshPicker()
                self.refreshControls()
                self.updateStatusIcon()
            }
        }
    }

    private func refreshControls() {
        var state = DeviceControlState(busy: turningOff, message: controlMessage)
        if case .state(let device) = currentObservation {
            state.microphoneOn = device.microphoneOn
            state.cameraOn = device.cameraOn
        }
        panelController.updateControls(state)
        pickerController?.updateControls(state)
    }

    private func turnOff(_ device: ZoomDevice) {
        guard turningOff == nil else { return }
        turningOff = device
        controlMessage = nil
        clearMessageWork?.cancel()
        refreshControls()
        monitor.turnOff(device) { [weak self] succeeded in
            guard let self else { return }
            self.turningOff = nil
            if !succeeded {
                self.controlMessage = device == .microphone
                    ? L("Zoom에서 마이크를 직접 꺼 주세요")
                    : L("Zoom에서 카메라를 직접 꺼 주세요")
                let work = DispatchWorkItem { [weak self] in
                    self?.controlMessage = nil
                    self?.refreshControls()
                }
                self.clearMessageWork = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.5, execute: work)
            }
            self.refreshControls()
        }
    }

    private func applyLaunchArguments() {
        let arguments = CommandLine.arguments
        if let characterIndex = arguments.firstIndex(of: "--character"),
           arguments.indices.contains(characterIndex + 1),
           let character = CharacterProfile.character(withID: arguments[characterIndex + 1]) {
            selectedCharacter = character
            UserDefaults.standard.set(character.id, forKey: "pets.character.id")
        }

        if let styleIndex = arguments.firstIndex(of: "--style"),
           arguments.indices.contains(styleIndex + 1),
           let style = VisualStyle(rawValue: arguments[styleIndex + 1]) {
            visualStyle = style
            UserDefaults.standard.set(style.rawValue, forKey: "companion.visual.style")
        }

        let argumentSet = Set(arguments)
        if let index = arguments.firstIndex(of: "--basic-variant"),
           arguments.indices.contains(index + 1),
           let variant = BasicVariant(rawValue: arguments[index + 1]) {
            basicVariant = variant
            UserDefaults.standard.set(variant.rawValue, forKey: "companion.basic.variant")
        }
        currentKind = .quiet
        currentObservation = .noMeeting
        panelController.hidePanel()
        monitor.start()
        updateStatusIcon()

        if let index = arguments.firstIndex(of: "--diagnose-stats-switch"),
           arguments.indices.contains(index + 1) {
            let folder = URL(fileURLWithPath: arguments[index + 1])
            let choosesSend = arguments.indices.contains(index + 2) && arguments[index + 2] == "send"
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.diagnoseStatsSwitch(into: folder, choosesSend: choosesSend)
            }
        }

        if argumentSet.contains("--show-picker") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.showPicker()
            }
        }
    }

    /// Turns the stats switch off and on with real clicks, captures whatever window appears,
    /// presses "보내지 않기" (or "통계 보내기" with `send`), then puts the person's stats choice
    /// back as it was. Nothing is sent while this runs (see AnonymousAnalytics.isSuppressed).
    private func diagnoseStatsSwitch(into folder: URL, choosesSend: Bool) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let originalConsent = analytics.consent
        var log: [String] = ["consent before: \(String(describing: originalConsent))"]
        showPicker()
        guard let picker = pickerController else { return }
        if picker.analyticsSwitchIsOn {
            picker.clickAnalyticsSwitch()
            log.append("after click off: switch \(picker.analyticsSwitchIsOn), consent \(String(describing: analytics.consent)), modal \(NSApp.modalWindow != nil)")
        }
        var seen = "no window"
        let probe = Timer(timeInterval: 0.6, repeats: false) { _ in
            if let window = NSApp.modalWindow {
                let texts = (window.contentView?.subviews ?? []).compactMap { ($0 as? NSTextField)?.stringValue }
                let buttons = (window.contentView?.subviews ?? []).compactMap { ($0 as? NSButton)?.title }
                seen = "window shown, visible \(window.isVisible), text \(texts), buttons \(buttons)"
                if let frame = window.contentView?.superview {
                    try? renderView(frame, to: folder.appendingPathComponent("stats-switch-window.png"), scale: 2)
                }
            }
            let pressed = (NSApp.modalWindow?.contentView?.subviews ?? [])
                .compactMap { $0 as? NSButton }
                .first { $0.tag == (choosesSend ? 1 : 0) }
            if let pressed {
                seen += ", pressed \(pressed.title)"
                pressed.performClick(nil)
            } else {
                NSApp.stopModal(withCode: .cancel)
            }
        }
        RunLoop.main.add(probe, forMode: .modalPanel)
        RunLoop.main.add(probe, forMode: .default)
        picker.clickAnalyticsSwitch()
        log.append("click on: \(seen)")
        log.append("after choosing: switch \(pickerController?.analyticsSwitchIsOn ?? false), consent \(String(describing: analytics.consent))")
        if let originalConsent { analytics.setConsent(originalConsent) } else { UserDefaults.standard.removeObject(forKey: "analytics.consent") }
        log.append("consent restored: \(String(describing: analytics.consent))")
        try? log.joined(separator: "\n").write(to: folder.appendingPathComponent("result.txt"), atomically: true, encoding: .utf8)
        NSApp.terminate(nil)
    }

    private func updateStatusIcon() {
        guard let button = statusItem?.button else { return }
        let phase = CGFloat(Date().timeIntervalSince(statusAnimationStart))
        if visualStyle == .basic {
            button.image = makeBasicStatusIcon(kind: currentKind, phase: phase)
            button.image?.accessibilityDescription = "Psst, \(L("기본형")), \(currentKind.displayName)"
        } else {
            button.image = makeCharacterIcon(
                character: selectedCharacter,
                kind: currentKind,
                phase: phase
            )
            button.image?.accessibilityDescription = "Psst, \(selectedCharacter.displayName), \(currentKind.displayName)"
        }
        let statusDescription = currentObservation == .noMeeting ? L("Zoom 회의 없음") : "Zoom, \(currentKind.displayName)"
        button.toolTip = "Psst, \(visualStyle == .basic ? basicVariant.displayName : selectedCharacter.displayName), \(statusDescription)\n" + L("누르면 모양 고르기와 설정 창이 열려요")
    }

    private func refreshPicker() {
        pickerController?.analyticsEnabled = analytics.consent == true
        pickerController?.refresh(
            character: selectedCharacter,
            style: visualStyle,
            basicVariant: basicVariant,
            kind: currentKind,
            observation: currentObservation
        )
    }

    private func selectCharacter(_ character: CharacterProfile) {
        selectedCharacter = character
        visualStyle = .animal
        UserDefaults.standard.set(character.id, forKey: "pets.character.id")
        UserDefaults.standard.set(visualStyle.rawValue, forKey: "companion.visual.style")
        panelController.setPresentation(style: visualStyle, character: character, basicVariant: basicVariant)
        refreshPicker()
        updateStatusIcon()
        analytics.track(.characterSelected, style: VisualStyle.animal.rawValue, selection: character.id)
    }

    private func selectVisualStyle(_ style: VisualStyle) {
        visualStyle = style
        UserDefaults.standard.set(style.rawValue, forKey: "companion.visual.style")
        panelController.setPresentation(style: style, character: selectedCharacter, basicVariant: basicVariant)
        refreshPicker()
        updateStatusIcon()
        let selection = style == .basic ? basicVariant.rawValue : selectedCharacter.id
        analytics.track(.styleSelected, style: style.rawValue, selection: selection)
    }

    @objc private func togglePicker() {
        if pickerPopover.isShown {
            pickerPopover.performClose(nil)
        } else {
            showPicker()
        }
    }

    private func selectBasicVariant(_ variant: BasicVariant) {
        basicVariant = variant
        visualStyle = .basic
        UserDefaults.standard.set(variant.rawValue, forKey: "companion.basic.variant")
        UserDefaults.standard.set(visualStyle.rawValue, forKey: "companion.visual.style")
        panelController.setPresentation(style: .basic, character: selectedCharacter, basicVariant: variant)
        refreshPicker()
        updateStatusIcon()
        analytics.track(.basicVariantSelected, style: VisualStyle.basic.rawValue, selection: variant.rawValue)
    }

    private func configureAnalytics() {
        guard analytics.isConfigured, !analytics.isSuppressed else { return }

        if analytics.consent == true {
            trackAppOpen()
            return
        }

        guard analytics.consent == nil else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            self?.presentInitialAnalyticsConsent()
        }
    }

    private func trackAppOpen() {
        let selection = visualStyle == .basic ? basicVariant.rawValue : selectedCharacter.id
        analytics.track(.appOpen, style: visualStyle.rawValue, selection: selection)
    }

    private func presentInitialAnalyticsConsent() {
        NSApp.activate(ignoringOtherApps: true)
        let enabled = WelcomePanel().runModal()
        analytics.setConsent(enabled)
        if enabled { trackAppOpen() }
        refreshPicker()
        showOnboardingIfNeeded()
    }

    /// "의견 보내기": a small native window with the message and an optional contact.
    /// A draft that failed to send is kept and shown again so nothing typed is lost.
    private func presentFeedback(draft: String = "", contact: String = "", note: String? = nil) {
        let alert = NSAlert()
        alert.messageText = L("불편한 점이나 바라는 점을 알려 주세요")
        alert.informativeText = note ?? L("적은 내용과 앱 버전, macOS 버전만 보내요. 답장을 받고 싶으면 이메일을 남겨 주세요.")
        alert.icon = NSApp.applicationIconImage
        alert.addButton(withTitle: L("보내기"))
        alert.addButton(withTitle: L("취소"))

        let width: CGFloat = 320
        let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: width, height: 110))
        textView.font = .systemFont(ofSize: 13)
        textView.isRichText = false
        textView.allowsUndo = true
        textView.string = draft
        textView.textContainerInset = NSSize(width: 4, height: 6)
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 34, width: width, height: 110))
        scroll.documentView = textView
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.borderType = .bezelBorder
        let contactField = NSTextField(frame: NSRect(x: 0, y: 0, width: width, height: 24))
        contactField.placeholderString = L("답장받을 이메일 (선택)")
        contactField.stringValue = contact
        let accessory = NSView(frame: NSRect(x: 0, y: 0, width: width, height: 144))
        accessory.addSubview(scroll)
        accessory.addSubview(contactField)
        alert.accessoryView = accessory
        alert.window.initialFirstResponder = textView

        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        let message = textView.string
        let contactValue = contactField.stringValue
        guard FeedbackSender.isSendable(message) else {
            presentFeedback(draft: message, contact: contactValue, note: L("두 글자 이상 적어 주세요."))
            return
        }
        FeedbackSender.shared.send(message: message, contact: contactValue) { [weak self] succeeded in
            if succeeded {
                let done = NSAlert()
                done.messageText = L("고마워요. 잘 받았어요.")
                done.informativeText = L("다음 버전을 만들 때 하나씩 읽어 볼게요.")
                done.addButton(withTitle: L("확인"))
                NSApp.activate(ignoringOtherApps: true)
                done.runModal()
            } else {
                self?.presentFeedback(
                    draft: message,
                    contact: contactValue,
                    note: L("보내지 못했어요. 인터넷 연결을 확인하고 다시 보내 주세요.")
                )
            }
        }
    }

    private func showPicker(onboarding: Bool = false) {
        guard let button = statusItem?.button else { return }
        pickerController?.showsOnboardingHint = onboarding
        refreshPicker()
        NSApp.activate(ignoringOtherApps: true)
        pickerPopover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }
}

/// First-launch welcome: the one permission Psst needs and what anonymous stats are, then the
/// stats choice. The settings window opens right after and points at the menu bar icon itself.
///
/// Built by hand instead of NSAlert so it is always the wide layout: NSAlert stacks its buttons
/// in a narrow column whenever the text is short, which made the two choices read as
/// "recommended" and "other". The measurements copy NSAlert's own wide layout (520 wide,
/// 64pt icon, 13pt text, 28pt buttons) so it still sits with macOS alerts. Nothing is
/// preselected, so Return alone never turns stats on; Esc starts without stats.
private final class WelcomePanel: NSObject {
    let panel: NSPanel

    private final class Content: NSView {
        override var isFlipped: Bool { true }
    }

    /// First launch: where the app lives, the Accessibility switch and anonymous stats.
    convenience override init() {
        self.init(
            title: L("Psst는 메뉴바에 있어요"),
            paragraphs: [
                L("Psst가 Zoom의 마이크와 카메라 상태를 읽으려면 손쉬운 사용 권한이 필요해요. 시스템 설정의 개인정보 보호 및 보안에서 손쉬운 사용을 열고, 목록에서 Psst를 켜 주세요."),
                L("익명 통계를 켜 두면 Psst는 앱을 열 때와 표시 모양을 바꿀 때 짧은 기록을 하나씩 보내요. 이 기록에는 앱 버전, 사용자가 고른 표시 모양, 이 Mac을 구분하는 무작위 번호만 담기고, 사용자의 이름과 Zoom 회의 내용은 담기지 않아요. 익명 통계는 설정 창 아래쪽의 익명 통계 스위치로 언제든 끌 수 있어요."),
            ],
            confirm: L("통계 보내고 시작하기"),
            cancel: L("보내지 않고 시작하기")
        )
    }

    /// Turning the anonymous stats switch on: says what is sent before anything is sent.
    static func analyticsConsent() -> WelcomePanel {
        WelcomePanel(
            title: L("익명 통계를 보낼까요?"),
            paragraphs: [
                L("익명 통계를 켜 두면 Psst는 앱을 열 때와 표시 모양을 바꿀 때 짧은 기록을 하나씩 보내요. Psst를 만드는 사람은 이 기록으로 어떤 표시 모양이 많이 쓰이는지 보고, 다음 버전을 만들 때 참고해요."),
                L("이 기록에는 앱 버전, 사용자가 고른 표시 모양, 이 Mac을 구분하는 무작위 번호만 담겨요. 사용자의 이름, 이메일, Zoom 회의 내용, 마이크와 카메라 상태는 기록에 담기지 않아서, 누가 기록을 보냈는지는 알 수 없어요."),
                L("익명 통계를 보내고 싶지 않으면 설정 창 아래쪽의 익명 통계 스위치를 끄면 돼요."),
            ],
            confirm: L("통계 보내기"),
            cancel: L("보내지 않기")
        )
    }

    init(title titleText: String, paragraphs: [String], confirm: String, cancel: String) {
        let textX: CGFloat = 92, textWidth: CGFloat = 408

        let icon = NSImageView(frame: NSRect(x: 20, y: 20, width: 64, height: 64))
        icon.image = NSApp.applicationIconImage
        icon.imageScaling = .scaleProportionallyUpOrDown

        let title = NSTextField(labelWithString: titleText)
        title.font = .boldSystemFont(ofSize: 13)
        title.frame = NSRect(x: textX, y: 44, width: textWidth, height: 16)

        let body = NSTextField(wrappingLabelWithString: paragraphs.joined(separator: "\n\n"))
        body.font = .systemFont(ofSize: 13)
        body.isSelectable = false
        body.preferredMaxLayoutWidth = textWidth
        // fittingSize came out one line short for three paragraphs (12/21), so measure the
        // text at the exact width the label wraps at.
        let bodyHeight = ceil(body.cell?.cellSize(
            forBounds: NSRect(x: 0, y: 0, width: textWidth, height: 10_000)).height ?? body.fittingSize.height)
        body.frame = NSRect(x: textX, y: 76, width: textWidth, height: bodyHeight)

        func choice(_ text: String, sendsStats: Bool) -> NSButton {
            let button = NSButton(title: text, target: nil, action: nil)
            button.bezelStyle = .push
            button.controlSize = .large
            button.keyEquivalent = sendsStats ? "" : "\u{1b}"
            button.tag = sendsStats ? 1 : 0
            let font = button.font ?? .systemFont(ofSize: 13)
            let textWidth = ceil((text as NSString).size(withAttributes: [.font: font]).width)
            button.frame.size = NSSize(width: textWidth + 49, height: 28)
            return button
        }
        let send = choice(confirm, sendsStats: true)
        let skip = choice(cancel, sendsStats: false)

        let width = max(520, textX + skip.frame.width + 8 + send.frame.width + 16)
        let buttonsY = max(84, 76 + bodyHeight) + 16
        send.frame.origin = NSPoint(x: width - 16 - send.frame.width, y: buttonsY)
        // Space the buttons by what is drawn, not by their frames: a push button's frame has
        // clear margins around the bezel, so an 8pt frame gap looked like 20pt (12/21).
        let sendDrawn = send.alignmentRect(forFrame: send.frame)
        var skipDrawn = skip.alignmentRect(forFrame: skip.frame)
        skipDrawn.origin.x = sendDrawn.minX - 10 - skipDrawn.width
        skipDrawn.origin.y = sendDrawn.origin.y
        skip.frame = skip.frame(forAlignmentRect: skipDrawn)

        let content = Content(frame: NSRect(x: 0, y: 0, width: width, height: buttonsY + 28 + 16))
        [icon, title, body, skip, send].forEach(content.addSubview)

        panel = NSPanel(
            contentRect: content.frame,
            styleMask: [.titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.title = "Psst"
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        for kind in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            panel.standardWindowButton(kind)?.isHidden = true
        }
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.contentView = content
        super.init()

        for button in [send, skip] {
            button.target = self
            button.action = #selector(choose(_:))
        }
    }

    /// Shows the window and waits for a choice. True means the person chose to send stats.
    func runModal() -> Bool {
        panel.center()
        panel.makeKeyAndOrderFront(nil)
        let response = NSApp.runModal(for: panel)
        panel.orderOut(nil)
        return response == .OK
    }

    @objc private func choose(_ sender: NSButton) {
        NSApp.stopModal(withCode: sender.tag == 1 ? .OK : .cancel)
    }
}

private func renderView(_ view: NSView, to url: URL) throws {
    view.layoutSubtreeIfNeeded()
    guard let representation = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
    view.cacheDisplay(in: view.bounds, to: representation)
    guard let data = representation.representation(using: .png, properties: [:]) else { return }
    try data.write(to: url)
}

/// Renders a view at `scale` pixels per point, for sharp images on the site and the meta image.
private func renderView(_ view: NSView, to url: URL, scale: CGFloat) throws {
    view.layoutSubtreeIfNeeded()
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(view.bounds.width * scale), pixelsHigh: Int(view.bounds.height * scale),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ) else { return }
    rep.size = view.bounds.size
    view.cacheDisplay(in: view.bounds, to: rep)
    guard let data = rep.representation(using: .png, properties: [:]) else { return }
    try data.write(to: url)
}

private func renderImage(_ image: NSImage, to url: URL, scale: CGFloat) throws {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: Int(image.size.width * scale), pixelsHigh: Int(image.size.height * scale),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ) else { return }
    rep.size = image.size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    image.draw(in: NSRect(origin: .zero, size: image.size))
    NSGraphicsContext.restoreGraphicsState()
    guard let data = rep.representation(using: .png, properties: [:]) else { return }
    try data.write(to: url)
}

/// `--export-hires <dir>`: the indicators, the off buttons and the menu bar icon at 4x.
private func exportHighResolution(to destination: String) throws {
    let root = URL(fileURLWithPath: destination, isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let scale: CGFloat = 4
    for character in CharacterProfile.all {
        for kind in [IndicatorKind.microphone, .live, .quiet] {
            let view = IndicatorView(frame: NSRect(origin: .zero, size: VisualStyle.animal.panelSize), character: character)
            view.apply(kind, character: character)
            try renderView(view, to: root.appendingPathComponent("\(character.id)-\(kind.filename).png"), scale: scale)
        }
        try renderImage(makeCharacterIcon(character: character, kind: .microphone),
                        to: root.appendingPathComponent("menu-\(character.id)-microphone-on.png"), scale: scale)
    }
    try renderImage(makeBasicStatusIcon(kind: .microphone),
                    to: root.appendingPathComponent("menu-basic-microphone-on.png"), scale: scale)
    for variant in BasicVariant.allCases {
        for kind in IndicatorKind.allCases {
            let view = BasicIndicatorView(frame: NSRect(origin: .zero, size: variant.panelSize))
            view.apply(kind, variant: variant)
            try renderView(view, to: root.appendingPathComponent("\(variant.rawValue)-\(kind.filename).png"), scale: scale)
        }
    }
    for style in [VisualStyle.animal, .basic] {
        let picker = CharacterPickerViewController(
            character: .defaultCharacter, style: style, basicVariant: .capsule,
            kind: .microphone,
            observation: .state(DeviceState(microphoneOn: true, cameraOn: false, meetingActive: true))
        )
        picker.view.appearance = NSAppearance(named: .aqua)
        picker.analyticsEnabled = true
        picker.updateControls(DeviceControlState(microphoneOn: true, cameraOn: false))
        NSAppearance(named: .aqua)?.performAsCurrentDrawingAppearance {
            try? renderView(picker.view, to: root.appendingPathComponent("settings-\(style.rawValue).png"), scale: 3)
        }
    }
    for (name, window) in [("welcome", WelcomePanel().panel), ("stats-consent", WelcomePanel.analyticsConsent().panel)] {
        guard let frame = window.contentView?.superview else { continue }
        frame.appearance = NSAppearance(named: .aqua)
        NSAppearance(named: .aqua)?.performAsCurrentDrawingAppearance {
            try? renderView(frame, to: root.appendingPathComponent("\(name).png"), scale: 2)
        }
    }
    // First launch: no meeting yet, with the line that points at the menu bar icon.
    let onboarding = CharacterPickerViewController(
        character: .defaultCharacter, style: .animal, basicVariant: .capsule,
        kind: .quiet, observation: .noMeeting
    )
    onboarding.view.appearance = NSAppearance(named: .aqua)
    onboarding.showsOnboardingHint = true
    NSAppearance(named: .aqua)?.performAsCurrentDrawingAppearance {
        try? renderView(onboarding.view, to: root.appendingPathComponent("settings-onboarding.png"), scale: 2)
    }
    let tray = DeviceControlTray()
    tray.apply(DeviceControlState(microphoneOn: true, cameraOn: true))
    if let view = tray.panel.contentView {
        view.frame = NSRect(origin: .zero, size: tray.panel.frame.size)
        try renderView(view, to: root.appendingPathComponent("controls-both.png"), scale: scale)
    }
}

private func exportControlPreviews(to directory: URL) throws {
    let cases: [(String, DeviceControlState)] = [
        ("controls-both", DeviceControlState(microphoneOn: true, cameraOn: true)),
        ("controls-microphone", DeviceControlState(microphoneOn: true)),
        ("controls-busy", DeviceControlState(microphoneOn: true, cameraOn: true, busy: .microphone)),
        ("controls-failed", DeviceControlState(microphoneOn: true, message: L("Zoom에서 마이크를 직접 꺼 주세요"))),
    ]
    for (name, state) in cases {
        let tray = DeviceControlTray()
        tray.apply(state)
        guard let view = tray.panel.contentView else { continue }
        view.frame = NSRect(origin: .zero, size: tray.panel.frame.size)
        try renderView(view, to: directory.appendingPathComponent("\(name).png"))
    }
}

private func exportPreviews(to destination: String) throws {
    let fileManager = FileManager.default
    let root = URL(fileURLWithPath: destination, isDirectory: true)
    let statesRoot = root.appendingPathComponent("states", isDirectory: true)
    let menuIconsRoot = root.appendingPathComponent("menu-icons", isDirectory: true)
    let basicStatesRoot = root.appendingPathComponent("basic-states", isDirectory: true)
    let basicIconsRoot = root.appendingPathComponent("basic-menu-icons", isDirectory: true)
    let activeCharactersRoot = root.appendingPathComponent("characters-active", isDirectory: true)
    try fileManager.createDirectory(at: statesRoot, withIntermediateDirectories: true)
    let controlsRoot = root.appendingPathComponent("controls", isDirectory: true)
    try fileManager.createDirectory(at: controlsRoot, withIntermediateDirectories: true)
    try exportControlPreviews(to: controlsRoot)
    try fileManager.createDirectory(at: menuIconsRoot, withIntermediateDirectories: true)
    try fileManager.createDirectory(at: basicStatesRoot, withIntermediateDirectories: true)
    try fileManager.createDirectory(at: basicIconsRoot, withIntermediateDirectories: true)
    try fileManager.createDirectory(at: activeCharactersRoot, withIntermediateDirectories: true)

    let variantsRoot = root.appendingPathComponent("basic-variants", isDirectory: true)
    try fileManager.createDirectory(at: variantsRoot, withIntermediateDirectories: true)
    for variant in BasicVariant.allCases {
        let directory = variantsRoot.appendingPathComponent(variant.rawValue, isDirectory: true)
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        for kind in IndicatorKind.allCases {
            let view = BasicIndicatorView(frame: NSRect(origin: .zero, size: variant.panelSize))
            view.apply(kind, variant: variant)
            try renderView(view, to: directory.appendingPathComponent("\(kind.filename).png"))
        }
    }

    for kind in [IndicatorKind.quiet, .microphone, .camera, .live] {
        let state = DeviceState(microphoneOn: kind.microphoneOn, cameraOn: kind.cameraOn, meetingActive: true)
        let picker = CharacterPickerViewController(character: .defaultCharacter, style: .basic, basicVariant: .capsule, kind: kind, observation: .state(state))
        try renderView(picker.view, to: root.appendingPathComponent("picker-basic-\(kind.filename).png"))
    }
    for observation in [MonitorObservation.noMeeting, .permissionNeeded] {
        let kind: IndicatorKind = observation == .noMeeting ? .quiet : .permissionNeeded
        let picker = CharacterPickerViewController(character: .defaultCharacter, style: .basic, basicVariant: .dualTiles, kind: kind, observation: observation)
        try renderView(picker.view, to: root.appendingPathComponent("picker-zoom-\(observation == .noMeeting ? "no-meeting" : "permission").png"))
    }
    for kind in [IndicatorKind.quiet, .microphone, .camera, .live] {
        let state = DeviceState(
            microphoneOn: kind.microphoneOn,
            cameraOn: kind.cameraOn,
            meetingActive: true
        )
        let animalPicker = CharacterPickerViewController(
            character: .defaultCharacter,
            style: .animal,
            basicVariant: .capsule,
            kind: kind,
            observation: .state(state)
        )
        try renderView(
            animalPicker.view,
            to: root.appendingPathComponent("picker-animal-\(kind.filename).png")
        )
    }

    for kind in IndicatorKind.allCases {
        let view = BasicIndicatorView(
            frame: NSRect(origin: .zero, size: VisualStyle.basic.panelSize)
        )
        view.apply(kind)
        try renderView(
            view,
            to: basicStatesRoot.appendingPathComponent("\(kind.filename).png")
        )

        let icon = makeBasicStatusIcon(kind: kind, phase: 0.65)
        if let iconData = icon.tiffRepresentation,
           let bitmap = NSBitmapImageRep(data: iconData),
           let png = bitmap.representation(using: .png, properties: [:]) {
            try png.write(to: basicIconsRoot.appendingPathComponent("\(kind.filename).png"))
        }
    }

    for character in CharacterProfile.all {
        if let activeSource = Bundle.main.url(
            forResource: character.assetName,
            withExtension: "png",
            subdirectory: "CharactersActive"
        ) {
            let activeDestination = activeCharactersRoot
                .appendingPathComponent("\(character.assetName).png")
            try? fileManager.removeItem(at: activeDestination)
            try fileManager.copyItem(at: activeSource, to: activeDestination)
        }

        let characterDirectory = statesRoot.appendingPathComponent(character.id, isDirectory: true)
        let iconDirectory = menuIconsRoot.appendingPathComponent(character.id, isDirectory: true)
        try fileManager.createDirectory(at: characterDirectory, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: iconDirectory, withIntermediateDirectories: true)

        for kind in IndicatorKind.allCases {
            let view = IndicatorView(
                frame: NSRect(origin: .zero, size: VisualStyle.animal.panelSize),
                character: character
            )
            view.apply(kind, character: character)
            try renderView(
                view,
                to: characterDirectory.appendingPathComponent("\(kind.filename).png")
            )

            let icon = makeCharacterIcon(
                character: character,
                kind: kind,
                size: NSSize(width: 44, height: 36)
            )
            guard let iconData = icon.tiffRepresentation,
                  let bitmap = NSBitmapImageRep(data: iconData),
                  let png = bitmap.representation(using: .png, properties: [:]) else { continue }
            try png.write(to: iconDirectory.appendingPathComponent("\(kind.filename).png"))

            // Real menu bar size, drawn at 2x like a Retina display.
            let actual = makeCharacterIcon(character: character, kind: kind)
            if let actualRep = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: 72, pixelsHigh: 44, bitsPerSample: 8,
                samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                bytesPerRow: 0, bitsPerPixel: 0
            ) {
                actualRep.size = actual.size
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: actualRep)
                actual.draw(in: NSRect(origin: .zero, size: actual.size))
                NSGraphicsContext.restoreGraphicsState()
                try actualRep.representation(using: .png, properties: [:])?
                    .write(to: iconDirectory.appendingPathComponent("\(kind.filename)@menubar.png"))
            }
        }
    }
}

if CommandLine.arguments.contains("--self-test") {
    let monitor = ZoomStatusMonitor()
    let cases: [([String], [String], DeviceState)] = [
        (["Unmute Audio", "Start Video"], [], .quiet),
        (["Mute Audio", "Start Video"], [], DeviceState(microphoneOn: true, cameraOn: false, meetingActive: true)),
        (["Unmute Audio", "Stop Video"], [], DeviceState(microphoneOn: false, cameraOn: true, meetingActive: true)),
        (["Mute Audio", "Stop Video"], [], DeviceState(microphoneOn: true, cameraOn: true, meetingActive: true)),
        (["컴퓨터 오디오 음소거 해제됨", "비디오 시작"], [], DeviceState(microphoneOn: true, cameraOn: false, meetingActive: true)),
        (["컴퓨터 오디오 음소거됨", "비디오 중지"], [], DeviceState(microphoneOn: false, cameraOn: true, meetingActive: true)),
        (["다른 사람, 컴퓨터 오디오 음소거 해제됨", "비디오 중지"], ["오디오 음소거 해제", "비디오 중지"], DeviceState(microphoneOn: false, cameraOn: true, meetingActive: true)),
        (["다른 사람, 컴퓨터 오디오 음소거됨", "비디오 시작"], ["오디오 음소거", "비디오 시작"], DeviceState(microphoneOn: true, cameraOn: false, meetingActive: true)),
        (["오디오 음소거 해제", "비디오 시작", "모두 음소거 해제"], [], .quiet),
        (["ミュート解除", "ビデオの開始"], [], .quiet),
        (["ミュート", "ビデオの停止"], [], DeviceState(microphoneOn: true, cameraOn: true, meetingActive: true)),
        (["オーディオに参加", "ビデオの停止"], [], DeviceState(microphoneOn: false, cameraOn: true, meetingActive: true)),
        (["ミュート", "ビデオの開始", "全員をミュート", "参加者"], [], DeviceState(microphoneOn: true, cameraOn: false, meetingActive: true)),
        ([], [], DeviceState(microphoneOn: false, cameraOn: false, meetingActive: false)),
    ]
    var passed = true
    for (index, test) in cases.enumerated() {
        let actual = monitor.inferState(from: test.0, preferredLabels: test.1)
        if actual != test.2 { print("FAIL case \(index + 1): \(actual)"); passed = false }
    }
    if monitor.labelPriority(role: "AXUnknown", identifier: "") != 0 { passed = false }
    if monitor.labelPriority(role: "AXStaticText", identifier: "") != 0 { passed = false }
    if monitor.labelPriority(role: "AXMenuItem", identifier: "onMuteAudio:") != 2 { passed = false }

    // Turning off: only the off direction, never other people or everyone.
    let turnOffCases: [(ZoomDevice, String, Bool, Bool)] = [
        (.microphone, "Mute Audio", true, true),
        (.microphone, "Unmute Audio", true, false),
        (.microphone, "Mute my audio", false, true),
        (.microphone, "Mute All", false, false),
        (.microphone, "Ask All to Unmute", false, false),
        (.microphone, "Join Audio", false, false),
        (.microphone, "오디오 음소거", false, true),
        (.microphone, "오디오 음소거 해제", false, false),
        (.microphone, "컴퓨터 오디오 음소거됨", false, false),
        (.microphone, "모두 음소거", false, false),
        (.microphone, "다른 사람, 오디오 음소거", false, false),
        (.microphone, "ミュート", true, true),
        (.microphone, "ミュート", false, false),
        (.microphone, "ミュート解除", true, false),
        (.microphone, "全員をミュート", true, false),
        (.camera, "Stop Video", true, true),
        (.camera, "Start Video", true, false),
        (.camera, "비디오 중지", false, true),
        (.camera, "비디오 시작", false, false),
        (.camera, "ビデオの停止", true, true),
        (.camera, "ビデオの開始", true, false),
    ]
    for (index, test) in turnOffCases.enumerated()
    where ZoomStatusMonitor.labelTurnsOff(test.0, test.1, allowBareJapanese: test.2) != test.3 {
        print("FAIL turn-off case \(index + 1): \(test.1)")
        passed = false
    }
    print(passed ? "PASS all 17 state regressions and \(turnOffCases.count) turn-off cases" : "FAIL regressions")
    exit(passed ? EXIT_SUCCESS : EXIT_FAILURE)
}

let application = NSApplication.shared

if CommandLine.arguments.contains("--diagnose-once") {
    let monitor = ZoomStatusMonitor()
    monitor.onObservation = { observation in
        print(String(describing: observation))
        exit(EXIT_SUCCESS)
    }
    monitor.start()
    RunLoop.main.run()
}

// Developer check: `--diagnose-turn-off microphone|camera <output-file>` presses Zoom's turn-off control once
// and writes the result. It only ever turns a device off.
if let index = CommandLine.arguments.firstIndex(of: "--export-hires"),
   CommandLine.arguments.indices.contains(index + 1) {
    _ = NSApplication.shared
    do {
        try exportHighResolution(to: CommandLine.arguments[index + 1])
        exit(EXIT_SUCCESS)
    } catch {
        FileHandle.standardError.write(Data("\(error)\n".utf8))
        exit(EXIT_FAILURE)
    }
}

if let index = CommandLine.arguments.firstIndex(of: "--diagnose-feedback"),
   CommandLine.arguments.indices.contains(index + 2) {
    // Developer check: sends one feedback row through the same path as the app and
    // writes whether it was accepted. Delete the row in the dashboard afterwards.
    let output = URL(fileURLWithPath: CommandLine.arguments[index + 2])
    FeedbackSender.shared.send(message: CommandLine.arguments[index + 1], contact: nil) { succeeded in
        try? "sent: \(succeeded)\n".write(to: output, atomically: true, encoding: .utf8)
        exit(succeeded ? EXIT_SUCCESS : EXIT_FAILURE)
    }
    RunLoop.main.run()
}

if let index = CommandLine.arguments.firstIndex(of: "--diagnose-turn-off"),
   CommandLine.arguments.indices.contains(index + 2) {
    let device: ZoomDevice = CommandLine.arguments[index + 1] == "camera" ? .camera : .microphone
    let output = URL(fileURLWithPath: CommandLine.arguments[index + 2])
    let monitor = ZoomStatusMonitor()
    var before = "unknown"
    monitor.onObservation = { before = String(describing: $0) }
    monitor.start()
    monitor.stop()
    monitor.onObservation = nil
    monitor.turnOff(device) { succeeded in
        var after = "unknown"
        monitor.onObservation = { after = String(describing: $0) }
        monitor.start()
        monitor.stop()
        try? "before: \(before)\nturned off: \(succeeded)\nafter: \(after)\n".write(to: output, atomically: true, encoding: .utf8)
        exit(succeeded ? EXIT_SUCCESS : EXIT_FAILURE)
    }
    RunLoop.main.run()
}

if let exportFlagIndex = CommandLine.arguments.firstIndex(of: "--export-previews"),
   CommandLine.arguments.indices.contains(exportFlagIndex + 1) {
    try exportPreviews(to: CommandLine.arguments[exportFlagIndex + 1])
    exit(EXIT_SUCCESS)
}

let delegate = AppDelegate()
application.delegate = delegate
application.run()
