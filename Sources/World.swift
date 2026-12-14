import AppKit
import SceneKit

struct Box {
    var minX: CGFloat, maxX: CGFloat, minZ: CGFloat, maxZ: CGFloat
}

func v3(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat) -> SCNVector3 { SCNVector3(x, y, z) }

func solid(_ c: NSColor, emissive: NSColor? = nil, shiny: Bool = false) -> SCNMaterial {
    let m = SCNMaterial()
    m.diffuse.contents = c
    m.lightingModel = .blinn
    if shiny { m.specular.contents = NSColor.white; m.shininess = 0.6 }
    if let e = emissive { m.emission.contents = e }
    return m
}

enum BlockKind { case cbd, hdb, shop, park, mid, hawker, hotel }

final class World {
    let scene = SCNScene()
    let atmosphere = Atmosphere()
    let signals = Signals()
    let weather = Weather()
    var nightOverlays: [SCNMaterial] = []
    lazy var aggregate = grain(rgb(0.23,0.24,0.25),50,size:1024)
    lazy var roadArt = roadTexture(aggregate)
    lazy var pavement = paving(rgb(0.63,0.62,0.59))
    lazy var granite = paving(rgb(0.71,0.68,0.6))
    lazy var lawn = paving(rgb(0.29,0.45,0.19),grass:true)
    var colliders: [Box] = []
    var nightMaterials: [SCNMaterial] = []
    var facades: [String: Facade] = [:]
    let water = Box(minX: -150, maxX: 150, minZ: -285, maxZ: -75)
    let roadXs: [CGFloat] = [-240, -120, 0, 120, 240]
    let roadZs: [CGFloat] = [-40, 100, 240]
    let roadHalf: CGFloat = 7
    let bounds = Box(minX: -295, maxX: 295, minZ: -295, maxZ: 290)
    var buildingBoxes: [Box] = []
    var gantries: [(x: CGFloat, z: CGFloat, alongX: Bool)] = []
    var cameras: [(x: CGFloat, z: CGFloat)] = []
    var train: SCNNode?

    let styles: [String: FacadeStyle] = [
        "glass": FacadeStyle(wall: rgb(0.10, 0.16, 0.26), glass: rgb(0.40, 0.65, 0.85), cols: 6, rows: 8, lit: 0.35, balcony: false),
        "glass2": FacadeStyle(wall: rgb(0.16, 0.24, 0.26), glass: rgb(0.55, 0.78, 0.80), cols: 6, rows: 8, lit: 0.30, balcony: false),
        "concrete": FacadeStyle(wall: rgb(0.80, 0.78, 0.72), glass: rgb(0.22, 0.28, 0.34), cols: 6, rows: 6, lit: 0.40, balcony: false),
        "hdbPink": FacadeStyle(wall: rgb(0.93, 0.76, 0.76), glass: rgb(0.25, 0.30, 0.36), cols: 8, rows: 6, lit: 0.45, balcony: true),
        "hdbYellow": FacadeStyle(wall: rgb(0.95, 0.88, 0.62), glass: rgb(0.25, 0.30, 0.36), cols: 8, rows: 6, lit: 0.45, balcony: true),
        "hdbBlue": FacadeStyle(wall: rgb(0.70, 0.82, 0.92), glass: rgb(0.25, 0.30, 0.36), cols: 8, rows: 6, lit: 0.45, balcony: true),
        "hdbCream": FacadeStyle(wall: rgb(0.93, 0.90, 0.82), glass: rgb(0.25, 0.30, 0.36), cols: 8, rows: 6, lit: 0.45, balcony: true),
        "shopA": FacadeStyle(wall: rgb(0.95, 0.62, 0.70), glass: rgb(0.20, 0.40, 0.35), cols: 4, rows: 3, lit: 0.5, balcony: true),
        "shopB": FacadeStyle(wall: rgb(0.62, 0.85, 0.80), glass: rgb(0.45, 0.25, 0.20), cols: 4, rows: 3, lit: 0.5, balcony: true),
        "shopC": FacadeStyle(wall: rgb(0.98, 0.85, 0.50), glass: rgb(0.25, 0.35, 0.50), cols: 4, rows: 3, lit: 0.5, balcony: true),
        "shopD": FacadeStyle(wall: rgb(0.65, 0.72, 0.95), glass: rgb(0.40, 0.25, 0.30), cols: 4, rows: 3, lit: 0.5, balcony: true),
        "colonial": FacadeStyle(wall: rgb(0.97, 0.97, 0.94), glass: rgb(0.20, 0.38, 0.30), cols: 8, rows: 2, lit: 0.5, balcony: true),
    ]

