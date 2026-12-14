import AppKit
import SceneKit
import SpriteKit

func wrapAngle(_ a: CGFloat) -> CGFloat {
    var x = a
    while x > .pi { x -= 2 * .pi }
    while x < -.pi { x += 2 * .pi }
    return x
}

enum VKind { case taxi, civil, police }

final class Vehicle {
    let node: SCNNode
    var x: CGFloat, z: CGFloat, h: CGFloat
    var speed: CGFloat = 0
    let kind: VKind
    var route: [CGPoint] = []
    var ri = 0
    var cruise: CGFloat = 12
    var blockedT: CGFloat = 0
    var hitCooldown: CGFloat = 0
    var lightbar: [SCNNode] = []
    var chasing = false
    init(node: SCNNode, x: CGFloat, z: CGFloat, h: CGFloat, kind: VKind) {
        self.node = node; self.x = x; self.z = z; self.h = h; self.kind = kind
        sync()
    }
    func sync() {
        node.position = v3(x, 0, z)
        node.eulerAngles.y = h
    }
    var fwd: (CGFloat, CGFloat) { (sin(h), cos(h)) }
}

final class Pedestrian {
    let node: SCNNode
    var x: CGFloat, z: CGFloat
    var tx: CGFloat, tz: CGFloat
    var downT: CGFloat = 0
    let legs: [SCNNode]
    let arms: [SCNNode]
    var phase: CGFloat = .random(in: 0...6)
    init(node: SCNNode, legs: [SCNNode], arms: [SCNNode], x: CGFloat, z: CGFloat) {
        self.node = node; self.legs = legs; self.arms = arms
        self.x = x; self.z = z; tx = x; tz = z
    }
}

struct Landmark { let name: String; let x: CGFloat; let z: CGFloat }

final class Game: NSObject, SCNSceneRendererDelegate {
    let world: World
    let scene: SCNScene
    let view: SCNView
    let hud: HUD
    var keys = Set<UInt16>()
    var shift = false
    var started = false

    // player
    var px: CGFloat = -40, pz: CGFloat = -58, ph: CGFloat = .pi / 2
    var player: SCNNode
    var pLegs: [SCNNode] = [], pArms: [SCNNode] = []
    var car: Vehicle?
    var walkPhase: CGFloat = 0
    var money = 500
    var wanted = 0
    var heat: CGFloat = 0
    var bustT: CGFloat = 0

    // camera
    let camNode = SCNNode()
    var camYaw: CGFloat = .pi / 2
    var camPitch: CGFloat = 0.32
    var lastCamInput: CGFloat = 99
    var camDist: CGFloat = 11

    var vehicles: [Vehicle] = []
    var police: [Vehicle] = []
    var peds: [Pedestrian] = []
    var cash: [(node: SCNNode, x: CGFloat, z: CGFloat, respawn: CGFloat)] = []

    // time
    var tod: CGFloat = 17.7
    let sun = SCNNode()
    let ambient = SCNNode()
    var lastT: TimeInterval = 0

    // mission
    let landmarks: [Landmark] = [
        Landmark(name: "Merlion Park", x: -70, z: -55),
        Landmark(name: "Marina Bay Sands", x: 200, z: -43),
        Landmark(name: "Raffles Hotel", x: -123, z: 30),
        Landmark(name: "Chinatown", x: -123, z: 170),
        Landmark(name: "Tekka Hawker Centre", x: 3, z: 170),
        Landmark(name: "Tampines HDB", x: 237, z: 170),
        Landmark(name: "Supertree Grove", x: -237, z: -160),
        Landmark(name: "Singapore Flyer", x: 237, z: -230),
        Landmark(name: "Raffles Place", x: 0, z: 30),
    ]
    var pickup: Landmark?
    var drop: Landmark?
    var missionStage = 0   // 0 pickup, 1 dropoff
    var missionTime: CGFloat = 0
    var markerNode = SCNNode()
    var completed = 0
    var cameraCool: CGFloat = 0
    var erpInside = Set<Int>()
    var hornCool: CGFloat = 0

    init(view: SCNView, world: World, hud: HUD) {
        self.view = view; self.world = world; self.scene = world.scene; self.hud = hud
        player = SCNNode()
        super.init()
        setupLights()
        setupCamera()
        setupPlayer()
        spawnVehicles()
        spawnPeds()
        spawnCash()
        scene.rootNode.addChildNode(markerNode)
        newMission()
        view.scene = scene
        view.delegate = self
        view.pointOfView = camNode
        view.isPlaying = true
        view.preferredFramesPerSecond = 60
        view.antialiasingMode = .multisampling4X
        view.overlaySKScene = hud
        scene.fogColor = NSColor.gray
        scene.fogStartDistance = 160
        scene.fogEndDistance = 650
        applyTime()
    }

