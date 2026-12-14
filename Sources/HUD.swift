import AppKit
import SpriteKit

final class HUD: SKScene {
    let play = SKNode(), job = SKNode(), wallet = SKNode(), dash = SKNode(), message = SKNode(), help = SKNode()
    let routeLine = SKShapeNode()
    var lastRoute = CGPoint.zero
    var lastStop = ""
    let money = SKLabelNode(fontNamed: "Menlo-Bold")
    let clock = SKLabelNode(fontNamed: "Menlo-Bold")
    let stars = SKLabelNode(fontNamed: "Menlo-Bold")
    let place = SKLabelNode(fontNamed: "HelveticaNeue-Bold")
    let speedLabel = SKLabelNode(fontNamed: "Menlo-Bold")
    let mission = SKLabelNode(fontNamed: "HelveticaNeue-Medium")
    let hint = SKLabelNode(fontNamed: "HelveticaNeue")
    let toastLabel = SKLabelNode(fontNamed: "HelveticaNeue-Bold")
    var toastT: CGFloat = 0
    let flashNode = SKSpriteNode(color: .white, size: CGSize(width: 4000, height: 4000))
    let mapRoot = SKNode()
    let mapRot = SKNode()
    let mapWorld = SKNode()
    let arrow = SKShapeNode()
    let targetBlip = SKShapeNode(circleOfRadius: 5)
    var policeBlips: [SKShapeNode] = []
    let title = SKNode()
    let mapR: CGFloat = 88
    let mapScale: CGFloat = 0.5

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = .clear
        isUserInteractionEnabled = false
        addChild(play)
        for (l, s) in [(money, 20.0), (clock, 13.0), (stars, 24.0), (place, 13.0), (speedLabel, 20.0), (mission, 18.0), (hint, 14.0), (toastLabel, 16.0)] as [(SKLabelNode, CGFloat)] {
            l.fontSize = s
            l.fontColor = .white
            play.addChild(l)
        }
        money.fontColor = rgb(0.59,0.95,0.81)
        stars.fontColor = rgb(1, 0.85, 0.2)
        place.fontColor = rgb(1,0.78,0.32)
        mission.fontColor = .white
        hint.fontColor = NSColor(white: 1, alpha: 0.65)
        money.horizontalAlignmentMode = .right
        clock.horizontalAlignmentMode = .right
        stars.horizontalAlignmentMode = .right
        place.horizontalAlignmentMode = .left
        speedLabel.horizontalAlignmentMode = .right
        mission.horizontalAlignmentMode = .left
        hint.horizontalAlignmentMode = .left
        toastLabel.horizontalAlignmentMode = .center
        toastLabel.alpha = 0
        flashNode.alpha = 0
        flashNode.zPosition = 50
        addChild(flashNode)

