import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum Sheet {
    static let usage = "usage: sheet <out.png> <columns> <label> <image> [<label> <image> …]"
    static let fixed = 2
    static let face = "Helvetica-Bold"
    static let channelBits = 8
    static let band = 44.0
    static let gap = 8.0
    static let fontSize = 15.0
    static let inset = 6.0
    static let paper = CGColor(gray: 0.12, alpha: 1)
    static let ink = CGColor(gray: 1, alpha: 1)
}

func load(_ path: String) -> CGImage {
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { fatalError("cannot read \(path)") }
    return image
}

func draw(_ text: String, in context: CGContext, at origin: CGPoint, width: Double) {
    let font = CTFontCreateWithName(Sheet.face as CFString, Sheet.fontSize, nil)
    let attributes = [kCTFontAttributeName: font, kCTForegroundColorAttributeName: Sheet.ink] as CFDictionary
    let frame = CTFramesetterCreateFrame(CTFramesetterCreateWithAttributedString(CFAttributedStringCreate(nil, text as CFString, attributes)),
                                         CFRange(location: 0, length: 0),
                                         CGPath(rect: CGRect(x: origin.x, y: origin.y, width: width, height: Sheet.band), transform: nil), nil)
    CTFrameDraw(frame, context)
}

let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count >= Sheet.fixed + 2, (arguments.count - Sheet.fixed).isMultiple(of: 2) else { fatalError("a sheet needs an output, a column count and label-image pairs\n\(Sheet.usage)") }
guard let columns = Int(arguments[1]), columns >= 1 else { fatalError("the column count must be a whole number of at least 1, not \(arguments[1])\n\(Sheet.usage)") }
let out = arguments[0]
let pairs = stride(from: Sheet.fixed, to: arguments.count, by: 2).map { (label: arguments[$0], image: load(arguments[$0 + 1])) }
let cellWidth = Double(pairs[0].image.width), cellHeight = Double(pairs[0].image.height)
let rows = (pairs.count + columns - 1) / columns
let width = Double(columns) * (cellWidth + Sheet.gap) + Sheet.gap
let height = Double(rows) * (cellHeight + Sheet.band + Sheet.gap) + Sheet.gap
let context = CGContext(data: nil, width: Int(width), height: Int(height), bitsPerComponent: Sheet.channelBits, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
context.setFillColor(Sheet.paper)
context.fill(CGRect(x: 0, y: 0, width: width, height: height))
for (index, pair) in pairs.enumerated() {
    let column = Double(index % columns), row = Double(index / columns)
    let left = Sheet.gap + column * (cellWidth + Sheet.gap)
    let top = height - Sheet.gap - row * (cellHeight + Sheet.band + Sheet.gap)
    draw("\(index + 1). \(pair.label)", in: context, at: CGPoint(x: left + Sheet.inset, y: top - Sheet.band), width: cellWidth - 2 * Sheet.inset)
    context.draw(pair.image, in: CGRect(x: left, y: top - Sheet.band - cellHeight, width: cellWidth, height: cellHeight))
}
let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: out) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(destination, context.makeImage()!, nil)
guard CGImageDestinationFinalize(destination) else { fatalError("cannot write \(out)") }