    // MARK: setup
    func setupLights() {
        let l = SCNLight()
        l.type = .directional
        l.castsShadow = true
        l.shadowMode = .forward
        l.shadowSampleCount = 4
        l.shadowRadius = 2
        l.shadowColor = NSColor(white: 0, alpha: 0.55)
        l.orthographicScale = 90
        l.zFar = 400
        l.zNear = 1
        sun.light = l
        scene.rootNode.addChildNode(sun)
        let a = SCNLight()
        a.type = .ambient
        ambient.light = a
        scene.rootNode.addChildNode(ambient)
    }

    func setupCamera() {
        let c = SCNCamera()
        c.fieldOfView = 62
        c.zNear = 0.5
        c.zFar = 1600
        c.wantsHDR = false
        camNode.camera = c
        scene.rootNode.addChildNode(camNode)
    }

    func humanoid(shirt: NSColor, pants: NSColor, skin: NSColor, hair: NSColor) -> (SCNNode, [SCNNode], [SCNNode]) {
        let root = SCNNode()
        let torso = SCNNode(geometry: SCNBox(width: 0.6, height: 0.8, length: 0.32, chamferRadius: 0.05))
        torso.geometry?.firstMaterial = solid(shirt)
        torso.position = v3(0, 1.4, 0)
        root.addChildNode(torso)
        let head = SCNNode(geometry: SCNSphere(radius: 0.19))
        head.geometry?.firstMaterial = solid(skin)
        head.position = v3(0, 2.0, 0)
        root.addChildNode(head)
        let hairN = SCNNode(geometry: SCNSphere(radius: 0.2))
        hairN.geometry?.firstMaterial = solid(hair)
        hairN.scale = v3(1, 0.6, 1)
        hairN.position = v3(0, 2.1, -0.02)
        root.addChildNode(hairN)
        var legs: [SCNNode] = [], arms: [SCNNode] = []
        for s: CGFloat in [-1, 1] {
            let leg = SCNNode(geometry: SCNBox(width: 0.25, height: 1.0, length: 0.27, chamferRadius: 0.04))
            leg.geometry?.firstMaterial = solid(pants)
            leg.pivot = SCNMatrix4MakeTranslation(0, 0.5, 0)
            leg.position = v3(s * 0.16, 1.0, 0)
            root.addChildNode(leg); legs.append(leg)
            let arm = SCNNode(geometry: SCNBox(width: 0.16, height: 0.8, length: 0.18, chamferRadius: 0.04))
            arm.geometry?.firstMaterial = solid(shirt)
            arm.pivot = SCNMatrix4MakeTranslation(0, 0.4, 0)
            arm.position = v3(s * 0.4, 1.75, 0)
            root.addChildNode(arm); arms.append(arm)
        }
        return (root, legs, arms)
    }

    func setupPlayer() {
        let (n, l, a) = humanoid(shirt: rgb(0.9, 0.35, 0.1), pants: rgb(0.12, 0.14, 0.25), skin: rgb(0.85, 0.65, 0.5), hair: rgb(0.05, 0.05, 0.05))
        player = n; pLegs = l; pArms = a
        scene.rootNode.addChildNode(player)
        player.position = v3(px, 0, pz)
    }

    func buildCar(color: NSColor, kind: VKind) -> (SCNNode, [SCNNode]) {
        let root = SCNNode()
        let bodyM = solid(color, shiny: true)
        let body = SCNNode(geometry: SCNBox(width: 1.9, height: 0.7, length: 4.4, chamferRadius: 0.2))
        body.geometry?.firstMaterial = bodyM
        body.position = v3(0, 0.7, 0)
        root.addChildNode(body)
        let glass = solid(rgb(0.08, 0.12, 0.18), shiny: true)
        let cabin = SCNNode(geometry: SCNBox(width: 1.7, height: 0.6, length: 2.3, chamferRadius: 0.25))
        cabin.geometry?.materials = [glass, glass, glass, glass, bodyM, bodyM]
        cabin.position = v3(0, 1.3, -0.2)
        root.addChildNode(cabin)
        let wm = solid(rgb(0.05, 0.05, 0.05))
        for sx: CGFloat in [-1, 1] { for sz: CGFloat in [-1, 1] {
            let w = SCNNode(geometry: SCNCylinder(radius: 0.38, height: 0.3))
            w.geometry?.firstMaterial = wm
            w.eulerAngles.z = .pi / 2
            w.position = v3(sx * 0.95, 0.38, sz * 1.4)
            root.addChildNode(w)
        } }
        let hl = solid(.black, emissive: rgb(1, 0.95, 0.7)); hl.emission.intensity = 0.8
        let tl = solid(.black, emissive: rgb(1, 0.1, 0.1)); tl.emission.intensity = 0.8
        for s: CGFloat in [-1, 1] {
            let a = SCNNode(geometry: SCNBox(width: 0.4, height: 0.2, length: 0.1, chamferRadius: 0))
            a.geometry?.firstMaterial = hl
            a.position = v3(s * 0.7, 0.8, 2.2)
            root.addChildNode(a)
            let b = SCNNode(geometry: SCNBox(width: 0.4, height: 0.2, length: 0.1, chamferRadius: 0))
            b.geometry?.firstMaterial = tl
            b.position = v3(s * 0.7, 0.8, -2.2)
            root.addChildNode(b)
        }
        var bars: [SCNNode] = []
        if kind == .taxi {
            let sign = SCNNode(geometry: SCNBox(width: 0.8, height: 0.25, length: 0.3, chamferRadius: 0.05))
            sign.geometry?.firstMaterial = solid(.white, emissive: rgb(0.9, 0.9, 0.6))
            sign.position = v3(0, 1.75, -0.2)
            root.addChildNode(sign)
        } else if kind == .police {
            let stripe = SCNNode(geometry: SCNBox(width: 1.92, height: 0.2, length: 4.42, chamferRadius: 0.05))
            stripe.geometry?.firstMaterial = solid(rgb(0.1, 0.25, 0.8))
            stripe.position = v3(0, 0.75, 0)
            root.addChildNode(stripe)
            for s: CGFloat in [-1, 1] {
                let b = SCNNode(geometry: SCNBox(width: 0.5, height: 0.2, length: 0.3, chamferRadius: 0))
                b.geometry?.firstMaterial = solid(s < 0 ? rgb(0.9, 0.1, 0.1) : rgb(0.1, 0.2, 1.0), emissive: s < 0 ? rgb(1, 0, 0) : rgb(0, 0.2, 1))
                b.position = v3(s * 0.3, 1.7, -0.2)
                root.addChildNode(b)
                bars.append(b)
            }
        }
        return (root, bars)
    }

