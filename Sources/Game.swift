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
    var hitCooldown: CGFloat = 0
    var lightbar: [SCNNode] = []
    var steering: CGFloat = 0
    var slip: CGFloat = 0
    var braking = false
    var roll: CGFloat = 0
    var pitch: CGFloat = 0
    var rotation: CGFloat = 0
    lazy var wheels = node.childNodes.filter { $0.name == "front" || $0.name == "rear" }
    lazy var body = node.childNode(withName:"suspension",recursively:false)
    lazy var tail = body?.childNode(withName:"tail",recursively:false)?.geometry?.firstMaterial
    lazy var head = body?.childNode(withName:"head",recursively:false)?.geometry?.firstMaterial

    func animate(_ dt: CGFloat, night: CGFloat) {
        rotation = wrapAngle(rotation+speed*dt/0.345)
        for w in wheels {
            if w.name == "front" { w.eulerAngles.y = steering }
            w.childNodes.first?.eulerAngles.x = rotation
        }
        body?.eulerAngles = v3(pitch,0,roll)
        tail?.emission.intensity = braking ? 1.55 : 0.09 + night*0.48
        head?.emission.intensity = night*1.25
    }
    init(node: SCNNode, x: CGFloat, z: CGFloat, h: CGFloat, kind: VKind) {
        self.node = node; self.x = x; self.z = z; self.h = h; self.kind = kind
        sync()
    }
    func sync() {
        node.position = v3(x, 0.055, z)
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
    var paused = false
    var hood = false
    var muted = false
    var audio: CityAudio?
    var frames = 0
    lazy var navigation = Navigation(world)
    enum Input {
        case press(UInt16), release(UInt16), shift(Bool), drag(CGFloat,CGFloat), deactivate
    }
    private let inputLock = NSLock()
    private var inputQueue: [Input] = []

    func enqueue(_ event: Input) {
        inputLock.lock()
        inputQueue.append(event)
        inputLock.unlock()
    }

    func readControls() {
        inputLock.lock()
        let events = inputQueue
        inputQueue.removeAll(keepingCapacity:true)
        inputLock.unlock()
        for event in events {
            switch event {
            case let .press(code): keyDown(code)
            case let .release(code): keyUp(code)
            case let .shift(value): shift = value
            case let .drag(dx,dy): if !paused && started { mouseDrag(dx:dx,dy:dy) }
            case .deactivate:
                keys.removeAll(); shift = false
                if started { paused = true }
            }
        }
    }

    // player
    var px: CGFloat = -99, pz: CGFloat = -48.8, ph: CGFloat = .pi / 2
    var player: SCNNode
    var pLegs: [SCNNode] = [], pArms: [SCNNode] = []
    var car: Vehicle?
    var gait: CGFloat = 0
    var walkPhase: CGFloat = 0
    var money = 500
    var wanted = 0
    var heat: CGFloat = 0
    var bustT: CGFloat = 0

    // camera
    let camNode = SCNNode()
    var camYaw: CGFloat = 1.24
    var camPitch: CGFloat = 0.105
    var lastCamInput: CGFloat = 99
    var camDist: CGFloat = 6.4

    var trafficTime: CGFloat = 0
    var vehicles: [Vehicle] = []
    var police: [Vehicle] = []
    var peds: [Pedestrian] = []
    var cash: [(node: SCNNode, x: CGFloat, z: CGFloat, respawn: CGFloat)] = []

    // time
    var tod: CGFloat = 18.35
    let sun = SCNNode()
    let ambient = SCNNode()
    var lastT: TimeInterval = 0

    // mission
    let landmarks: [Landmark] = [
        Landmark(name: "Merlion Park", x: -70, z: -44.5),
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
        scene.fogColor = NSColor.gray
        scene.fogStartDistance = 48
        scene.fogEndDistance = 605
        scene.fogDensityExponent = 1.65
        applyTime()
    }

    func beginRendering() {
        view.preferredFramesPerSecond = 60
        view.antialiasingMode = .multisampling2X
        view.pointOfView = camNode
        view.overlaySKScene = hud
        view.scene = scene
        view.delegate = self
        view.isPlaying = true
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
        l.orthographicScale = 55
        l.shadowMapSize = CGSize(width: 2048, height: 2048)
        l.shadowBias = 0.035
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
        c.fieldOfView = 54
        c.zNear = 0.14
        c.zFar = 1600
        c.wantsHDR = false
        camNode.camera = c
        scene.rootNode.addChildNode(camNode)
    }

    func setupPlayer() {
        let (n, l, a) = humanoid(shirt: rgb(0.76, 0.26, 0.115), pants: rgb(0.12, 0.14, 0.25), skin: rgb(0.85, 0.65, 0.5), hair: rgb(0.05, 0.05, 0.05),lead:true)
        player = n; pLegs = l; pArms = a
        scene.rootNode.addChildNode(player)
        player.position = v3(px, 0, pz)
    }

    let motors = MotorPool()
    let beams = Headlights()

    func addVehicle(_ x: CGFloat, _ z: CGFloat, _ h: CGFloat, kind: VKind, color: NSColor? = nil) -> Vehicle {
        let palette: [NSColor] = [rgb(0.95, 0.95, 0.95), rgb(0.7, 0.72, 0.75), rgb(0.1, 0.1, 0.12), rgb(0.15, 0.3, 0.7), rgb(0.7, 0.12, 0.12), rgb(0.2, 0.5, 0.35)]
        let col: NSColor
        switch kind {
        case .taxi: col = color ?? rgb(0.98, 0.78, 0.1)
        case .police: col = rgb(0.95, 0.96, 0.98)
        case .civil: col = color ?? palette.randomElement()!
        }
        let (n, bars) = motors.build(col,kind)
        scene.rootNode.addChildNode(n)
        let v = Vehicle(node: n, x: x, z: z, h: h, kind: kind)
        v.lightbar = bars
        return v
    }

    func spawnVehicles() {
        // player's taxi
        let t = addVehicle(-98, -45.2, .pi / 2, kind: .taxi)
        vehicles.append(t)
        // parked cars
        let parked: [(CGFloat, CGFloat, CGFloat, VKind)] = [
            (-23, -49, .pi/2, .civil), (15, -49, .pi/2, .civil), (-145, -49, .pi/2, .taxi), (92, -49, .pi/2, .taxi),
            (8.8, 60, 0, .civil), (-111.2, 150, 0, .taxi), (8.8, 210, 0, .civil), (248.8, 80, 0, .civil),
        ]
        for (x, z, h, k) in parked { vehicles.append(addVehicle(x, z, h, kind: k)) }
        // traffic
        for i in 0..<32 { if let v = makeTraffic(taxi:i%4==0) { vehicles.append(v) } }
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

    func sidewalk(_ x: CGFloat,_ z: CGFloat) -> Bool {
        if world.blocked(x,z) || world.roadZs.contains(where:{ abs(z-$0)<8.3 }) { return false }
        if world.roadXs.contains(where:{ abs(x-$0)<8.3 && (z > -40 || abs($0)==240) }) { return false }
        return true
    }

    func spawnPeds() {
        let shirts: [NSColor] = [rgb(0.9, 0.9, 0.9), rgb(0.2, 0.5, 0.8), rgb(0.85, 0.3, 0.4), rgb(0.3, 0.7, 0.4), rgb(0.95, 0.8, 0.3), rgb(0.5, 0.3, 0.7)]
        let skins: [NSColor] = [rgb(0.85, 0.68, 0.52), rgb(0.78, 0.58, 0.42), rgb(0.6, 0.42, 0.3), rgb(0.9, 0.75, 0.62)]
        var tries = 0
        while peds.count < 70 && tries < 2000 {
            tries += 1
            let x = CGFloat.random(in: -280...280), z = CGFloat.random(in: -70...250)
            if !sidewalk(x,z) || hypot(px-x,pz-z)<6 { continue }
            let (n, l, a) = humanoid(shirt: shirts.randomElement()!, pants: [rgb(0.15, 0.15, 0.2), rgb(0.3, 0.3, 0.35), rgb(0.5, 0.4, 0.3)].randomElement()!, skin: skins.randomElement()!, hair: rgb(0.05, 0.04, 0.04))
            let scale = CGFloat.random(in:0.9...1.05)
            n.scale = v3(scale,scale,scale)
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
            if !sidewalk(x,z) || hypot(px-x,pz-z)<6 { continue }
            let n = SCNNode(geometry: SCNCylinder(radius: 0.235, height: 0.04))
            n.geometry?.firstMaterial = m
            n.eulerAngles.x = .pi / 2
            n.position = v3(x, 0.72, z)
            n.runAction(.repeatForever(.rotateBy(x: 0, y: 0, z: .pi * 2, duration: 2)))
            scene.rootNode.addChildNode(n)
            cash.append((n, x, z, 0))
        }
    }

    // MARK: missions
    func newMission() {
        let here = CGPoint(x: car?.x ?? px, y: car?.z ?? pz)
        let sorted = landmarks.sorted { hypot($0.x - here.x, $0.z - here.y) < hypot($1.x - here.x, $1.z - here.y) }
        let p = completed == 0 ? landmarks[0] : sorted[Int.random(in:1...2)]
        var d = completed == 0 ? landmarks[1] : landmarks.randomElement()!
        while d.name == p.name { d = landmarks.randomElement()! }
        pickup = p; drop = d; missionStage = 0
        let dist = hypot(d.x - p.x, d.z - p.z)
        missionTime = 45 + dist / 11
        setMarker(p, color: rgb(0.2, 0.7, 1.0))

    }

    func setMarker(_ l: Landmark, color: NSColor) {
        markerNode.childNodes.forEach { $0.removeFromParentNode() }
        let ring = SCNNode(geometry: SCNTorus(ringRadius: 3.1, pipeRadius: 0.045))
        ring.geometry?.firstMaterial = solid(color, emissive: color)
        ring.position = v3(0, 0.134, 0)
        markerNode.addChildNode(ring)
        markerNode.position = v3(l.x, 0, l.z)
    }

    var target: Landmark? { missionStage == 0 ? pickup : drop }

    func updateMission(_ dt: CGFloat) {
        guard let t = target else { return }
        if car != nil || missionStage == 1 { missionTime -= dt }
        let cx = car?.x ?? px, cz = car?.z ?? pz
        if hypot(cx - t.x, cz - t.z) < 6 && car != nil && abs(car!.speed) < 1.5 {
            if missionStage == 0 {
                missionStage = 1
                setMarker(drop!, color: rgb(1, 0.85, 0.15))
                hud.toast("Passenger aboard. Drop off at \(drop!.name)")
                chime("Pop")
            } else {
                let dist = hypot(drop!.x - pickup!.x, drop!.z - pickup!.z)
                let bonus = Int(max(0, missionTime) * 2)
                let fare = 80 + Int(dist * 0.6) + bonus
                money += fare
                completed += 1
                hud.toast("Fare complete: +$\(fare)")
                chime("Glass")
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
            if code == 36 || code == 49 { started = true; hud.hideTitle(); hud.toastT = 0 }
            return
        }
        if code == 53 {
            paused.toggle()
            keys.removeAll()
            return
        }
        guard !paused else { return }
        keys.insert(code)
        if code == 8 { hood.toggle(); hud.toast(hood ? "Hood camera" : "Chase camera") }
        if code == 46 { muted.toggle(); hud.toast(muted ? "Sound off" : "Sound on") }
        if code == 35 {
            world.weather.raining.toggle()
            hud.toast(world.weather.raining ? "Rain  ·  Allow extra braking distance" : "Rain clearing")
        }
        if code == 17 {
            tod = tod < 7 ? 8 : (tod < 12 ? 12 : (tod < 18 ? 18.35 : (tod < 19.5 ? 21 : 6.75)))
            applyTime()
            hud.toast("Local time   "+clockString)
        }
        if code == 3 { toggleVehicle() }
        if code == 4 && !muted && hornCool <= 0 { hornCool = 0.6 }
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
            guard abs(c.speed) < 2 else { hud.toast("Stop before getting out"); return }
            c.slip = 0; c.steering = 0; c.roll = 0; c.pitch = 0; c.braking = false
            let rx = cos(c.h), rz = -sin(c.h)
            px = c.x + rx * 3; pz = c.z + rz * 3
            _ = world.push(&px, &pz, r: 0.5)
            ph = c.h
            player.isHidden = false
            c.speed = 0
            car = nil
        } else {
            var best: Vehicle?
            var bd: CGFloat = 5
            for v in vehicles where abs(v.speed) < 2 {
                let d = hypot(v.x - px, v.z - pz)
                if d < bd { bd = d; best = v }
            }
            if let v = best {
                if !v.route.isEmpty {
                    v.route = []
                    raiseWanted(1, "Carjacking!")
                }
                car = v
                camYaw = v.h; lastCamInput = 99
                player.isHidden = true
                v.speed = 0
            }
        }
    }

    func chime(_ name: String) {
        guard !muted, audio != nil else { return }
        DispatchQueue.main.async { NSSound(named:NSSound.Name(name))?.play() }
    }

    func raiseWanted(_ n: Int, _ msg: String) {
        if wanted < n { wanted = n }
        heat = 25
        hud.toast(msg)
    }

    func respawn(msg: String?) {
        if let c = car { c.speed = 0; c.x = -98; c.z = -45.2; c.steering = 0; c.slip = 0; c.roll = 0; c.pitch = 0; c.h = .pi / 2; c.sync() }
        else { px = -99; pz = -48.8 }
        if let m = msg { hud.toast(m) }
    }

    // MARK: time of day
    func applyTime() {
        world.atmosphere.update(tod, world, sun, ambient)
    }

    // MARK: main loop
    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        let dt = lastT == 0 ? 0.016 : CGFloat(max(0,min(0.05, time - lastT)))
        lastT = time
        frames += 1
        readControls()
        audio?.update(self)
        if paused { hud.update(game:self,dt:0); return }
        if !started {
            let drift = CGFloat(sin(time*0.086))*9
            camNode.position = v3(-19+drift,10,-92)
            camNode.look(at:v3(130,34,-202),up:v3(0,1,0),localFront:v3(0,0,-1))
            world.atmosphere.sky.position = camNode.position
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
        world.weather.update(self,dt:dt)
        beams.follow(car,night:max(world.weather.wetness*0.56,world.atmosphere.night))
        for v in vehicles + police where hypot(v.x-px,v.z-pz) < 100 {
            v.animate(dt,night:world.atmosphere.night)
        }
        placeCamera(dt)

        // sun follows player for shadow coverage
        let fx = car?.x ?? px, fz = car?.z ?? pz
        let back = sun.presentation.worldFront
        sun.position = v3(fx - back.x * 150, -back.y * 150, fz - back.z * 150)

        hud.update(game:self,dt:dt)
    }

    func placeCamera(_ dt: CGFloat) {
        let tx: CGFloat, tz: CGFloat, ty: CGFloat
        tx = car?.x ?? px; tz = car?.z ?? pz; ty = car != nil ? 0.93 : 0.86
        if let c = car, hood {
            camYaw = c.h
            let (dx,dz) = c.fwd
            camNode.position = v3(tx+dx*1.04,1.39,tz+dz*1.04)
            camNode.look(at:v3(tx+dx*15,0.45,tz+dz*15),up:v3(0,1,0),localFront:v3(0,0,-1))
            world.atmosphere.sky.position = camNode.position
            return
        }
        if let c = car, lastCamInput > 1.5 {
            let d = wrapAngle(c.h - camYaw)
            camYaw += d * min(1, dt * (1.5 + abs(c.speed) * 0.05))
        }
        let dist = car != nil ? 7.6 + abs(car!.speed) * 0.056 : 5.7
        let fov = 54 + min(9,abs(car?.speed ?? 0)*0.32)
        if let camera = camNode.camera { camera.fieldOfView += (fov-camera.fieldOfView)*min(1,dt*3) }
        camDist += (dist - camDist) * min(1, dt * 4)
        let dx = -sin(camYaw), dz = -cos(camYaw)
        for box in world.colliders where box.minX != world.water.minX || box.maxX != world.water.maxX {
            let nx = abs(dx) < 0.00001 ? 0.00001 : dx
            let nz = abs(dz) < 0.00001 ? 0.00001 : dz
            let x1 = (box.minX-0.34-tx)/nx, x2 = (box.maxX+0.34-tx)/nx
            let z1 = (box.minZ-0.34-tz)/nz, z2 = (box.maxZ+0.34-tz)/nz
            let enter = max(min(x1,x2),min(z1,z2))
            if enter > 0 && enter < min(max(x1,x2),max(z1,z2)) {
                camDist = min(camDist,max(0.45,enter))
            }
        }
        let horiz = cos(camPitch) * camDist
        let cx = tx - sin(camYaw) * horiz
        let cz = tz - cos(camYaw) * horiz
        let cy = ty + sin(camPitch) * camDist + (car == nil ? 0.72 : 1.38)
        camNode.position = v3(cx, cy, cz)
        world.atmosphere.sky.position = camNode.position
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
                let spd: CGFloat = shift ? 5.7 : 2.1
                px += mx * spd * dt
                pz += mz * spd * dt
                let th = atan2(mx, mz)
                ph += wrapAngle(th - ph) * min(1, dt * 12)
                walkPhase += dt * (shift ? 11 : 6.7)
            }
            _ = world.push(&px, &pz, r: 0.5)
            player.position = v3(px, 0, pz)
            player.eulerAngles.y = ph
            gait += ((moving ? 1 : 0)-gait)*min(1,dt*10)
            player.position.y = world.groundHeight(px,pz) + gait*0.034*abs(sin(walkPhase))
            stridePose(pLegs,pArms,phase:walkPhase,weight:gait,running:shift)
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
        let old = c.speed
        let speed = abs(old)
        let braking = thr*old < 0 || brake
        func slow(_ rate: CGFloat) -> CGFloat {
            (old < 0 ? -1 : 1)*max(0,speed-rate*dt)
        }
        let grip = 1-world.weather.wetness*0.24
        if brake { c.speed = slow(9.1*grip) }
        else if braking { c.speed = slow(12.6*grip) }
        else if thr > 0 { c.speed += (6.4 - speed*0.128)*dt }
        else if thr < 0 { c.speed -= 4.5*dt }
        else { c.speed = slow(0.82 + speed*speed*0.0019) }
        c.speed = min(maxSpeed,max(-8,c.speed))
        c.braking = braking
        // Bicycle steering model. Reduce steering lock with speed, then
        // damp the lateral motion independently when the handbrake releases.
        let lock = 0.56 / (1 + 0.009*speed*speed)
        c.steering += (steer*lock-c.steering)*(1-exp(-dt*(steer == 0 ? 13 : 8)))
        let yawRate = c.speed/2.794 * tan(c.steering) * (brake ? 1.62 : 1)
        c.h = wrapAngle(c.h+yawRate*dt)
        let drift = brake ? -yawRate*speed*0.32 : -yawRate*speed*0.025
        c.slip += (drift-c.slip)*(1-exp(-dt*(brake ? 3 : 7)*grip))
        let lateral = c.speed*yawRate
        c.roll += (min(0.069,max(-0.069,lateral*0.004))-c.roll)*(1-exp(-dt*7))
        let load = min(0.046,max(-0.035,(old-c.speed)/max(dt,0.001)*0.004))
        c.pitch += (load-c.pitch)*(1-exp(-dt*7))
        moveVehicle(c, dt, isPlayer: true)
    }

    func moveVehicle(_ c: Vehicle, _ dt: CGFloat, isPlayer: Bool) {
        let f = c.fwd
        c.x += (f.0 * c.speed + f.1*c.slip) * dt
        c.z += (f.1 * c.speed - f.0*c.slip) * dt
        // collision: two circles
        for off: CGFloat in [1.35, -1.35] {
            var ox = c.x + f.0 * off, oz = c.z + f.1 * off
            let bx = ox, bz = oz
            if world.push(&ox, &oz, r: 1.05) {
                c.x += ox - bx; c.z += oz - bz
                if abs(c.speed) > 8 && isPlayer && c.hitCooldown <= 0 {
                    c.hitCooldown = 0.5
                    chime("Basso")
                }
                c.speed *= 0.6
            }
        }
        c.hitCooldown -= dt
        // vehicle vs vehicle
        for o in vehicles + police where o !== c {
            let dx = c.x - o.x, dz = c.z - o.z
            if abs(dx)>5 || abs(dz)>5 { continue }
            var delta = CGPoint(x:dx,y:dz)
            // Resolve the closest pair of points on two centreline capsules.
            let of = o.fwd
            for a: CGFloat in [-1.27,1.27] {
                let u = dx+a*f.0, v = dz+a*f.1
                let b = max(-1.27,min(1.27,u*of.0+v*of.1))
                let candidate = CGPoint(x:u-b*of.0,y:v-b*of.1)
                if candidate.distance(to:.zero)<delta.distance(to:.zero) { delta = candidate }
                let x = dx-a*of.0, z = dz-a*of.1
                let t = max(-1.27,min(1.27,-x*f.0-z*f.1))
                let other = CGPoint(x:x+t*f.0,y:z+t*f.1)
                if other.distance(to:.zero)<delta.distance(to:.zero) { delta = other }
            }
            let d = delta.distance(to:.zero)
            if d < 1.93 && d > 0.001 {
                let dx = delta.x, dz = delta.y
                let push = (1.93 - d) / 2
                c.x += dx / d * push; c.z += dz / d * push
                o.x -= dx / d * push; o.z -= dz / d * push
                o.sync()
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

    func updatePeds(_ dt: CGFloat) {
        let carSpeed = abs(car?.speed ?? 0)
        for p in peds {
            let nearby = hypot(px-p.x,pz-p.z) < 105
            if p.node.isHidden == nearby { p.node.isHidden = !nearby }
            if p.downT > 0 {
                p.downT -= dt
                p.node.eulerAngles.x = min(.pi / 2, p.node.eulerAngles.x + dt * 6)
                p.node.position.y = 0.2
                if p.downT <= 0 { respawnPed(p) }
                continue
            }
            if hypot(p.tx - p.x, p.tz - p.z) < 1 || Int.random(in: 0..<400) == 0 {
                for _ in 0..<18 {
                    let x = p.x+CGFloat.random(in:-22...22), z = p.z+CGFloat.random(in:-22...22)
                    if abs(x)<288 && abs(z)<284 && sidewalk(x,z) && sidewalk((x+p.x)/2,(z+p.z)/2) {
                        p.tx = x; p.tz = z; break
                    }
                }
            }
            let dx = p.tx - p.x, dz = p.tz - p.z
            let l = hypot(dx, dz)
            if l > 0.1 {
                var nx = p.x + dx / l * 1.9 * dt, nz = p.z + dz / l * 1.9 * dt
                if world.push(&nx,&nz,r:0.4) || !sidewalk(nx,nz) {
                    p.tx = p.x; p.tz = p.z
                    continue
                }
                p.x = nx; p.z = nz
                p.node.eulerAngles.y = atan2(dx, dz)
                p.phase += dt * 6
                if nearby { stridePose(p.legs,p.arms,phase:p.phase,weight:0.84,running:false) }
            }
            p.node.position = v3(p.x,world.groundHeight(p.x,p.z),p.z)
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
            if sidewalk(x,z) && hypot(x - px, z - pz) > 40 {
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
                px = -99; pz = -48.8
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
                chime("Tink")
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
                    chime("Morse")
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