    func facade(_ key: String) -> Facade {
        if let f = facades[key] { return f }
        let f = Facade(styles[key]!)
        facades[key] = f
        return f
    }

    // MARK: collision
    func addCollider(_ b: Box) { colliders.append(b) }

    /// Push a circle out of all colliders. Returns true if it hit something.
    func push(_ x: inout CGFloat, _ z: inout CGFloat, r: CGFloat) -> Bool {
        var hit = false
        for b in colliders {
            if x + r < b.minX || x - r > b.maxX || z + r < b.minZ || z - r > b.maxZ { continue }
            let cx = min(max(x, b.minX), b.maxX)
            let cz = min(max(z, b.minZ), b.maxZ)
            let dx = x - cx, dz = z - cz
            let d2 = dx * dx + dz * dz
            if d2 < r * r {
                hit = true
                if d2 > 1e-6 {
                    let d = d2.squareRoot()
                    x += dx / d * (r - d)
                    z += dz / d * (r - d)
                } else {
                    let l = x - b.minX, rr = b.maxX - x, t = z - b.minZ, bt = b.maxZ - z
                    let m = min(min(l, rr), min(t, bt))
                    if m == l { x = b.minX - r } else if m == rr { x = b.maxX + r }
                    else if m == t { z = b.minZ - r } else { z = b.maxZ + r }
                }
            }
        }
        if x < bounds.minX + r { x = bounds.minX + r; hit = true }
        if x > bounds.maxX - r { x = bounds.maxX - r; hit = true }
        if z < bounds.minZ + r { z = bounds.minZ + r; hit = true }
        if z > bounds.maxZ - r { z = bounds.maxZ - r; hit = true }
        return hit
    }

    func blocked(_ x: CGFloat, _ z: CGFloat) -> Bool {
        for b in colliders where x >= b.minX && x <= b.maxX && z >= b.minZ && z <= b.maxZ { return true }
        return false
    }

    // MARK: building helpers
    @discardableResult
    func building(_ cx: CGFloat, _ cz: CGFloat, _ w: CGFloat, _ d: CGFloat, _ h: CGFloat, _ style: String, collide: Bool = true) -> SCNNode {
        let f = facade(style)
        let g = SCNBox(width: w, height: h, length: d, chamferRadius: 0)
        func wall(_ across: CGFloat) -> SCNMaterial {
            let m = SCNMaterial()
            m.diffuse.contents = f.diffuse
            m.emission.contents = f.emission
            m.emission.intensity = 0.0
            m.lightingModel = .blinn
            m.diffuse.mipFilter = .linear
            m.emission.mipFilter = .linear
            m.diffuse.maxAnisotropy = 4
            if style.hasPrefix("glass") {
                m.specular.contents = rgb(0.37,0.43,0.49)
                m.shininess = 0.32
            }
            let t = SCNMatrix4MakeScale(max(1, (across / f.tileW).rounded()), max(1, (h / f.tileH).rounded()), 1)
            m.diffuse.contentsTransform = t
            m.emission.contentsTransform = t
            m.diffuse.wrapS = .repeat; m.diffuse.wrapT = .repeat
            m.emission.wrapS = .repeat; m.emission.wrapT = .repeat
            nightMaterials.append(m)
            return m
        }
        let front = wall(w), side = wall(d)
        let roof = solid(rgb(0.45, 0.45, 0.47))
        g.materials = [front, side, front, side, roof, roof]
        let n = SCNNode(geometry: g)
        n.position = v3(cx, h / 2, cz)
        scene.rootNode.addChildNode(n)
        if h > 30 {
            let ac = SCNNode(geometry: SCNBox(width: w * 0.3, height: 3, length: d * 0.3, chamferRadius: 0))
            ac.geometry?.firstMaterial = solid(rgb(0.55, 0.55, 0.58))
            ac.position = v3(cx, h + 1.5, cz)
            scene.rootNode.addChildNode(ac)
        }
        if collide {
            if style.hasPrefix("shop") || (cz > -40 && (style.hasPrefix("glass") || style == "concrete")) {
                entrances(cx,cz,w,d,style)
            }
            let b = Box(minX: cx - w / 2, maxX: cx + w / 2, minZ: cz - d / 2, maxZ: cz + d / 2)
            addCollider(b); buildingBoxes.append(b)
        }
        return n
    }

