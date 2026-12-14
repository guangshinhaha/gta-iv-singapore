import AppKit
import SpriteKit

final class HUD: SKScene {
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
        for (l, s) in [(money, 26.0), (clock, 20.0), (stars, 26.0), (place, 22.0), (speedLabel, 30.0), (mission, 17.0), (hint, 13.0), (toastLabel, 22.0)] as [(SKLabelNode, CGFloat)] {
            l.fontSize = s
            l.fontColor = .white
            addChild(l)
        }
        money.fontColor = rgb(0.5, 0.95, 0.5)
        stars.fontColor = rgb(1, 0.85, 0.2)
        place.fontColor = rgb(1, 0.95, 0.85)
        mission.fontColor = rgb(1, 0.9, 0.5)
        hint.fontColor = NSColor(white: 1, alpha: 0.65)
        money.horizontalAlignmentMode = .right
        clock.horizontalAlignmentMode = .right
        stars.horizontalAlignmentMode = .right
        place.horizontalAlignmentMode = .left
        speedLabel.horizontalAlignmentMode = .right
        mission.horizontalAlignmentMode = .center
        hint.horizontalAlignmentMode = .center
        toastLabel.horizontalAlignmentMode = .center
        toastLabel.alpha = 0
        hint.text = "WASD move/drive · Shift run · F enter/exit car · Q/E or drag: camera · Space handbrake · H horn · R reset car · fare markers = money"

        flashNode.alpha = 0
        flashNode.zPosition = 50
        addChild(flashNode)

        // minimap
        addChild(mapRoot)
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
        shape([Box(minX: -300, maxX: 300, minZ: -300, maxZ: 300)], rgb(0.22, 0.30, 0.22), 0)
        shape([world.water], rgb(0.15, 0.35, 0.6), 1)
        var roads: [Box] = []
        for z in world.roadZs { roads.append(Box(minX: -300, maxX: 300, minZ: z - 7, maxZ: z + 7)) }
        for x in world.roadXs {
            let z0: CGFloat = (x == -240 || x == 240) ? -300 : -40
            roads.append(Box(minX: x - 7, maxX: x + 7, minZ: z0, maxZ: 300))
        }
        shape(roads, rgb(0.55, 0.55, 0.58), 2)
        shape(world.buildingBoxes, rgb(0.28, 0.28, 0.3), 3)
    }

    func buildTitle() {
        let dim = SKSpriteNode(color: NSColor(white: 0, alpha: 0.55), size: CGSize(width: 4000, height: 4000))
        dim.zPosition = 90
        title.addChild(dim)
        let a = SKLabelNode(fontNamed: "HelveticaNeue-CondensedBlack")
        a.text = "SINGAPORE"
        a.fontSize = 110; a.fontColor = .white; a.position = CGPoint(x: 0, y: 40); a.zPosition = 91
        let b = SKLabelNode(fontNamed: "HelveticaNeue-Bold")
        b.text = "G R A N D   T H E F T   A U T O   I V"
        b.fontSize = 26; b.fontColor = rgb(1, 0.8, 0.2); b.position = CGPoint(x: 0, y: 140); b.zPosition = 91
        let c = SKLabelNode(fontNamed: "HelveticaNeue-Medium")
        c.text = "Fan homage · original assets · fictional Lion City"
        c.fontSize = 15; c.fontColor = NSColor(white: 1, alpha: 0.7); c.position = CGPoint(x: 0, y: 10); c.zPosition = 91
        let d = SKLabelNode(fontNamed: "Menlo-Bold")
        d.text = "Press RETURN to start"
        d.fontSize = 22; d.fontColor = .white; d.position = CGPoint(x: 0, y: -70); d.zPosition = 91
        d.run(.repeatForever(.sequence([.fadeAlpha(to: 0.2, duration: 0.7), .fadeAlpha(to: 1, duration: 0.7)])))
        let e = SKLabelNode(fontNamed: "Menlo")
        e.text = "WASD move/drive   Shift run   F enter/exit car   Q/E or mouse-drag camera   Space handbrake"
        e.fontSize = 14; e.fontColor = NSColor(white: 1, alpha: 0.8); e.position = CGPoint(x: 0, y: -120); e.zPosition = 91
        let f = SKLabelNode(fontNamed: "Menlo")
        f.text = "Take taxi fares. Mind the ERP gantries and speed cameras. Singapore is a fine city."
        f.fontSize = 14; f.fontColor = NSColor(white: 1, alpha: 0.8); f.position = CGPoint(x: 0, y: -145); f.zPosition = 91
        [a, b, c, d, e, f].forEach { title.addChild($0) }
        addChild(title)
    }

    func hideTitle() { title.run(.sequence([.fadeOut(withDuration: 0.4), .removeFromParent()])) }

    func toast(_ s: String) {
        toastLabel.text = s
        toastLabel.alpha = 1
        toastT = 3.2
    }

    func flash() {
        flashNode.alpha = 0.9
        flashNode.run(.fadeOut(withDuration: 0.5))
    }

    func update(game g: Game) {
        let w = size.width, h = size.height
        title.position = CGPoint(x: w / 2, y: h / 2)
        flashNode.position = CGPoint(x: w / 2, y: h / 2)
        money.position = CGPoint(x: w - 24, y: h - 44)
        money.text = "$" + String(g.money)
        clock.position = CGPoint(x: w - 24, y: h - 72)
        clock.text = g.clockString
        stars.position = CGPoint(x: w - 24, y: h - 108)
        stars.text = String(repeating: "★", count: g.wanted) + String(repeating: "☆", count: max(0, 4 - g.wanted))
        stars.alpha = g.wanted > 0 ? (Int(g.lastT * 4) % 2 == 0 ? 1 : 0.5) : 0.5
        place.position = CGPoint(x: 24 + 0, y: h - 44)
        place.text = g.districtName.uppercased()
        speedLabel.position = CGPoint(x: w - 24, y: 40)
        speedLabel.text = g.car != nil ? String(Int(abs(g.car!.speed) * 3.6)) + " km/h" : ""
        mission.position = CGPoint(x: w / 2, y: h - 40)
        if let t = g.target {
            let verb = g.missionStage == 0 ? "Pick up fare at" : "Drop off at"
            let secs = max(0, Int(g.missionTime))
            let note = g.car == nil ? "  (get in a car: F)" : ""
            mission.text = "\(verb) \(t.name) · \(secs)s · fares: \(g.completed)\(note)"
        }
        hint.position = CGPoint(x: w / 2, y: 14)
        toastLabel.position = CGPoint(x: w / 2, y: h * 0.22)
        if toastT > 0 { toastT -= 1 / 60; if toastT < 0.6 { toastLabel.alpha = max(0, toastT / 0.6) } }

        // minimap
        let c = CGPoint(x: 24 + mapR + 6, y: 70 + mapR)
        mapRoot.position = c
        let pxw = g.car?.x ?? g.px, pzw = g.car?.z ?? g.pz
        mapWorld.position = CGPoint(x: -pxw * mapScale, y: pzw * mapScale)
        mapRot.zRotation = .pi - g.camYaw
        let heading = g.car?.h ?? g.ph
        arrow.zRotation = g.camYaw - heading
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
