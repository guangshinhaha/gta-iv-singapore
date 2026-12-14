import SceneKit

extension Game {
    func humanoid(shirt: NSColor, pants: NSColor, skin: NSColor, hair: NSColor, lead: Bool = false) -> (SCNNode,[SCNNode],[SCNNode]) {
        let root = SCNNode()
        let cloth = solid(shirt)
        let denim = solid(pants)
        let face = solid(skin)
        let dark = solid(hair)
        let shoe = solid(rgb(0.073,0.075,0.085))
        let rubber = solid(rgb(0.81,0.8,0.76))
        let torso = SCNNode()
        torso.oval(0.191,0.123,0.132,denim,0,0.878,-0.01)
        torso.oval(0.198,0.305,0.126,cloth,0,1.149,0)
        torso.oval(0.229,0.188,0.144,cloth,0,1.332,0.01)
        torso.oval(0.204,0.046,0.135,cloth,0,0.948,-0.002)
        torso.rod(v3(0,1.426,0),v3(0,1.588,0.01),0.079,face)
        torso.oval(0.104,0.154,0.119,face,0,1.649,0.019,segments:18)
        torso.oval(0.087,0.089,0.09,face,0,1.581,0.048)
        torso.oval(0.112,0.099,0.125,dark,0,1.72,0.013,segments:18)
        torso.oval(0.103,0.118,0.078,dark,0,1.661,-0.036)
        torso.oval(0.021,0.033,0.029,face,0,1.625,0.131)
        for s: CGFloat in [-1,1] {
            torso.oval(0.018,0.033,0.022,face,s*0.103,1.635,0.012)
            torso.oval(0.014,0.007,0.007,dark,s*0.043,1.661,0.13)
        }
        if lead {
            let straps = solid(rgb(0.068,0.09,0.101))
            let bag = solid(rgb(0.11,0.18,0.197))
            let stitch = solid(rgb(0.49,0.57,0.56))
            torso.oval(0.124,0.037,0.115,cloth,0,1.477,0)
            torso.oval(0.112,0.063,0.115,dark,0.015,1.777,0.024)
            for s: CGFloat in [-1,1] {
                torso.rod(v3(s*0.18,1.39,-0.08),v3(s*0.14,1.455,0.066),0.031,straps)
                torso.rod(v3(s*0.14,1.455,0.066),v3(s*0.171,1.12,0.084),0.025,straps)
                torso.rod(v3(s*0.171,1.12,0.084),v3(s*0.166,1.035,-0.132),0.023,straps)
            }
            torso.box(0.34,0.454,0.167,bag,0,1.21,-0.165,0.077)
            torso.box(0.313,0.172,0.068,straps,0,1.111,-0.247,0.031)
            torso.box(0.27,0.01,0.008,stitch,0,1.163,-0.282)
            torso.box(0.039,0.053,0.012,solid(rgb(0.92,0.64,0.26)),0,1.325,-0.25,0.005)
        }
        torso.bake(into:root,at:v3(0,0,0))
        root.patch(1.2,0.9,contactShadow,0,0.015,0)
        var legs: [SCNNode] = [], arms: [SCNNode] = []
        for s: CGFloat in [-1,1] {
            let leg = SCNNode()
            leg.position = v3(s*0.098,0.872,0)
            leg.rod(v3(0,0,0),v3(0,-0.398,0),0.098,denim,end:0.073,sides:12)
            leg.oval(0.076,0.083,0.076,denim,0,-0.393,0)
            let calf = SCNNode()
            calf.rod(v3(0,0,0),v3(0,-0.379,-0.012),0.075,denim,end:0.057,sides:12)
            calf.oval(0.067,0.069,0.142,shoe,0,-0.395,0.046)
            calf.box(0.13,0.032,0.254,rubber,0,-0.453,0.05,0.015)
            let knee = calf.flattenedClone()
            knee.position = v3(0,-0.398,0)
            leg.addChildNode(knee)
            root.addChildNode(leg); legs.append(leg)
            let arm = SCNNode()
            arm.position = v3(s*0.226,1.365,0)
            arm.oval(0.086,0.094,0.099,cloth,0,0,0)
            arm.rod(v3(0,0,0),v3(s*0.039,-0.189,-0.029),0.085,cloth,end:0.074)
            arm.rod(v3(s*0.031,-0.156,-0.022),v3(s*0.05,-0.298,-0.05),0.062,face,end:0.048)
            let forearm = SCNNode()
            forearm.oval(0.052,0.055,0.053,face,0,0,0)
            forearm.rod(v3(0,0,0),v3(-s*0.024,-0.236,0.055),0.053,face,end:0.035)
            forearm.oval(0.04,0.078,0.045,face,-s*0.027,-0.285,0.069)
            if lead && s > 0 { forearm.rod(v3(-0.022,-0.207,0.05),v3(-0.024,-0.235,0.054),0.043,shoe) }
            forearm.bake(into:arm,at:v3(s*0.05,-0.298,-0.05))
            root.addChildNode(arm); arms.append(arm)
        }
        return (root,legs,arms)
    }

    func stridePose(_ legs: [SCNNode], _ arms: [SCNNode], phase: CGFloat, weight: CGFloat, running: Bool) {
        for i in 0...1 {
            let a = phase + CGFloat(i) * .pi
            let swing = sin(a)*weight
            legs[i].eulerAngles.x = swing*(running ? 0.83 : 0.46)
            legs[i].childNodes.last?.eulerAngles.x = weight*(0.08+max(0,cos(a))*(running ? 1.24 : 0.62))
            arms[i].eulerAngles.x = -swing*(running ? 0.68 : 0.37) + (running ? weight*0.38 : 0)
            arms[i].childNodes.last?.eulerAngles.x = -0.11-weight*(running ? 1.14 : 0.22)
        }
    }
}