    lazy var palmModel = makePalm()
    func palm(_ x: CGFloat, _ z: CGFloat) {
        let n = palmModel.clone()
        let scale = 0.93+0.17*cos(x+z)
        n.scale = v3(scale,scale,scale)
        n.position = v3(x,0,z)
        n.eulerAngles.y = x
        scene.rootNode.addChildNode(n)
        scene.rootNode.patch(5,5,contactShadow,x,0.052,z)
        addCollider(Box(minX: x - 0.5, maxX: x + 0.5, minZ: z - 0.5, maxZ: z + 0.5))
    }

    lazy var rainTree = makeRainTree()
    func tree(_ x: CGFloat, _ z: CGFloat) {
        let n = rainTree.clone()
        let k = 0.91+0.14*sin(x*2+z)
        n.position = v3(x,0,z)
        n.scale = v3(k,k,k)
        n.eulerAngles.y = z
        scene.rootNode.addChildNode(n)
        scene.rootNode.patch(10,9,contactShadow,x,0.05,z)
        addCollider(Box(minX: x - 0.5, maxX: x + 0.5, minZ: z - 0.5, maxZ: z + 0.5))
    }

    func groundPatch(_ b: Box, color: NSColor, y: CGFloat = 0.02) {
        let p = SCNPlane(width: b.maxX - b.minX, height: b.maxZ - b.minZ)
        let grass = color.greenComponent > color.redComponent
        p.firstMaterial = tile(grass ? lawn : (y == 0.03 ? granite : pavement),p.width/8,p.height/7)
        let n = SCNNode(geometry: p)
        n.eulerAngles.x = -.pi / 2
        n.position = v3((b.minX + b.maxX) / 2, y, (b.minZ + b.maxZ) / 2)
        scene.rootNode.addChildNode(n)
    }

    // MARK: build everything
    func build() {
        // ground
        let ground = SCNNode(geometry: SCNPlane(width: 2400, height: 2400))
        ground.geometry?.firstMaterial = solid(rgb(0.30, 0.45, 0.28))
        ground.eulerAngles.x = -.pi / 2
        ground.position = v3(0, -0.1, 0)
        scene.rootNode.addChildNode(ground)
        // city pavement
        groundPatch(Box(minX: -300, maxX: 300, minZ: -300, maxZ: 300), color: rgb(0.62, 0.62, 0.60), y: -0.05)

        // bay
        let w = SCNPlane(width: water.maxX - water.minX, height: water.maxZ - water.minZ)
        scene.rootNode.addChildNode(atmosphere.sky)
        w.firstMaterial = atmosphere.sea
        let wn = SCNNode(geometry: w)
        wn.eulerAngles.x = -.pi / 2
        wn.position = v3((water.minX + water.maxX) / 2, 0.0, (water.minZ + water.maxZ) / 2)
        scene.rootNode.addChildNode(wn)
        addCollider(water)

        buildRoads()
        signals.build(self)
        buildBlocks()
        buildLandmarks()
        waterfront()
        buildMRT()
        buildGantries()
        buildOuterTrees()
        distantCity()
    }

    func buildBlocks() {
        let xs = roadXs, zs = roadZs
        let inset = roadHalf + 3
        func b(_ i: Int, _ j: Int) -> Box { Box(minX: xs[i] + inset, maxX: xs[i + 1] - inset, minZ: zs[j] + inset, maxZ: zs[j + 1] - inset) }
        fill(b(0, 0), .hotel)
        fill(b(1, 0), .cbd)
        fill(b(2, 0), .cbd)
        fill(b(3, 0), .mid)
        fill(b(0, 1), .shop)
        fill(b(1, 1), .park)
        fill(b(2, 1), .hawker)
        fill(b(3, 1), .hdb)
    }