    func addVehicle(_ x: CGFloat, _ z: CGFloat, _ h: CGFloat, kind: VKind, color: NSColor? = nil) -> Vehicle {
        let palette: [NSColor] = [rgb(0.95, 0.95, 0.95), rgb(0.7, 0.72, 0.75), rgb(0.1, 0.1, 0.12), rgb(0.15, 0.3, 0.7), rgb(0.7, 0.12, 0.12), rgb(0.2, 0.5, 0.35)]
        let col: NSColor
        switch kind {
        case .taxi: col = color ?? rgb(0.98, 0.78, 0.1)
        case .police: col = rgb(0.95, 0.96, 0.98)
        case .civil: col = color ?? palette.randomElement()!
        }
        let (n, bars) = buildCar(color: col, kind: kind)
        scene.rootNode.addChildNode(n)
        let v = Vehicle(node: n, x: x, z: z, h: h, kind: kind)
        v.lightbar = bars
        return v
    }

    func spawnVehicles() {
        // player's taxi
        let t = addVehicle(-30, -43.5, .pi / 2, kind: .taxi)
        vehicles.append(t)
        // parked cars
        let parked: [(CGFloat, CGFloat, CGFloat, VKind)] = [
            (-20, -52, 0, .civil), (10, -52, 0, .civil), (-100, -43.5, .pi / 2, .taxi), (110, -37, .pi / 2, .taxi),
            (3, 60, 0, .civil), (-120, 150, 0, .taxi), (0, 210, 0, .civil), (240, 80, 0, .civil),
        ]
        for (x, z, h, k) in parked { vehicles.append(addVehicle(x, z, h, kind: k)) }
        // traffic
        for i in 0..<26 { vehicles.append(makeTraffic(taxi: i % 4 == 0)) }
    }

    func loopRoute(i: Int, j: Int, clockwise: Bool) -> [CGPoint] {
        let xs = world.roadXs, zs = world.roadZs
        var pts = [CGPoint(x: xs[i], y: zs[j]), CGPoint(x: xs[i + 1], y: zs[j]), CGPoint(x: xs[i + 1], y: zs[j + 1]), CGPoint(x: xs[i], y: zs[j + 1])]
        if !clockwise { pts.reverse() }
        var out: [CGPoint] = []
        let off: CGFloat = 3.2
        for k in 0..<4 {
            let a = pts[k], b = pts[(k + 1) % 4]
            var dx = b.x - a.x, dz = b.y - a.y
            let l = (dx * dx + dz * dz).squareRoot()
            dx /= l; dz /= l
            let lx = dz, lz = -dx  // left of travel
            out.append(CGPoint(x: a.x + lx * off + dx * 9, y: a.y + lz * off + dz * 9))
            out.append(CGPoint(x: b.x + lx * off - dx * 9, y: b.y + lz * off - dz * 9))
        }
        return out
    }

    func makeTraffic(taxi: Bool) -> Vehicle {
        let i = Int.random(in: 0..<4), j = Int.random(in: 0..<2)
        let route = loopRoute(i: i, j: j, clockwise: Bool.random())
        let k = Int.random(in: 0..<route.count)
        let p = route[k], q = route[(k + 1) % route.count]
        let t = CGFloat.random(in: 0.1...0.9)
        let x = p.x + (q.x - p.x) * t, z = p.y + (q.y - p.y) * t
        let h = atan2(q.x - p.x, q.y - p.y)
        let v = addVehicle(x, z, h, kind: taxi ? .taxi : .civil)
        v.route = route
        v.ri = (k + 1) % route.count
        v.cruise = CGFloat.random(in: 9...15)
        v.speed = v.cruise
        return v
    }

