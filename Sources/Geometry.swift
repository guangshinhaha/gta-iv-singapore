import SceneKit

// Keep static city details in small groups so the renderer can cull by block.
extension SCNNode {
    @discardableResult
    func part(_ geometry: SCNGeometry, _ material: SCNMaterial, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat) -> SCNNode {
        geometry.firstMaterial = material
        let node = SCNNode(geometry: geometry)
        node.position = v3(x,y,z)
        addChildNode(node)
        return node
    }
    @discardableResult
    func box(_ w: CGFloat, _ h: CGFloat, _ d: CGFloat, _ m: SCNMaterial, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ bevel: CGFloat = 0) -> SCNNode {
        let b = SCNBox(width:w,height:h,length:d,chamferRadius:bevel)
        b.chamferSegmentCount = 3
        return part(b,m,x,y,z)
    }
    @discardableResult
    func oval(_ rx: CGFloat, _ ry: CGFloat, _ rz: CGFloat, _ m: SCNMaterial, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, segments: Int = 12) -> SCNNode {
        let g = SCNSphere(radius: 1)
        g.segmentCount = segments
        let n = part(g,m,x,y,z)
        n.scale = v3(rx,ry,rz)
        return n
    }
    @discardableResult
    func rod(_ a: SCNVector3, _ b: SCNVector3, _ radius: CGFloat, _ m: SCNMaterial, end: CGFloat? = nil, sides: Int = 8) -> SCNNode {
        let v = SIMD3<Float>(Float(b.x-a.x), Float(b.y-a.y), Float(b.z-a.z))
        let g = SCNCone(topRadius: end ?? radius, bottomRadius: radius, height:CGFloat(simd_length(v)))
        g.radialSegmentCount = sides
        let n = part(g,m,(a.x+b.x)/2,(a.y+b.y)/2,(a.z+b.z)/2)
        n.simdOrientation = simd_quatf(from: SIMD3<Float>(0,1,0), to: simd_normalize(v))
        return n
    }
    @discardableResult
    func patch(_ w: CGFloat, _ d: CGFloat, _ m: SCNMaterial, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat) -> SCNNode {
        let n = part(SCNPlane(width:w,height:d),m,x,y,z)
        n.eulerAngles.x = -.pi / 2
        n.castsShadow = false
        return n
    }
    func bake(into parent: SCNNode, at pos: SCNVector3, heading: CGFloat = 0) {
        let n = flattenedClone()
        n.position = pos
        n.eulerAngles.y = heading
        parent.addChildNode(n)
    }
}

struct Seed: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9e3779b97f4a7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return z ^ (z >> 31)
    }
    mutating func unit() -> CGFloat { CGFloat(next() >> 40) / 16777216 }
}

func decal(_ text: String, _ color: NSColor, _ ink: NSColor, aspect: CGFloat = 4, lit: CGFloat = 0.22) -> SCNMaterial {
    let img = makeImage(CGSize(width:384,height:384/aspect)) { r in
        fillRect(r,color)
        let str = text as NSString
        var attrs: [NSAttributedString.Key:Any] = [.font:NSFont.systemFont(ofSize:48,weight:.bold),.foregroundColor:ink]
        let size = str.size(withAttributes:attrs)
        attrs[.font] = NSFont.systemFont(ofSize:48*min(r.width*0.89/size.width,r.height*0.82/size.height),weight:.bold)
        let fit = str.size(withAttributes:attrs)
        str.draw(at:CGPoint(x:r.midX-fit.width/2,y:r.midY-fit.height/2),withAttributes:attrs)
    }
    let m = SCNMaterial()
    m.diffuse.contents = img
    m.emission.contents = img
    m.emission.intensity = lit
    return m
}

func halo(_ color: NSColor, strength: CGFloat, additive: Bool = false) -> SCNMaterial {
    let img = makeImage(CGSize(width:128,height:128)) { rect in
        let center = CGPoint(x:rect.midX,y:rect.midY)
        let col = additive ? color : NSColor.black
        let gradient = NSGradient(colors:[col.withAlphaComponent(strength),col.withAlphaComponent(strength*0.52),col.withAlphaComponent(strength*0.12),col.withAlphaComponent(0)])
        gradient?.draw(fromCenter:center,radius:0,toCenter:center,radius:rect.width/2,options:[])
    }
    let m = SCNMaterial()
    m.lightingModel = .constant
    m.diffuse.contents = img
    m.writesToDepthBuffer = false
    m.blendMode = .alpha
    return m
}
let contactShadow = halo(.black,strength:0.86)