    func fill(_ r: Box, _ kind: BlockKind) {
        let w = r.maxX - r.minX, d = r.maxZ - r.minZ
        let cx = (r.minX + r.maxX) / 2, cz = (r.minZ + r.maxZ) / 2
        switch kind {
        case .cbd:
            let st = ["glass", "glass2", "concrete", "glass"]
            var i = 0
            for ix in 0..<2 { for iz in 0..<2 {
                let bw = w / 2 - 6, bd = d / 2 - 6
                let h = CGFloat.random(in: 70...150)
                building(r.minX + w / 4 + CGFloat(ix) * w / 2, r.minZ + d / 4 + CGFloat(iz) * d / 2, bw, bd, h, st[i % 4]); i += 1
            } }
        case .mid:
            let st = ["concrete", "glass2", "concrete", "glass"]
            var i = 0
            for ix in 0..<2 { for iz in 0..<2 {
                building(r.minX + w / 4 + CGFloat(ix) * w / 2, r.minZ + d / 4 + CGFloat(iz) * d / 2, w / 2 - 10, d / 2 - 10, CGFloat.random(in: 25...50), st[i % 4]); i += 1
            } }
        case .hdb:
            let st = ["hdbPink", "hdbYellow", "hdbBlue", "hdbCream"]
            for i in 0..<3 {
                let z = r.minZ + 14 + CGFloat(i) * (d - 28) / 2
                building(cx, z, w - 24, 14, CGFloat.random(in: 40...56), st[(i + Int.random(in: 0...3)) % 4])
            }
            groundPatch(Box(minX: r.minX, maxX: r.maxX, minZ: r.minZ, maxZ: r.maxZ), color: rgb(0.40, 0.55, 0.35), y: 0.01)
            for _ in 0..<10 { tree(CGFloat.random(in: r.minX + 6...r.maxX - 6), CGFloat.random(in: r.minZ + 6...r.maxZ - 6)) }
        case .shop:
            let st = ["shopA", "shopB", "shopC", "shopD"]
            let n = Int(w / 13)
            for row in 0..<2 {
                let z = row == 0 ? r.minZ + 12 : r.maxZ - 12
                for i in 0..<n {
                    let x = r.minX + 7 + CGFloat(i) * 13
                    building(x, z, 12, 18, CGFloat.random(in: 10...14), st[(i + row) % 4])
                }
            }
            groundPatch(Box(minX: r.minX, maxX: r.maxX, minZ: r.minZ + 24, maxZ: r.maxZ - 24), color: rgb(0.5, 0.5, 0.52), y: 0.01)
        case .park:
            groundPatch(r, color: rgb(0.22, 0.52, 0.25), y: 0.02)
            for _ in 0..<26 { tree(CGFloat.random(in: r.minX + 4...r.maxX - 4), CGFloat.random(in: r.minZ + 4...r.maxZ - 4)) }
            for _ in 0..<8 { palm(CGFloat.random(in: r.minX + 4...r.maxX - 4), CGFloat.random(in: r.minZ + 4...r.maxZ - 4)) }
            // pond
            let pond = SCNNode(geometry: SCNPlane(width: 30, height: 20))
            pond.geometry?.firstMaterial = solid(rgb(0.1, 0.35, 0.5), shiny: true)
            pond.eulerAngles.x = -.pi / 2
            pond.position = v3(cx, 0.04, cz)
            scene.rootNode.addChildNode(pond)
            addCollider(Box(minX: cx - 15, maxX: cx + 15, minZ: cz - 10, maxZ: cz + 10))
        case .hawker:
            hawkerCentre(cx, cz + 5)
            building(cx, r.minZ + 12, w - 20, 14, 36, "hdbYellow")
        case .hotel:
            building(cx, cz + 10, 70, 38, 16, "colonial")
            // green roof + veranda trim
            let roof = SCNNode(geometry: SCNBox(width: 74, height: 3, length: 42, chamferRadius: 0))
            roof.geometry?.firstMaterial = solid(rgb(0.15, 0.4, 0.28))
            roof.position = v3(cx, 17.5, cz + 10)
            scene.rootNode.addChildNode(roof)
            groundPatch(Box(minX: r.minX, maxX: r.maxX, minZ: r.minZ, maxZ: cz - 15), color: rgb(0.25, 0.5, 0.27), y: 0.01)
            for _ in 0..<8 { palm(CGFloat.random(in: r.minX + 4...r.maxX - 4), CGFloat.random(in: r.minZ + 4...cz - 20)) }
            building(r.minX + 22, r.maxZ - 24, 36, 30, 60, "glass2")
        }
    }