    func spawnPeds() {
        let shirts: [NSColor] = [rgb(0.9, 0.9, 0.9), rgb(0.2, 0.5, 0.8), rgb(0.85, 0.3, 0.4), rgb(0.3, 0.7, 0.4), rgb(0.95, 0.8, 0.3), rgb(0.5, 0.3, 0.7)]
        let skins: [NSColor] = [rgb(0.85, 0.68, 0.52), rgb(0.78, 0.58, 0.42), rgb(0.6, 0.42, 0.3), rgb(0.9, 0.75, 0.62)]
        var tries = 0
        while peds.count < 70 && tries < 2000 {
            tries += 1
            let x = CGFloat.random(in: -280...280), z = CGFloat.random(in: -70...250)
            if world.blocked(x, z) { continue }
            let (n, l, a) = humanoid(shirt: shirts.randomElement()!, pants: [rgb(0.15, 0.15, 0.2), rgb(0.3, 0.3, 0.35), rgb(0.5, 0.4, 0.3)].randomElement()!, skin: skins.randomElement()!, hair: rgb(0.05, 0.04, 0.04))
            n.scale = v3(0.92, 0.92, 0.92)
            n.position = v3(x, 0, z)
            scene.rootNode.addChildNode(n)
            peds.append(Pedestrian(node: n, legs: l, arms: a, x: x, z: z))
        }
    }

    func spawnCash() {
        let m = solid(rgb(1, 0.82, 0.2), emissive: rgb(0.5, 0.35, 0), shiny: true)
        var tries = 0
        while cash.count < 30 && tries < 2000 {
            tries += 1
            let x = CGFloat.random(in: -280...280), z = CGFloat.random(in: -70...235)
            if world.blocked(x, z) { continue }
            let n = SCNNode(geometry: SCNCylinder(radius: 0.8, height: 0.15))
            n.geometry?.firstMaterial = m
            n.eulerAngles.x = .pi / 2
            n.position = v3(x, 1.3, z)
            n.runAction(.repeatForever(.rotateBy(x: 0, y: 0, z: .pi * 2, duration: 2)))
            scene.rootNode.addChildNode(n)
            cash.append((n, x, z, 0))
        }
    }

    // MARK: missions
    func newMission() {
        let here = CGPoint(x: car?.x ?? px, y: car?.z ?? pz)
        let sorted = landmarks.sorted { hypot($0.x - here.x, $0.z - here.y) < hypot($1.x - here.x, $1.z - here.y) }
        let p = sorted[min(1, completed == 0 ? 0 : Int.random(in: 0...2))]
        var d = landmarks.randomElement()!
        while d.name == p.name { d = landmarks.randomElement()! }
        pickup = p; drop = d; missionStage = 0
        let dist = hypot(d.x - p.x, d.z - p.z)
        missionTime = 45 + dist / 11
        setMarker(p, color: rgb(0.2, 0.7, 1.0))
        hud.toast("New fare: pick up at \(p.name)")
    }

    func setMarker(_ l: Landmark, color: NSColor) {
        markerNode.childNodes.forEach { $0.removeFromParentNode() }
        let beam = SCNNode(geometry: SCNCylinder(radius: 3.5, height: 80))
        let m = solid(color.withAlphaComponent(0.35), emissive: color)
        m.transparency = 0.5
        m.isDoubleSided = true
        m.writesToDepthBuffer = false
        beam.geometry?.firstMaterial = m
        beam.position = v3(0, 40, 0)
        markerNode.addChildNode(beam)
        let ring = SCNNode(geometry: SCNTorus(ringRadius: 5, pipeRadius: 0.25))
        ring.geometry?.firstMaterial = solid(color, emissive: color)
        ring.position = v3(0, 0.3, 0)
        markerNode.addChildNode(ring)
        markerNode.position = v3(l.x, 0, l.z)
    }

    var target: Landmark? { missionStage == 0 ? pickup : drop }

    func updateMission(_ dt: CGFloat) {
        guard let t = target else { return }
        missionTime -= dt
        let cx = car?.x ?? px, cz = car?.z ?? pz
        if hypot(cx - t.x, cz - t.z) < 7 && car != nil {
            if missionStage == 0 {
                missionStage = 1
                setMarker(drop!, color: rgb(1, 0.85, 0.15))
                hud.toast("Passenger aboard. Drop off at \(drop!.name)")
                NSSound(named: NSSound.Name("Pop"))?.play()
            } else {
                let dist = hypot(drop!.x - pickup!.x, drop!.z - pickup!.z)
                let bonus = Int(max(0, missionTime) * 2)
                let fare = 80 + Int(dist * 0.6) + bonus
                money += fare
                completed += 1
                hud.toast("Fare complete: +$\(fare)")
                NSSound(named: NSSound.Name("Glass"))?.play()
                newMission()
            }
        } else if missionTime < 0 && missionStage == 1 {
            hud.toast("Too slow! Passenger got out. -$50")
            money = max(0, money - 50)
            newMission()
        } else if missionTime < 0 {
            newMission()
        }
        markerNode.childNodes.last?.eulerAngles.y += dt
    }

