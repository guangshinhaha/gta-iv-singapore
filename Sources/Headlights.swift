import SceneKit

final class Headlights {
    let mount = SCNNode()
    private let light = SCNLight()
    private let glow = halo(rgb(1,0.09,0.03),strength:0.58,additive:true)
    init() {
        light.type = .spot
        light.color = rgb(0.94,0.96,1)
        light.spotInnerAngle = 29
        light.spotOuterAngle = 64
        light.attenuationStartDistance = 3
        light.attenuationEndDistance = 36
        light.attenuationFalloffExponent = 1.5
        let n = SCNNode()
        n.position = v3(0,0.92,2.32)
        n.light = light
        n.eulerAngles = v3(-0.108,.pi,0)
        mount.addChildNode(n)
        for s: CGFloat in [-1,1] {
            let b = mount.part(SCNPlane(width:1.1,height:0.76),glow,s*0.62,0.76,-2.31)
            b.eulerAngles.y = .pi
            b.castsShadow = false
            mount.patch(1.4,2.6,glow,s*0.62,0.067,-2.83)
        }
    }
    func follow(_ car: Vehicle?, night: CGFloat) {
        if mount.parent !== car?.node {
            mount.removeFromParentNode()
            car?.node.addChildNode(mount)
        }
        light.intensity = 3100*night
        glow.transparency = (car?.braking == true ? 1 : 0.38) * night
    }
}