    func hawkerCentre(_ cx: CGFloat, _ cz: CGFloat) {
        let w: CGFloat = 70, d: CGFloat = 36
        let roof = SCNNode(geometry: SCNBox(width: w, height: 1.2, length: d, chamferRadius: 0))
        roof.geometry?.firstMaterial = solid(rgb(0.8, 0.25, 0.2))
        roof.position = v3(cx, 7, cz)
        scene.rootNode.addChildNode(roof)
        let floor = SCNNode(geometry: SCNBox(width: w, height: 0.3, length: d, chamferRadius: 0))
        floor.geometry?.firstMaterial = solid(rgb(0.78, 0.74, 0.66))
        floor.position = v3(cx, 0.15, cz)
        scene.rootNode.addChildNode(floor)
        for ix in 0..<6 { for iz in 0..<2 {
            let px = cx - w / 2 + 4 + CGFloat(ix) * (w - 8) / 5
            let pz = cz - d / 2 + 3 + CGFloat(iz) * (d - 6)
            let col = SCNNode(geometry: SCNCylinder(radius: 0.5, height: 7))
            col.geometry?.firstMaterial = solid(rgb(0.85, 0.85, 0.82))
            col.position = v3(px, 3.5, pz)
            scene.rootNode.addChildNode(col)
            addCollider(Box(minX: px - 0.6, maxX: px + 0.6, minZ: pz - 0.6, maxZ: pz + 0.6))
        } }
        let colors = [rgb(0.9, 0.3, 0.3), rgb(0.3, 0.7, 0.4), rgb(0.95, 0.75, 0.2), rgb(0.3, 0.5, 0.9)]
        for i in 0..<8 {
            let sx = cx - w / 2 + 8 + CGFloat(i) * 8.5
            let st = SCNNode(geometry: SCNBox(width: 6, height: 2.4, length: 2.5, chamferRadius: 0))
            st.geometry?.firstMaterial = solid(colors[i % 4])
            st.position = v3(sx, 1.4, cz)
            scene.rootNode.addChildNode(st)
            addCollider(Box(minX: sx - 3, maxX: sx + 3, minZ: cz - 1.3, maxZ: cz + 1.3))
        }
        let lamp = solid(.black, emissive: rgb(1, 0.8, 0.4))
        lamp.emission.intensity = 0
        nightMaterials.append(lamp)
        let strip = SCNNode(geometry: SCNBox(width: w - 4, height: 0.3, length: 0.4, chamferRadius: 0))
        strip.geometry?.firstMaterial = lamp
        strip.position = v3(cx, 6.2, cz - d / 2 + 1)
        scene.rootNode.addChildNode(strip)
    }

    // MARK: landmarks
    func buildLandmarks() {
        marinaBaySands(); merlion(); supertrees(); flyer(); esplanade(); helix()
    }

    func supertrees() {
        groundPatch(Box(minX: -235, maxX: -150, minZ: -230, maxZ: -110), color: rgb(0.2, 0.5, 0.25), y: 0.02)
        let spots: [(CGFloat, CGFloat, CGFloat)] = [(-210, -150, 38), (-190, -170, 46), (-170, -145, 32), (-215, -195, 30), (-185, -210, 40), (-165, -190, 34)]
        for (x, z, h) in spots {
            gardenTower(x,z,h)
        }
        // conservatory domes
        for i in 0..<2 {
            let dome = SCNNode(geometry: SCNSphere(radius: 12))
            dome.geometry?.firstMaterial = solid(rgb(0.7, 0.9, 0.9, 0.6), shiny: true)
            dome.scale = v3(1.6, 0.6, 1)
            dome.position = v3(-200 + CGFloat(i) * 30, 0, -120)
            scene.rootNode.addChildNode(dome)
            addCollider(Box(minX: dome.position.x - 18, maxX: dome.position.x + 18, minZ: -132, maxZ: -108))
        }
    }

