// Renders lines of text in the system rounded face, the face the app itself uses, to a transparent PNG.
// frame_kit.mjs compiles and calls this; librsvg, which draws everything else, cannot reach that face.
//
//   frame_text <out.png> <json>
//   json: {"size": 120, "weight": 0.56, "tracking": -2, "lineHeight": 1.06, "align": "center",
//          "lines": [[{"t": "Their shows,", "color": "#FFFFFF"}]]}
//
// Prints the image's width and height. The image is padded by a quarter of the font size on every side.
import AppKit
import CoreText

struct Span: Decodable { let t: String; let color: String }
struct Spec: Decodable { let size: Double; let weight: Double; let tracking: Double?; let lineHeight: Double?; let align: String?; let lines: [[Span]] }

func color(_ hex: String) -> NSColor {
    var h = hex; if h.hasPrefix("#") { h.removeFirst() }
    var a: Double = 1
    if h.count == 8 { a = Double(Int(h.suffix(2), radix: 16)!) / 255; h = String(h.prefix(6)) }
    let v = Int(h, radix: 16)!
    return NSColor(srgbRed: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255, alpha: a)
}

let args = CommandLine.arguments
let spec = try JSONDecoder().decode(Spec.self, from: Data(args[2].utf8))
let base = NSFont.systemFont(ofSize: spec.size, weight: NSFont.Weight(spec.weight))
let font = NSFont(descriptor: base.fontDescriptor.withDesign(.rounded)!, size: spec.size)!
let lines: [CTLine] = spec.lines.map { spans in
    let s = NSMutableAttributedString()
    for span in spans {
        s.append(NSAttributedString(string: span.t, attributes: [.font: font, .foregroundColor: color(span.color), .kern: spec.tracking ?? 0]))
    }
    return CTLineCreateWithAttributedString(s)
}
let widths = lines.map { CTLineGetTypographicBounds($0, nil, nil, nil) }
let lh = spec.size * (spec.lineHeight ?? 1.08)
let pad = spec.size * 0.25
let w = Int(ceil((widths.max() ?? 0) + pad * 2)), h = Int(ceil(lh * Double(lines.count) + pad * 2))
let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
for (i, line) in lines.enumerated() {
    let x: Double
    switch spec.align ?? "center" { case "left": x = pad; case "right": x = Double(w) - pad - widths[i]; default: x = (Double(w) - widths[i]) / 2 }
    // Baseline of line i, measured from the top.
    let baselineFromTop = pad + lh * Double(i) + spec.size * 0.86
    ctx.textPosition = CGPoint(x: x, y: Double(h) - baselineFromTop)
    CTLineDraw(line, ctx)
}
let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: args[1]))
print("\(w) \(h)")
