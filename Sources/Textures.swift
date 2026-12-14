import AppKit
import SceneKit

func makeImage(_ size: CGSize, _ draw: (CGRect) -> Void) -> NSImage {
    let img = NSImage(size: size)
    img.lockFocus()
    draw(CGRect(origin: .zero, size: size))
    img.unlockFocus()
    return img
}

func fillRect(_ r: CGRect, _ c: NSColor) {
    c.setFill()
    NSBezierPath.fill(r)
}

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
    NSColor(calibratedRed: r, green: g, blue: b, alpha: a)
}

struct FacadeStyle {
    let wall: NSColor
    let glass: NSColor
    let cols: Int
    let rows: Int
    let lit: Double
    let balcony: Bool
}

final class Facade {
    let diffuse: NSImage
    let emission: NSImage
    let tileW: CGFloat
    let tileH: CGFloat

    init(_ s: FacadeStyle) {
        let cw: CGFloat = 24, rh: CGFloat = 24
        let size = CGSize(width: CGFloat(s.cols) * cw, height: CGFloat(s.rows) * rh)
        var litSet = Set<Int>()
        for i in 0..<(s.cols * s.rows) where Double.random(in: 0..<1) < s.lit { litSet.insert(i) }
        let d = makeImage(size) { r in
            fillRect(r, s.wall)
            for rr in 0..<s.rows {
                for c in 0..<s.cols {
                    let x = CGFloat(c) * cw + 4, y = CGFloat(rr) * rh + 5
                    fillRect(CGRect(x: x, y: y, width: cw - 8, height: rh - 10), s.glass)
                    if s.balcony { fillRect(CGRect(x: x - 2, y: y - 4, width: cw - 4, height: 3), NSColor(white: 1, alpha: 0.4)) }
                }
            }
        }
        let e = makeImage(size) { r in
            fillRect(r, .black)
            for rr in 0..<s.rows {
                for c in 0..<s.cols where litSet.contains(rr * s.cols + c) {
                    let x = CGFloat(c) * cw + 4, y = CGFloat(rr) * rh + 5
                    fillRect(CGRect(x: x, y: y, width: cw - 8, height: rh - 10), rgb(1.0, 0.84, 0.5))
                }
            }
        }
        diffuse = d
        emission = e
        tileW = CGFloat(s.cols) * 3.0
        tileH = CGFloat(s.rows) * 3.2
    }
}

func roadTexture() -> NSImage {
    makeImage(CGSize(width: 128, height: 64)) { r in
        fillRect(r, rgb(0.17, 0.17, 0.19))
        fillRect(CGRect(x: 0, y: 30, width: 64, height: 4), rgb(0.95, 0.9, 0.5))
        fillRect(CGRect(x: 0, y: 2, width: 128, height: 2), NSColor(white: 0.85, alpha: 1))
        fillRect(CGRect(x: 0, y: 60, width: 128, height: 2), NSColor(white: 0.85, alpha: 1))
    }
}

func skyGradientImage() -> NSImage {
    makeImage(CGSize(width: 4, height: 256)) { r in
        let g = NSGradient(colors: [rgb(0.95, 0.6, 0.4), rgb(0.35, 0.55, 0.9)])
        g?.draw(in: r, angle: 90)
    }
}

func domeTexture() -> NSImage {
    makeImage(CGSize(width: 128, height: 128)) { r in
        fillRect(r, rgb(0.75, 0.62, 0.3))
        NSColor(white: 0.25, alpha: 0.35).setStroke()
        for i in stride(from: 0, to: 128, by: 16) {
            let p = NSBezierPath()
            p.move(to: CGPoint(x: i, y: 0)); p.line(to: CGPoint(x: 128, y: CGFloat(128 - i)))
            p.move(to: CGPoint(x: i, y: 128)); p.line(to: CGPoint(x: 128, y: CGFloat(i)))
            p.lineWidth = 1.5
            p.stroke()
        }
    }
}