    func flyer() {
        let c = (x: CGFloat(189), z: CGFloat(-259))
        let hubY: CGFloat = 40
        let wheel = SCNNode()
        let ring = SCNNode(geometry: SCNTorus(ringRadius: 32, pipeRadius: 0.6))
        let wm = solid(rgb(0.85, 0.87, 0.9), shiny: true)
        ring.geometry?.firstMaterial = wm
        ring.eulerAngles.x = .pi / 2
        wheel.addChildNode(ring)
        for i in 0..<14 {
            let a = CGFloat(i) * .pi / 7
            let pod = SCNNode(geometry: SCNBox(width: 3, height: 2.4, length: 3, chamferRadius: 0.6))
            pod.geometry?.firstMaterial = solid(rgb(0.7, 0.85, 0.95), emissive: rgb(0.2, 0.3, 0.4), shiny: true)
            pod.position = v3(cos(a) * 32, sin(a) * 32, 0)
            pod.runAction(.repeatForever(.rotateBy(x:0,y:0,z:2 * .pi,duration:240)))
            wheel.addChildNode(pod)
            let spoke = SCNNode(geometry: SCNBox(width: 0.15, height: 32, length: 0.15, chamferRadius: 0))
            spoke.geometry?.firstMaterial = wm
            spoke.pivot = SCNMatrix4MakeTranslation(0, -16, 0)
            spoke.eulerAngles.z = a - .pi / 2
            wheel.addChildNode(spoke)
        }
        wheel.position = v3(c.x, hubY, c.z)
        wheel.runAction(.repeatForever(.rotateBy(x: 0, y: 0, z: -.pi * 2, duration: 240)))
        scene.rootNode.addChildNode(wheel)
        for s: CGFloat in [-1, 1] {
            let leg = SCNNode(geometry: SCNBox(width: 1.4, height: 46, length: 1.4, chamferRadius: 0))
            leg.geometry?.firstMaterial = wm
            leg.position = v3(c.x + s * 8, 20, c.z)
            leg.eulerAngles.z = -s * 0.2
            scene.rootNode.addChildNode(leg)
        }
        building(c.x, c.z + 22, 30, 12, 8, "concrete")
        addCollider(Box(minX: c.x - 14, maxX: c.x + 14, minZ: c.z - 2, maxZ: c.z + 2))
    }

    func esplanade() {
        let tex = domeTexture()
        for (x, r) in [(CGFloat(-25), CGFloat(20)), (CGFloat(22), CGFloat(17))] {
            let m = SCNMaterial()
            m.diffuse.contents = tex
            m.lightingModel = .blinn
            m.specular.contents = NSColor.white
            let dome = SCNNode(geometry: SCNSphere(radius: r))
            dome.geometry?.firstMaterial = m
            dome.scale = v3(1.2, 0.65, 1)
            dome.position = v3(x, 0, -287)
            scene.rootNode.addChildNode(dome)
        }
    }

    // MARK: MRT
    func buildMRT() {
        let z: CGFloat = 240
        let concrete = solid(rgb(0.7, 0.7, 0.72))
        let beam = SCNNode(geometry: SCNBox(width: 600, height: 1.4, length: 5, chamferRadius: 0))
        beam.geometry?.firstMaterial = concrete
        beam.position = v3(0, 12.2, z)
        scene.rootNode.addChildNode(beam)
        var x: CGFloat = -260
        while x <= 280 {
            let p = SCNNode(geometry: SCNBox(width: 2, height: 12, length: 2, chamferRadius: 0))
            p.geometry?.firstMaterial = concrete
            p.position = v3(x, 6, z)
            scene.rootNode.addChildNode(p)
            addCollider(Box(minX: x - 1.1, maxX: x + 1.1, minZ: z - 1.1, maxZ: z + 1.1))
            x += 40
        }
        // station
        let st = SCNNode(geometry: SCNBox(width: 50, height: 5, length: 12, chamferRadius: 0))
        st.geometry?.firstMaterial = solid(rgb(0.2, 0.55, 0.3))
        st.position = v3(60, 16, z)
        scene.rootNode.addChildNode(st)
        // train
        let t = SCNNode()
        let red = solid(rgb(0.85, 0.12, 0.15), shiny: true)
        let white = solid(rgb(0.93, 0.94, 0.96), shiny: true)
        for i in 0..<4 {
            let car = SCNNode(geometry: SCNBox(width: 18, height: 3.4, length: 3, chamferRadius: 0.3))
            car.geometry?.firstMaterial = white
            car.position = v3(CGFloat(i) * 19, 0, 0)
            let stripe = SCNNode(geometry: SCNBox(width: 18.05, height: 0.8, length: 3.05, chamferRadius: 0))
            stripe.geometry?.firstMaterial = red
            stripe.position = v3(0, 0.2, 0)
            car.addChildNode(stripe)
            let win = SCNNode(geometry: SCNBox(width: 16, height: 0.9, length: 3.1, chamferRadius: 0))
            win.geometry?.firstMaterial = solid(rgb(0.1, 0.15, 0.2), emissive: rgb(0.9, 0.9, 0.6))
            win.position = v3(0, 0.9, 0)
            car.addChildNode(win)
            t.addChildNode(car)
        }
        t.position = v3(-300, 14.8, z)
        let go = SCNAction.move(to: v3(300, 14.8, z), duration: 30)
        let back = SCNAction.move(to: v3(-300, 14.8, z), duration: 30)
        t.runAction(.repeatForever(.sequence([go, .wait(duration: 6), back, .wait(duration: 6)])))
        scene.rootNode.addChildNode(t)
        train = t
    }

