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
        let cw: CGFloat = 52, rh: CGFloat = 60
        let size = CGSize(width:CGFloat(s.cols)*cw,height:CGFloat(s.rows)*rh)
        let glassTower = s.wall.redComponent < 0.3
        var rng = Seed(state:UInt64(s.wall.greenComponent*10000))
        let windows = (0..<(s.cols*s.rows)).map { _ in (rng.unit(),rng.unit(),rng.unit()) }
        func paint(_ light: Bool) -> NSImage {
            makeImage(size) { rect in
                fillRect(rect, light ? .black : s.wall)
                for row in 0..<s.rows {
                    for col in 0..<s.cols {
                        let (a,b,c) = windows[row*s.cols+col]
                        let x = CGFloat(col)*cw, y = CGFloat(row)*rh
                        func band(_ dx: CGFloat,_ dy: CGFloat,_ w: CGFloat,_ h: CGFloat,_ color: NSColor) {
                            fillRect(CGRect(x:x+dx,y:y+dy,width:w,height:h),color)
                        }
                        let margin: CGFloat = glassTower ? 1 : 7
                        let sill: CGFloat = glassTower ? 8 : 12
                        let w = cw-margin*2, h = rh-sill-5
                        let frame = rgb(0.12,0.16,0.19)
                        if light {
                            if a > s.lit { continue }
                            let tint = blend(rgb(1,0.68,0.36),rgb(0.76,0.91,1),b)
                            band(margin,sill,w,h,blend(rgb(0,0,0),tint,0.42+c*0.49))
                            band(margin,sill+h-5,w,2,tint)
                            band(margin,sill,w,h*0.24,NSColor(white:0,alpha:0.44))
                        } else {
                            band(0,0,cw,2,NSColor(white:0,alpha:0.32))
                            band(0,2,cw,1,NSColor(white:1,alpha:0.4))
                            band(margin-1,sill-2,w+2,h+3,frame)
                            let tint = blend(s.glass,frame,0.15+b*0.48)
                            let g = NSGradient(colors:[blend(tint,frame,0.44),tint,blend(tint,rgb(0.73,0.81,0.88),0.23)])
                            g?.draw(in:CGRect(x:x+margin,y:y+sill,width:w,height:h),angle:90)
                            band(margin,sill+h-4,w,4,NSColor(white:0,alpha:0.28))
                        }
                        if c > 0.64 { band(margin,sill+h*(1-b*0.76),w,h*b*0.76,NSColor(white:light ? 0 : 0.65,alpha:0.55)) }
                        band(cw/2-0.75,sill,1.5,h,light ? .black : frame)
                        band(margin,sill+h*0.75,w,1,light ? .black : frame)
                        if s.balcony {
                            band(2,5,cw-4,11,light ? .black : rgb(0.61,0.63,0.64))
                            band(1,15,cw-2,2,light ? .black : rgb(0.95,0.93,0.91))
                            if !light {
                                band(2,1,cw-4,4,NSColor(white:0,alpha:0.3))
                                for k in 0..<8 { band(CGFloat(k)*6+4,5,1,10,frame) }
                            }
                        }
                    }
                }
            }
        }
        diffuse = paint(false)
        emission = paint(true)
        tileW = CGFloat(s.cols) * 3.0
        tileH = CGFloat(s.rows) * 3.2
    }
}

func roadTexture(_ base: NSImage) -> NSImage {
    makeImage(CGSize(width:1024,height:896)) { r in
        base.draw(in:r)
        func line(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ c: NSColor) {
            fillRect(CGRect(x:x,y:y,width:w,height:h),c)
        }
        let white = rgb(0.92,0.93,0.9,0.86)
        let yellow = rgb(1,0.78,0.12,0.93)
        for edge: CGFloat in [0,896] {
            let sign: CGFloat = edge == 0 ? 1 : -1
            for i in 0..<22 { line(0,edge+sign*CGFloat(i)*3,1024,sign*3,NSColor(white:0,alpha:0.45-CGFloat(i)*0.02)) }
            for offset: CGFloat in [22,36] { line(0,edge+sign*offset,1024,sign*7,yellow) }
            for offset: CGFloat in [155,268] {
                for k in -10...10 {
                    line(0,edge+sign*offset+CGFloat(k)*4,1024,4,NSColor(white:0,alpha:CGFloat(11-abs(k))*0.009))
                }
            }
        }
        for x: CGFloat in [0,512] { line(x,444,215,8,white) }
        var rng = Seed(state:274)
        for _ in 0..<3200 {
            line(rng.unit()*1024,rng.unit()*896,1+rng.unit()*6,1+rng.unit()*3,NSColor(white:0.13,alpha:0.38))
        }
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

// Generate a tile once in byte space. Fine aggregate and broad, periodic
// discolouration keep the ground readable both at speed and on foot.
func grain(_ color: NSColor, _ amount: CGFloat, size: Int = 512) -> NSImage {
    var rng = Seed(state: 501)
    let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:size,pixelsHigh:size,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:size*4,bitsPerPixel:32)!
    let bytes = rep.bitmapData!
    let base = [color.redComponent*255, color.greenComponent*255, color.blueComponent*255]
    let freq = 2*CGFloat.pi/CGFloat(size)
    let wave = (0..<size).map { sin(CGFloat($0)*freq) }
    for y in 0..<size {
        for x in 0..<size {
            let i = (y*size+x)*4
            let a = wave[(x*3+y*2)%size] + wave[(x+y*7)%size] + wave[(x*13+y*11)%size]
            let b = rng.unit() + rng.unit() - 1 + a*0.09
            for k in 0..<3 { bytes[i+k] = UInt8(clamping:Int(base[k]+b*amount)) }
            bytes[i+3] = 255
        }
    }
    return NSImage(cgImage:rep.cgImage!,size:NSSize(width:size,height:size))
}

func paving(_ color: NSColor, grass: Bool = false) -> NSImage {
    let base = grain(color,grass ? 65 : 30)
    return makeImage(CGSize(width:512,height:512)) { r in
        base.draw(in:r)
        if grass { return }
        var rng = Seed(state:17)
        for i in -1..<8 { for j in 0..<10 {
            let x = CGFloat(i)*64 + CGFloat(j%2)*32
            let y = CGFloat(j)*51.2
            fillRect(CGRect(x:x,y:y,width:64,height:51.2),NSColor(white:0,alpha:rng.unit()*0.095))
            fillRect(CGRect(x:x,y:y,width:64,height:1.2),NSColor(white:0,alpha:0.35))
            fillRect(CGRect(x:x,y:y,width:1,height:51.2),NSColor(white:0,alpha:0.31))
            fillRect(CGRect(x:x+1,y:y+1.2,width:63,height:1),NSColor(white:1,alpha:0.34))
        } }
    }
}

func tile(_ image: NSImage, _ u: CGFloat, _ v: CGFloat) -> SCNMaterial {
    let m = SCNMaterial()
    m.diffuse.contents = image
    m.diffuse.wrapS = .repeat
    m.diffuse.wrapT = .repeat
    m.diffuse.mipFilter = .linear
    m.diffuse.maxAnisotropy = 8
    m.diffuse.contentsTransform = SCNMatrix4MakeScale(u,v,1)
    return m
}
