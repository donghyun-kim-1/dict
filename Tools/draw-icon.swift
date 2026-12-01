// Draws the app icon and writes it as an .icns file.
//
//     swift Tools/draw-icon.swift Bundle/AppIcon.icns
//
// The artwork is a blue rounded square with an open book, made only of the
// shapes below, so the icon can be changed by editing this file.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Everything is laid out on a 1024-point canvas with the origin at the bottom left.
let canvas: CGFloat = 1024
let top = CGColor(red: 0.33, green: 0.58, blue: 0.99, alpha: 1)
let bottom = CGColor(red: 0.15, green: 0.35, blue: 0.84, alpha: 1)

/// A four-cornered page, described by its corners.
struct Page {
    var topLeft, topRight, bottomRight, bottomLeft: CGPoint

    /// The point `u` of the way across and `v` of the way down the page.
    func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
        func mix(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
            CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        }
        return mix(mix(topLeft, topRight, u), mix(bottomLeft, bottomRight, u), v)
    }

    func outline(cornerRadius: CGFloat) -> CGPath {
        let corners = [topLeft, topRight, bottomRight, bottomLeft]
        let path = CGMutablePath()
        let start = CGPoint(x: (topLeft.x + topRight.x) / 2, y: (topLeft.y + topRight.y) / 2)
        path.move(to: start)
        for index in 1...corners.count {
            let corner = corners[index % corners.count]
            let next = corners[(index + 1) % corners.count]
            path.addArc(tangent1End: corner, tangent2End: next, radius: cornerRadius)
        }
        path.closeSubpath()
        return path
    }
}

func draw(in context: CGContext) {
    // Background: a rounded square with a soft top-to-bottom gradient.
    let plate = CGRect(x: 100, y: 100, width: 824, height: 824)
    context.saveGState()
    context.addPath(CGPath(roundedRect: plate, cornerWidth: 186, cornerHeight: 186, transform: nil))
    context.clip()
    let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [top, bottom] as CFArray, locations: [0, 1])!
    context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: plate.maxY), end: CGPoint(x: 0, y: plate.minY), options: [])
    context.restoreGState()

    // The book: two pages rising from the spine in the middle.
    let left = Page(
        topLeft: CGPoint(x: 226, y: 716), topRight: CGPoint(x: 498, y: 668),
        bottomRight: CGPoint(x: 498, y: 300), bottomLeft: CGPoint(x: 226, y: 348)
    )
    let right = Page(
        topLeft: CGPoint(x: 526, y: 668), topRight: CGPoint(x: 798, y: 716),
        bottomRight: CGPoint(x: 798, y: 348), bottomLeft: CGPoint(x: 526, y: 300)
    )

    for (page, alpha) in [(left, 0.97), (right, 0.84)] {
        context.addPath(page.outline(cornerRadius: 30))
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: alpha))
        context.fillPath()
    }

    // Lines of text, in the background colour so they read as cut-outs.
    context.setStrokeColor(CGColor(red: 0.17, green: 0.38, blue: 0.86, alpha: 0.42))
    context.setLineWidth(26)
    context.setLineCap(.round)
    for page in [left, right] {
        for (row, length) in [(0.22, 0.82), (0.41, 0.82), (0.60, 0.82), (0.79, 0.52)] {
            context.move(to: page.point(0.18, row))
            context.addLine(to: page.point(length, row))
        }
    }
    context.strokePath()
}

func png(pixels: Int) -> Data {
    let context = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    context.scaleBy(x: CGFloat(pixels) / canvas, y: CGFloat(pixels) / canvas)
    draw(in: context)

    let data = NSMutableData()
    let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, context.makeImage()!, nil)
    CGImageDestinationFinalize(destination)
    return data as Data
}

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("usage: swift Tools/draw-icon.swift <output.icns>\n".utf8))
    exit(2)
}
let output = URL(fileURLWithPath: CommandLine.arguments[1])
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon-\(UUID().uuidString).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: iconset) }

for points in [16, 32, 128, 256, 512] {
    try png(pixels: points).write(to: iconset.appendingPathComponent("icon_\(points)x\(points).png"))
    try png(pixels: points * 2).write(to: iconset.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["--convert", "icns", "--output", output.path, iconset.path]
try iconutil.run()
iconutil.waitUntilExit()
exit(iconutil.terminationStatus)