    // MARK: ERP gantries + speed cameras
    func buildGantries() {
        let spots: [(CGFloat, CGFloat)] = [(-60, -40), (60, -40), (-60, 100), (60, 100), (-180, 100), (180, 100)]
        let toll = decal("ERP   •   $2.00",rgb(0.045,0.068,0.094),rgb(1,0.72,0.16),aspect:4.9,lit:0.8)
        for (x, z) in spots {
            let m = solid(rgb(0.19, 0.29, 0.37))
            let top = SCNNode(geometry: SCNBox(width: 2, height: 1.4, length: roadHalf * 2 + 4, chamferRadius: 0))
            top.geometry?.firstMaterial = m
            top.position = v3(x, 7, z)
            scene.rootNode.addChildNode(top)
            for side: CGFloat in [-1,1] {
                let panel = scene.rootNode.part(SCNPlane(width:5.9,height:1.22),toll,x+side*1.01,7,z)
                panel.eulerAngles.y = side * .pi/2
            }
            for s: CGFloat in [-1, 1] {
                let p = SCNNode(geometry: SCNBox(width: 1, height: 7, length: 1, chamferRadius: 0))
                p.geometry?.firstMaterial = m
                p.position = v3(x, 3.5, z + s * (roadHalf + 2))
                scene.rootNode.addChildNode(p)
                addCollider(Box(minX: x - 0.6, maxX: x + 0.6, minZ: p.position.z - 0.6, maxZ: p.position.z + 0.6))
            }
            gantries.append((x, z, true))
        }
        let cams: [(CGFloat, CGFloat)] = [(120, 20), (-120, 160), (0, -150 + 190), (240, -100)]
        for (x, z) in cams {
            let pole = SCNNode(geometry: SCNCylinder(radius: 0.25, height: 6))
            pole.geometry?.firstMaterial = solid(rgb(0.4, 0.4, 0.4))
            pole.position = v3(x + roadHalf + 1.5, 3, z)
            scene.rootNode.addChildNode(pole)
            let box = SCNNode(geometry: SCNBox(width: 1.6, height: 1.2, length: 1.6, chamferRadius: 0.1))
            box.geometry?.firstMaterial = solid(rgb(0.9, 0.7, 0.1), emissive: rgb(0.4, 0.1, 0))
            box.position = v3(x + roadHalf + 1.5, 6.4, z)
            scene.rootNode.addChildNode(box)
            addCollider(Box(minX: x + roadHalf + 1, maxX: x + roadHalf + 2, minZ: z - 0.5, maxZ: z + 0.5))
            cameras.append((x, z))
        }
    }

    func buildOuterTrees() {
        for _ in 0..<140 {
            let x = CGFloat.random(in: -295...295), z = CGFloat.random(in: -295...290)
            if abs(x - 240) < 12 || abs(x + 240) < 12 { continue }
            // outside the grid only
            if x > -250 && x < 250 && z > -300 && z < 255 { continue }
            if blocked(x,z) || roadZs.contains(where:{ abs($0-z)<9 }) { continue }
            if Bool.random() { palm(x, z) } else { tree(x, z) }
        }
        for _ in 0..<60 {
            let x = CGFloat.random(in: -295...295), z = CGFloat.random(in: -295...(-100))
            if x > -150 && x < 150 { continue }
            if abs(x - 240) < 12 || abs(x + 240) < 12 { continue }
            if blocked(x,z) || roadZs.contains(where:{ abs($0-z)<9 }) { continue }
            if x < -150 && x > -240 && z > -230 && z < -110 { continue }
            if x > 150 && x < 235 && z > -130 && z < -60 { continue }
            if x > 150 && x < 235 && z > -265 && z < -195 { continue }
            palm(x, z)
        }
    }
}
