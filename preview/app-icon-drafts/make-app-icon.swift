import AppKit
let res = CommandLine.arguments[1], out = CommandLine.arguments[2]
func hex(_ v: Int, _ a: CGFloat = 1) -> NSColor { NSColor(srgbRed: CGFloat((v>>16)&255)/255, green: CGFloat((v>>8)&255)/255, blue: CGFloat(v&255)/255, alpha: a) }
func trimmed(_ path: String) -> CGImage {
  let src = NSImage(contentsOfFile: path)!.cgImage(forProposedRect: nil, context: nil, hints: nil)!
  let w = src.width, h = src.height
  let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  ctx.draw(src, in: CGRect(x:0,y:0,width:w,height:h))
  let p = ctx.data!.bindMemory(to: UInt8.self, capacity: w*h*4)
  var a=w,b=h,c=0,d=0
  for y in 0..<h { for x in 0..<w where p[(y*w+x)*4+3] > 40 { a=min(a,x);c=max(c,x);b=min(b,y);d=max(d,y) } }
  return ctx.makeImage()!.cropping(to: CGRect(x:a,y:b,width:c-a+1,height:d-b+1))!
}
let body = NSRect(x: 100, y: 100, width: 824, height: 824)
func squircle() -> NSBezierPath { NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185) }
func symbol(_ name: String, _ size: CGFloat, _ color: NSColor, _ center: NSPoint) {
  let cfg = NSImage.SymbolConfiguration(pointSize: size, weight: .bold).applying(.init(paletteColors: [color]))
  let img = NSImage(systemSymbolName: name, accessibilityDescription: nil)!.withSymbolConfiguration(cfg)!
  img.draw(in: NSRect(x: center.x - img.size.width/2, y: center.y - img.size.height/2, width: img.size.width, height: img.size.height))
}
func render(_ name: String, _ draw: () -> Void) {
  let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
  NSGraphicsContext.current!.imageInterpolation = .high
  draw()
  NSGraphicsContext.restoreGraphicsState()
  try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/\(name).png"))
}

let cap = trimmed("\(res)/Characters/capybara.png")
func make(_ name: String, bg: NSColor, word: NSColor, font: NSFont, kern: CGFloat, text: String = "psst") {
  render(name) {
    bg.setFill(); squircle().fill()
    NSGraphicsContext.saveGraphicsState(); squircle().addClip()
    // big word behind the animal
    let a = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: word, .kern: kern])
    // Center by the drawn letters, not the advance width.
    let line = CTLineCreateWithAttributedString(a)
    let ink = CTLineGetImageBounds(line, NSGraphicsContext.current!.cgContext)
    let cg = NSGraphicsContext.current!.cgContext
    cg.textPosition = CGPoint(x: 512 - ink.midX, y: 700)
    CTLineDraw(line, cg)
    // same placement as the first capybara draft: body runs off the left edge
    let h: CGFloat = 470, w = h * CGFloat(cap.width) / CGFloat(cap.height)
    NSGraphicsContext.current!.cgContext.draw(cap, in: CGRect(x: 860 - w, y: 210, width: w, height: h))
    NSGraphicsContext.restoreGraphicsState()
  }
}
func f(_ n: String, _ s: CGFloat) -> NSFont { NSFont(name: n, size: s) ?? NSFont.systemFont(ofSize: s, weight: .black) }
let font = f("Avenir-Black", 250)
for (cn, c) in [("dim", hex(0x474B5E)), ("mid", hex(0x5E6379)), ("bright", hex(0x7A8099))] {
  make("lower-\(cn)", bg: hex(0x23252F), word: c, font: font, kern: -8, text: "psst")
  make("upper-\(cn)", bg: hex(0x23252F), word: c, font: font, kern: -8, text: "Psst")
}