    // MARK: input
    func keyDown(_ code: UInt16) {
        if !started {
            if code == 36 || code == 49 { started = true; hud.hideTitle() }
            return
        }
        keys.insert(code)
        if code == 3 { toggleVehicle() }
        if code == 4 && hornCool <= 0 { NSSound(named: NSSound.Name("Funk"))?.play(); hornCool = 0.6 }
        if code == 15 { respawn(msg: nil) }
    }
    func keyUp(_ code: UInt16) { keys.remove(code) }
    func down(_ c: UInt16) -> Bool { keys.contains(c) }

    func mouseDrag(dx: CGFloat, dy: CGFloat) {
        camYaw -= dx * 0.006
        camPitch = min(0.9, max(0.05, camPitch + dy * 0.004))
        lastCamInput = 0
    }

    func toggleVehicle() {
        if let c = car {
            // exit
            let rx = -cos(c.h), rz = sin(c.h)
            px = c.x + rx * 3; pz = c.z + rz * 3
            _ = world.push(&px, &pz, r: 0.5)
            ph = c.h
            player.isHidden = false
            c.speed = 0
            car = nil
        } else {
            var best: Vehicle?
            var bd: CGFloat = 5
            for v in vehicles {
                let d = hypot(v.x - px, v.z - pz)
                if d < bd { bd = d; best = v }
            }
            if let v = best {
                if !v.route.isEmpty {
                    v.route = []
                    raiseWanted(1, "Carjacking!")
                }
                car = v
                player.isHidden = true
                v.speed = 0
            }
        }
    }

    func raiseWanted(_ n: Int, _ msg: String) {
        if wanted < n { wanted = n }
        heat = 25
        hud.toast(msg)
    }

    func respawn(msg: String?) {
        if let c = car { c.speed = 0; c.x = -30; c.z = -43.5; c.h = .pi / 2; c.sync() }
        else { px = -40; pz = -58 }
        if let m = msg { hud.toast(m) }
    }

    // MARK: time of day
    func applyTime() {
        let e = sin((tod - 6) / 24 * 2 * .pi)    // -1..1, sun elevation
        let day = max(0, e)
        let dusk = max(0, 1 - abs(e) * 5)
        let night: CGFloat = min(1, max(0, 1 - (e + 0.1) * 5))
        let skyDay = rgb(0.45, 0.72, 0.95), skyNight = rgb(0.02, 0.03, 0.09), skyDusk = rgb(1.0, 0.5, 0.3)
        func mix(_ a: NSColor, _ b: NSColor, _ t: CGFloat) -> NSColor {
            let t = min(1, max(0, t))
            return rgb(a.redComponent * (1 - t) + b.redComponent * t, a.greenComponent * (1 - t) + b.greenComponent * t, a.blueComponent * (1 - t) + b.blueComponent * t)
        }
        var sky = mix(skyNight, skyDay, min(1, max(0, (e + 0.15) * 3)))
        sky = mix(sky, skyDusk, dusk * 0.8)
        scene.background.contents = sky
        scene.fogColor = sky
        sun.light?.intensity = 60 + 1300 * day
        sun.light?.color = mix(rgb(1, 1, 1), rgb(1, 0.6, 0.35), dusk)
        ambient.light?.intensity = 420 + 450 * day
        ambient.light?.color = mix(rgb(0.45, 0.5, 0.8), rgb(1, 1, 1), day)
        // sun direction: east->west arc
        let az = (tod - 6) / 12 * .pi
        let elev = max(0.12, e) * 1.2
        sun.eulerAngles = v3(-elev, -az + .pi / 2, 0)
        for m in world.nightMaterials { m.emission.intensity = night * 1.0 }
    }

    // MARK: main loop
    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        let dt = lastT == 0 ? 0.016 : CGFloat(min(0.05, time - lastT))
        lastT = time
        if !started {
            camYaw += dt * 0.15
            camPitch = 0.25
            placeCamera(dt, title: true)
            return
        }
        tod += dt * 0.03
        if tod >= 24 { tod -= 24 }
        applyTime()
        hornCool -= dt
        lastCamInput += dt
        cameraCool -= dt

        updatePlayer(dt)
        updateTraffic(dt)
        updatePeds(dt)
        updatePolice(dt)
        updatePickups(dt)
        updateMission(dt)
        updateGantries()
        placeCamera(dt, title: false)

        // sun follows player for shadow coverage
        let fx = car?.x ?? px, fz = car?.z ?? pz
        let dir = v3(-sin(sun.eulerAngles.y) * cos(sun.eulerAngles.x), 0, 0)
        _ = dir
        let back = sun.presentation.worldFront
        sun.position = v3(fx - back.x * 150, -back.y * 150, fz - back.z * 150)

