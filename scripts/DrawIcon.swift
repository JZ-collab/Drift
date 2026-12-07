import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(red: r, green: g, blue: b, alpha: a)
}
func wave(_ points: [(CGFloat, CGFloat)], in context: CGContext, width: CGFloat, stroke: CGColor) {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: points[0].0, y: points[0].1))
    p.addCurve(to: CGPoint(x: points[1].0, y: points[1].1), control1: CGPoint(x: points[2].0, y: points[2].1), control2: CGPoint(x: points[3].0, y: points[3].1))
    p.addCurve(to: CGPoint(x: points[4].0, y: points[4].1), control1: CGPoint(x: points[5].0, y: points[5].1), control2: CGPoint(x: points[6].0, y: points[6].1))
    context.addPath(p)
    context.setStrokeColor(stroke)
    context.setLineWidth(width)
    context.setLineCap(.round)
    context.strokePath()
}

let output = URL(fileURLWithPath: CommandLine.arguments[1])
let context = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 0,
                       space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
context.translateBy(x: 0, y: 1024)
context.scaleBy(x: 1, y: -1)
let box = CGRect(x: 24, y: 24, width: 976, height: 976)
let background = CGPath(roundedRect: box, cornerWidth: 220, cornerHeight: 220, transform: nil)
context.addPath(background)
context.clip()
let bg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [color(0.067,0.102,0.235), color(0.192,0.157,0.373), color(0.443,0.282,0.678)] as CFArray, locations: [0,0.52,1])!
context.drawLinearGradient(bg, start: CGPoint(x: 100,y: 80), end: CGPoint(x: 950,y: 950), options: [])
let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [color(0.78,0.52,1,0.6), color(0.62,0.44,1,0)] as CFArray, locations: [0,1])!
context.drawRadialGradient(glow, startCenter: CGPoint(x:790,y:275), startRadius: 4, endCenter: CGPoint(x:790,y:275), endRadius: 270, options: [])

context.setFillColor(color(0.965,0.914,1))
context.fillEllipse(in: CGRect(x:684,y:196,width:164,height:164))
context.setFillColor(color(0.31,0.25,0.50))
context.fillEllipse(in: CGRect(x:722,y:168,width:156,height:156))

wave([(150,600),(526,600),(275,472),(401,472),(902,600),(652,728),(777,728)], in: context, width: 58, stroke: color(0.49,0.89,0.91))
wave([(150,738),(526,738),(275,610),(401,610),(902,738),(652,866),(777,866)], in: context, width: 38, stroke: color(0.66,0.63,1,0.86))
let accent = CGMutablePath()
accent.move(to: CGPoint(x:250,y:428))
accent.addCurve(to: CGPoint(x:389,y:428), control1: CGPoint(x:296,y:381), control2: CGPoint(x:343,y:381))
context.addPath(accent)
context.setStrokeColor(color(0.85,0.82,1,0.76))
context.setLineWidth(27)
context.setLineCap(.round)
context.strokePath()

let star = CGMutablePath()
let c = CGPoint(x:220,y:380)
for i in 0..<8 {
    let angle = CGFloat(i) * .pi / 4 - .pi / 2
    let radius: CGFloat = i % 2 == 0 ? 54 : 19
    let point = CGPoint(x:c.x + cos(angle)*radius, y:c.y + sin(angle)*radius)
    if i == 0 { star.move(to: point) } else { star.addLine(to: point) }
}
star.closeSubpath()
context.addPath(star)
context.setFillColor(color(1,0.945,0.77))
context.fillPath()

let image = context.makeImage()!
let destination = CGImageDestinationCreateWithURL(output as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(destination, image, nil)
precondition(CGImageDestinationFinalize(destination))