        // minimap
        play.addChild(mapRoot)
        let bg = SKShapeNode(circleOfRadius: mapR + 4)
        bg.fillColor = NSColor(white: 0, alpha: 0.6)
        bg.strokeColor = NSColor(white: 1, alpha: 0.8)
        bg.lineWidth = 2
        mapRoot.addChild(bg)
        let crop = SKCropNode()
        let mask = SKShapeNode(circleOfRadius: mapR)
        mask.fillColor = .white
        crop.maskNode = mask
        mapRoot.addChild(crop)
        crop.addChild(mapRot)
        mapRot.addChild(mapWorld)
        let ap = CGMutablePath()
        ap.move(to: CGPoint(x: 0, y: 9)); ap.addLine(to: CGPoint(x: 6, y: -6)); ap.addLine(to: CGPoint(x: 0, y: -2)); ap.addLine(to: CGPoint(x: -6, y: -6)); ap.closeSubpath()
        arrow.path = ap
        arrow.fillColor = .white
        arrow.strokeColor = .black
        arrow.zPosition = 5
        mapRoot.addChild(arrow)
        targetBlip.fillColor = rgb(1, 0.85, 0.15)
        targetBlip.strokeColor = .black
        targetBlip.zPosition = 4
        mapRoot.addChild(targetBlip)
        for _ in 0..<4 {
            let b = SKShapeNode(circleOfRadius: 3.5)
            b.fillColor = .red; b.strokeColor = .clear; b.zPosition = 3; b.isHidden = true
            mapRoot.addChild(b); policeBlips.append(b)
        }
        buildPanels()
        buildTitle()
    }
    required init?(coder: NSCoder) { fatalError() }

    func buildMap(world: World) {
        func rectPath(_ boxes: [Box]) -> CGPath {
            let p = CGMutablePath()
            let s = mapScale
            for b in boxes {
                p.addRect(CGRect(x: b.minX * s, y: -b.maxZ * s, width: (b.maxX - b.minX) * s, height: (b.maxZ - b.minZ) * s))
            }
            return p
        }
        func shape(_ boxes: [Box], _ c: NSColor, _ z: CGFloat) {
            let n = SKShapeNode(path: rectPath(boxes))
            n.fillColor = c; n.strokeColor = .clear; n.zPosition = z
            mapWorld.addChild(n)
        }
        shape([Box(minX: -300, maxX: 300, minZ: -300, maxZ: 300)], rgb(0.09,0.16,0.18), 0)
        shape([world.water], rgb(0.035,0.29,0.39), 1)
        var roads: [Box] = []
        for z in world.roadZs { roads.append(Box(minX: -300, maxX: 300, minZ: z - 7, maxZ: z + 7)) }
        for x in world.roadXs {
            let z0: CGFloat = (x == -240 || x == 240) ? -300 : -40
            roads.append(Box(minX: x - 7, maxX: x + 7, minZ: z0, maxZ: 300))
        }
        shape(roads, rgb(0.46,0.54,0.56), 2)
        shape(world.buildingBoxes, rgb(0.19,0.25,0.27), 3)
    }

    func buildTitle() {
        let shade = makeImage(CGSize(width:640,height:8)) { r in
            NSGradient(colors:[rgb(0.015,0.045,0.075,0.98),rgb(0.015,0.045,0.075,0.82),rgb(0.015,0.045,0.075,0.12),rgb(0.015,0.045,0.075,0)])?.draw(in:r,angle:0)
        }
        let gradient = SKSpriteNode(texture:SKTexture(image:shade))
        gradient.anchorPoint = .zero
        gradient.name = "shade"
        gradient.zPosition = -1
        title.addChild(gradient)
        let words = SKNode()
        words.name = "words"
        title.addChild(words)
        func type(_ s: String, _ font: String, _ pt: CGFloat, _ y: CGFloat, _ tint: NSColor = .white, x: CGFloat = 0) -> SKLabelNode {
            let l = SKLabelNode(fontNamed:font)
            l.text = s; l.fontSize = pt; l.fontColor = tint
            l.horizontalAlignmentMode = .left
            l.position = CGPoint(x:x,y:y)
            words.addChild(l)
            return l
        }
        let amber = rgb(1,0.765,0.28)
        _ = type("S I N G A P O R E    /    0 1 °  N","Menlo-Bold",15,193,amber)
        _ = type("BAY","HelveticaNeue-CondensedBlack",121,78)
        _ = type("SHIFT","HelveticaNeue-CondensedBlack",121,-19,amber)
        _ = type("Marina Bay  •  Evening shift","HelveticaNeue-Medium",19,-66)
        let button = SKShapeNode(rectOf:CGSize(width:242,height:51),cornerRadius:6)
        button.fillColor = amber; button.strokeColor = .clear
        button.position = CGPoint(x:121,y:-143)
        words.addChild(button)
        let start = type("RETURN    Start shift  →","HelveticaNeue-Bold",18,-150,rgb(0.05,0.09,0.13),x:22)
        start.zPosition = 1
        _ = type("WASD  Move    F  Enter car    ESC  Controls","HelveticaNeue-Medium",14,-222,NSColor(white:1,alpha:0.8))
        title.zPosition = 90
        addChild(title)
        layoutTitle()
    }

    func layoutTitle() {
        (title.childNode(withName:"shade") as? SKSpriteNode)?.size = size
        if let words = title.childNode(withName:"words") {
            words.position = CGPoint(x:size.width*0.073,y:size.height*0.51)
            words.setScale(min(1.25,size.height/710,size.width/1080))
        }
    }

    override func didChangeSize(_ oldSize: CGSize) { layoutTitle() }

    func hideTitle() {
        title.removeFromParent()
        play.isHidden = false
    }

    func buildPanels() {
        func panel(_ n: SKNode,_ w: CGFloat,_ h: CGFloat) {
            let b = SKShapeNode(rectOf:CGSize(width:w,height:h),cornerRadius:10)
            b.fillColor = rgb(0.018,0.043,0.065,0.85)
            b.lineWidth = 1; b.strokeColor = NSColor(white:1,alpha:0.16)
            b.zPosition = -1
            n.addChild(b)
            play.addChild(n)
        }
        panel(job,334,84)
        panel(wallet,169,63)
        panel(dash,156,66)
        panel(message,480,40)
        panel(help,492,310)
        help.zPosition = 55; help.isHidden = true
        let rows = ["SHIFT PAUSED","W / S       Accelerate · brake · reverse","A / D       Steer or strafe","F           Get in or out when stopped","Shift       Run on foot","Space       Handbrake","Q / E       Orbit camera or drag mouse","C / T       Switch camera · advance time","H / M / P   Horn · mute audio · rain","R / Esc     Reset · resume"]
        for (i,row) in rows.enumerated() {
            let l = SKLabelNode(fontNamed:"Menlo-Bold")
            l.text = row; l.fontSize = i == 0 ? 19 : 15
            l.fontColor = i == 0 ? rgb(1,0.78,0.32) : .white
            l.horizontalAlignmentMode = .left
            l.position = CGPoint(x:-208,y:113-CGFloat(i)*27)
            help.addChild(l)
        }
        routeLine.lineWidth = 3.2
        routeLine.strokeColor = rgb(1,0.76,0.21)
        routeLine.lineJoin = .round
        routeLine.zPosition = 4
        mapWorld.addChild(routeLine)
        play.isHidden = true
    }

    func toast(_ s: String) {
        toastLabel.text = s
        toastLabel.alpha = 1
        toastT = 3.2
    }

    func flash() {
        flashNode.alpha = 0.9
        flashNode.run(.fadeOut(withDuration: 0.5))
    }

    func update(game g: Game, dt: CGFloat) {
        let w = size.width, h = size.height
        flashNode.position = CGPoint(x:w/2,y:h/2)
        help.position = flashNode.position
        help.isHidden = !g.paused
        job.position = CGPoint(x:187,y:h-62)
        wallet.position = CGPoint(x:w-105,y:h-51.5)
        money.position = CGPoint(x:w-36,y:h-48)
        money.text = "S$" + String(g.money)
        clock.position = CGPoint(x:w-36,y:h-69)
        clock.text = g.clockString+"   •   "+String(g.completed)+" fares"
        stars.position = CGPoint(x:w-24,y:h-113)
        stars.text = String(repeating:"★",count:g.wanted)
        place.position = CGPoint(x:36,y:h-45)
        place.text = g.districtName.uppercased()
        dash.isHidden = g.car == nil
        dash.position = CGPoint(x:w-98,y:55)
        speedLabel.position = CGPoint(x:w-34,y:46)
        if let car = g.car {
            let gear = car.speed < -0.1 ? "R" : "D"
            speedLabel.text = "\(gear)  \(Int(abs(car.speed)*3.6)) km/h"
        } else { speedLabel.text = "" }
        mission.position = CGPoint(x:36,y:h-70)
        hint.position = CGPoint(x:36,y:h-91)
        if let target = g.target {
            let dist = hypot(g.px-target.x,g.pz-target.z)
            let action = g.missionStage == 0 ? "Pickup" : "Drop-off"
            mission.text = "\(action)  ·  \(target.name)"
            if g.car == nil {
                let close = g.vehicles.contains { hypot($0.x-g.px,$0.z-g.pz)<5 && abs($0.speed)<2 }
                hint.text = close ? "F   Enter car     /     Shift   Run" : "Walk to a stopped car    /    F   Enter"
            } else {
                let note = dist < 6 ? "Brake to a stop" : "\(Int(dist)) m away"
                hint.text = "\(note)    /    \(max(0,Int(ceil(g.missionTime)))) s left"
            }
            if lastRoute.distance(to:CGPoint(x:g.px,y:g.pz)) > 2 || lastStop != target.name {
                lastStop = target.name; lastRoute = CGPoint(x:g.px,y:g.pz)
                let path = CGMutablePath()
                let points = g.navigation.route(from:lastRoute,to:CGPoint(x:target.x,y:target.z))
                path.addLines(between:points.map { CGPoint(x:$0.x*mapScale,y: -$0.y*mapScale) })
                routeLine.path = path
            }
            let accent = g.missionStage == 0 ? rgb(0.25,0.84,1) : rgb(1,0.78,0.3)
            routeLine.strokeColor = accent
            targetBlip.fillColor = accent
        }
        message.position = CGPoint(x:w/2,y:h-142)
        toastLabel.position = CGPoint(x:w/2,y:h-148)
        toastT = max(0,toastT-dt)
        message.alpha = min(1,toastT/0.4)
        toastLabel.alpha = message.alpha
        // minimap
        let c = CGPoint(x: 24 + mapR + 6, y: 24 + mapR)
        mapRoot.position = c
        let pxw = g.car?.x ?? g.px, pzw = g.car?.z ?? g.pz
        mapWorld.position = CGPoint(x: -pxw * mapScale, y: pzw * mapScale)
        mapRot.zRotation = .pi - g.camYaw
        let heading = g.car?.h ?? g.ph
        arrow.zRotation = heading - g.camYaw
        func blip(_ node: SKShapeNode, _ x: CGFloat, _ z: CGFloat) {
            var mx = (x - pxw) * mapScale, my = -(z - pzw) * mapScale
            let a = mapRot.zRotation
            let rx = mx * cos(a) - my * sin(a), ry = mx * sin(a) + my * cos(a)
            mx = rx; my = ry
            let l = hypot(mx, my)
            if l > mapR - 6 { mx *= (mapR - 6) / l; my *= (mapR - 6) / l }
            node.position = CGPoint(x: mx, y: my)
        }
        if let t = g.target { blip(targetBlip, t.x, t.z) }
        for (i, b) in policeBlips.enumerated() {
            if i < g.police.count { b.isHidden = false; blip(b, g.police[i].x, g.police[i].z); b.fillColor = (Int(g.lastT * 6) % 2 == 0) ? .red : .blue } else { b.isHidden = true }
        }
    }
}