        hud.update(game: self)
    }

    func placeCamera(_ dt: CGFloat, title: Bool) {
        let tx: CGFloat, tz: CGFloat, ty: CGFloat
        if title { tx = -70; tz = -60; ty = 12 } else {
            tx = car?.x ?? px; tz = car?.z ?? pz; ty = car != nil ? 1.5 : 1.8
        }
        if let c = car, lastCamInput > 1.5, !title {
            let d = wrapAngle(c.h - camYaw)
            camYaw += d * min(1, dt * (1.5 + abs(c.speed) * 0.05))
        }
        let dist = title ? 50 : (car != nil ? 13 + abs(car!.speed) * 0.12 : 8.5)
        camDist += (dist - camDist) * min(1, dt * 4)
        let horiz = cos(camPitch) * camDist
        let cx = tx - sin(camYaw) * horiz
        let cz = tz - cos(camYaw) * horiz
        let cy = ty + sin(camPitch) * camDist + 1.0
        camNode.position = v3(cx, cy, cz)
        camNode.look(at: v3(tx, ty + 0.5, tz), up: v3(0, 1, 0), localFront: v3(0, 0, -1))
    }

    func updatePlayer(_ dt: CGFloat) {
        // camera rotate by keys
        if down(12) || down(123) { camYaw += 1.8 * dt; lastCamInput = 0 }
        if down(14) || down(124) { camYaw -= 1.8 * dt; lastCamInput = 0 }

        if let c = car {
            driveVehicle(c, dt)
            px = c.x; pz = c.z
            player.position = v3(c.x, -50, c.z)
        } else {
            var fwd: CGFloat = 0, str: CGFloat = 0
            if down(13) || down(126) { fwd += 1 }
            if down(1) || down(125) { fwd -= 1 }
            if down(2) { str += 1 }
            if down(0) { str -= 1 }
            let moving = fwd != 0 || str != 0
            if moving {
                let fx = sin(camYaw), fz = cos(camYaw)
                let rx = -cos(camYaw), rz = sin(camYaw)
                var mx = fx * fwd + rx * str, mz = fz * fwd + rz * str
                let l = hypot(mx, mz); mx /= l; mz /= l
                let spd: CGFloat = shift ? 10.5 : 5.6
                px += mx * spd * dt
                pz += mz * spd * dt
                let th = atan2(mx, mz)
                ph += wrapAngle(th - ph) * min(1, dt * 12)
                walkPhase += dt * (shift ? 14 : 9)
            }
            _ = world.push(&px, &pz, r: 0.5)
            player.position = v3(px, 0, pz)
            player.eulerAngles.y = ph
            let sw = moving ? sin(walkPhase) * 0.8 : 0
            pLegs[0].eulerAngles.x = sw; pLegs[1].eulerAngles.x = -sw
            pArms[0].eulerAngles.x = -sw; pArms[1].eulerAngles.x = sw
        }
    }

    func driveVehicle(_ c: Vehicle, _ dt: CGFloat) {
        var thr: CGFloat = 0
        if down(13) || down(126) { thr += 1 }
        if down(1) || down(125) { thr -= 1 }
        var steer: CGFloat = 0
        if down(0) { steer += 1 }
        if down(2) { steer -= 1 }
        let brake = down(49)
        let maxSpeed: CGFloat = c.kind == .taxi ? 36 : 38
        if thr > 0 {
            c.speed += (c.speed < 0 ? 40 : 20) * dt
        } else if thr < 0 {
            c.speed -= (c.speed > 0 ? 34 : 12) * dt
        } else {
            let drag: CGFloat = 7 * dt
            if abs(c.speed) < drag { c.speed = 0 } else { c.speed -= drag * (c.speed > 0 ? 1 : -1) }
        }
        if brake {
            let d: CGFloat = 45 * dt
            if abs(c.speed) < d { c.speed = 0 } else { c.speed -= d * (c.speed > 0 ? 1 : -1) }
        }
        c.speed = min(maxSpeed, max(-10, c.speed))
        let grip = min(1, abs(c.speed) / 6)
        let rate: CGFloat = 1.7 - min(1.0, abs(c.speed) / 50)
        c.h += steer * rate * grip * dt * (c.speed >= 0 ? 1 : -1) * (brake ? 1.4 : 1)
        moveVehicle(c, dt, isPlayer: true)
    }

    func moveVehicle(_ c: Vehicle, _ dt: CGFloat, isPlayer: Bool) {
        let f = c.fwd
        c.x += f.0 * c.speed * dt
        c.z += f.1 * c.speed * dt
        // collision: two circles
        for off: CGFloat in [1.35, -1.35] {
            var ox = c.x + f.0 * off, oz = c.z + f.1 * off
            let bx = ox, bz = oz
            if world.push(&ox, &oz, r: 1.05) {
                c.x += ox - bx; c.z += oz - bz
                if abs(c.speed) > 8 && isPlayer && c.hitCooldown <= 0 {
                    c.hitCooldown = 0.5
                    NSSound(named: NSSound.Name("Basso"))?.play()
                }
                c.speed *= 0.6
            }
        }
        c.hitCooldown -= dt
        // vehicle vs vehicle
        for o in vehicles + police where o !== c {
            let dx = c.x - o.x, dz = c.z - o.z
            let d = hypot(dx, dz)
            if d < 3.0 && d > 0.01 {
                let push = (3.0 - d) / 2
                c.x += dx / d * push; c.z += dz / d * push
                o.x -= dx / d * push; o.z -= dz / d * push
                if isPlayer && abs(c.speed) > 5 {
                    if o.kind == .police { raiseWanted(max(wanted, 2), "Rammed a police car!") }
                    else if wanted < 1 && o.hitCooldown <= 0 { raiseWanted(1, "Reckless driving!") }
                    o.hitCooldown = 1.5
                    o.speed = 0
                    c.speed *= 0.5
                }
            }
        }
        c.sync()
    }

    func updateTraffic(_ dt: CGFloat) {
        for v in vehicles where v !== car && !v.route.isEmpty {
            let t = v.route[v.ri]
            let dx = t.x - v.x, dz = t.y - v.z
            if hypot(dx, dz) < 4 { v.ri = (v.ri + 1) % v.route.count }
            let want = atan2(dx, dz)
            v.h += wrapAngle(want - v.h) * min(1, dt * 2.6)
            // look ahead
            var blocked = false
            let f = v.fwd
            for o in vehicles + police where o !== v {
                let ox = o.x - v.x, oz = o.z - v.z
                let along = ox * f.0 + oz * f.1
                let side = abs(ox * f.1 - oz * f.0)
                if along > 0 && along < 11 && side < 2.6 { blocked = true; break }
            }
            if !blocked {
                for p in peds where p.downT <= 0 {
                    let ox = p.x - v.x, oz = p.z - v.z
                    let along = ox * f.0 + oz * f.1
                    let side = abs(ox * f.1 - oz * f.0)
                    if along > 0 && along < 8 && side < 2.0 { blocked = true; break }
                }
            }
            if v.hitCooldown > 0 { blocked = true; v.hitCooldown -= dt }
            if blocked { v.speed = max(0, v.speed - 30 * dt); v.blockedT += dt } else { v.speed = min(v.cruise, v.speed + 8 * dt); v.blockedT = 0 }
            if v.blockedT > 8 { v.blockedT = 0; v.speed = 3 }
            v.x += f.0 * v.speed * dt
            v.z += f.1 * v.speed * dt
            v.sync()
        }
    }

    func updatePeds(_ dt: CGFloat) {
        let carSpeed = abs(car?.speed ?? 0)
        for p in peds {
            if p.downT > 0 {
                p.downT -= dt
                p.node.eulerAngles.x = min(.pi / 2, p.node.eulerAngles.x + dt * 6)
                p.node.position.y = 0.2
                if p.downT <= 0 { respawnPed(p) }
                continue
            }
            if hypot(p.tx - p.x, p.tz - p.z) < 1 || Int.random(in: 0..<400) == 0 {
                p.tx = p.x + CGFloat.random(in: -25...25)
                p.tz = p.z + CGFloat.random(in: -25...25)
            }
            let dx = p.tx - p.x, dz = p.tz - p.z
            let l = hypot(dx, dz)
            if l > 0.1 {
                var nx = p.x + dx / l * 1.9 * dt, nz = p.z + dz / l * 1.9 * dt
                _ = world.push(&nx, &nz, r: 0.4)
                p.x = nx; p.z = nz
                p.node.eulerAngles.y = atan2(dx, dz)
                p.phase += dt * 6
                let sw = sin(p.phase) * 0.6
                p.legs[0].eulerAngles.x = sw; p.legs[1].eulerAngles.x = -sw
                p.arms[0].eulerAngles.x = -sw; p.arms[1].eulerAngles.x = sw
            }
            p.node.position = v3(p.x, 0, p.z)
            if let c = car, carSpeed > 7 {
                if hypot(c.x - p.x, c.z - p.z) < 2.4 {
                    p.downT = 2.5
                    raiseWanted(1, "Jaywalker hit! Singapore is a fine city. -$200")
                    money = max(0, money - 200)
                }
            }
            // flee from nearby fast cars
            for v in vehicles where v !== car && v.speed > 6 && hypot(v.x - p.x, v.z - p.z) < 3 {
                p.tx = p.x + CGFloat.random(in: -10...10); p.tz = p.z + CGFloat.random(in: -10...10)
            }
        }
    }

    func respawnPed(_ p: Pedestrian) {
        for _ in 0..<50 {
            let x = CGFloat.random(in: -280...280), z = CGFloat.random(in: -70...250)
            if !world.blocked(x, z) && hypot(x - px, z - pz) > 40 {
                p.x = x; p.z = z; p.tx = x; p.tz = z
                p.node.eulerAngles.x = 0
                p.node.position = v3(x, 0, z)
                return
            }
        }
        p.downT = 1
    }

    func updatePolice(_ dt: CGFloat) {
        // heat decay
        if wanted > 0 {
            heat -= dt
            if heat <= 0 {
                wanted -= 1
                heat = wanted > 0 ? 20 : 0
                if wanted == 0 { hud.toast("Wanted level cleared") }
            }
        }
        let tx = car?.x ?? px, tz = car?.z ?? pz
        let desired = wanted == 0 ? 0 : min(4, wanted + 1)
        while police.count < desired {
            // spawn on a road away from player
            var sx = tx, sz = tz
            for _ in 0..<30 {
                let ang = CGFloat.random(in: 0...(2 * .pi))
                let cx = tx + sin(ang) * 130, cz = tz + cos(ang) * 130
                let rx = world.roadXs.min { abs($0 - cx) < abs($1 - cx) }!
                let rz = world.roadZs.min { abs($0 - cz) < abs($1 - cz) }!
                let cand = abs(rx - cx) < abs(rz - cz) ? (rx, min(250, max(-35, cz))) : (min(290, max(-290, cx)), rz)
                if hypot(cand.0 - tx, cand.1 - tz) > 90 && !world.blocked(cand.0, cand.1) { sx = cand.0; sz = cand.1; break }
            }
            let p = addVehicle(sx, sz, 0, kind: .police)
            p.chasing = true
            police.append(p)
        }
        while police.count > desired || (wanted == 0 && !police.isEmpty) {
            guard let p = police.popLast() else { break }
            p.node.removeFromParentNode()
        }
        var near = false
        let flash = Int(lastT * 6) % 2 == 0
        for p in police {
            let dx = tx - p.x, dz = tz - p.z
            let d = hypot(dx, dz)
            p.h += wrapAngle(atan2(dx, dz) - p.h) * min(1, dt * 3)
            let top: CGFloat = 20 + CGFloat(wanted) * 3
            if p.hitCooldown > 0 { p.hitCooldown -= dt; p.speed = max(0, p.speed - 20 * dt) }
            else { p.speed = min(d < 12 ? top * 0.5 : top, p.speed + 14 * dt) }
            moveVehicle(p, dt, isPlayer: false)
            p.lightbar[0].geometry?.firstMaterial?.emission.intensity = flash ? 1 : 0.1
            p.lightbar[1].geometry?.firstMaterial?.emission.intensity = flash ? 0.1 : 1
            if d < 9 { near = true }
            if d > 260 { p.x = tx + (dx > 0 ? -150 : 150); p.z = tz }
        }
        if near && wanted > 0 {
            let slow = (car?.speed ?? 0)
            if abs(slow) < 6 { bustT += dt } else { bustT = max(0, bustT - dt) }
            if bustT > 3 {
                bustT = 0
                let fine = min(money, 150 + money / 10)
                money -= fine
                wanted = 0; heat = 0
                respawn(msg: "BUSTED! Fined $\(fine). Back to Merlion Park.")
                if car != nil { toggleVehicle() }
                px = -40; pz = -58
            }
        } else { bustT = max(0, bustT - dt) }
    }

    func updatePickups(_ dt: CGFloat) {
        let tx = car?.x ?? px, tz = car?.z ?? pz
        for i in cash.indices {
            if cash[i].respawn > 0 {
                cash[i].respawn -= dt
                if cash[i].respawn <= 0 { cash[i].node.isHidden = false }
                continue
            }
            if hypot(cash[i].x - tx, cash[i].z - tz) < 2.2 {
                cash[i].node.isHidden = true
                cash[i].respawn = 45
                money += 50
                hud.toast("+$50 (kopi money)")
                NSSound(named: NSSound.Name("Tink"))?.play()
            }
        }
    }

    func updateGantries() {
        guard let c = car else { erpInside.removeAll(); return }
        for (i, g) in world.gantries.enumerated() {
            let inside = abs(c.x - g.x) < 2.5 && abs(c.z - g.z) < roadHalfW
            if inside && !erpInside.contains(i) {
                erpInside.insert(i)
                if abs(c.speed) > 2 {
                    let fee = 2
                    money = max(0, money - fee)
                    hud.toast("ERP gantry: charged $\(fee).00")
                    NSSound(named: NSSound.Name("Morse"))?.play()
                }
            } else if !inside { erpInside.remove(i) }
        }
        if cameraCool <= 0 {
            for cam in world.cameras where abs(c.z - cam.z) < 3 && abs(c.x - cam.x) < 10 {
                cameraCool = 6
                if c.speed > 22 {
                    money = max(0, money - 150)
                    hud.toast("Speed camera! Fined $150")
                    hud.flash()
                }
            }
        }
    }
    var roadHalfW: CGFloat { world.roadHalf }

    var districtName: String {
        let x = car?.x ?? px, z = car?.z ?? pz
        if z < -40 {
            if x < -150 { return "Gardens by the Bay" }
            if x > 150 { return "Marina Bay Sands" }
            return "Marina Bay"
        }
        if z < 100 {
            if x < -120 { return "Raffles / Chinatown" }
            if x < 120 { return "Raffles Place CBD" }
            return "Kallang"
        }
        if z < 240 {
            if x < -120 { return "Tanjong Pagar" }
            if x < 0 { return "Botanic Gardens" }
            if x < 120 { return "Tekka / Geylang" }
            return "Tampines"
        }
        return "Jurong"
    }

    var clockString: String {
        let h = Int(tod) % 24
        let m = Int((tod - floor(tod)) * 60)
        return String(format: "%02d:%02d", h, m)
    }
}
