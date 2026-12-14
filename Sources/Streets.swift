import SceneKit

extension World {
    func road(_ start: CGFloat, _ end: CGFloat, alongZ: Bool, centre: CGFloat) {
        let length = end-start
        let node = SCNNode()
        node.position = alongZ ? v3(centre,0,(start+end)/2) : v3((start+end)/2,0,centre)
        if alongZ { node.eulerAngles.y = -.pi/2 }
        scene.rootNode.addChildNode(node)
        let asphalt = tile(roadArt,length/16,1)
        asphalt.specular.contents = rgb(0.1,0.11,0.12)
        asphalt.shininess = 0.14
        weather.register(asphalt)
        node.patch(length,14,asphalt,0,0.06,0)
        let curb = solid(rgb(0.63,0.63,0.61))
        let gutter = solid(rgb(0.19,0.2,0.2))
        let detail = SCNNode()
        for sign: CGFloat in [-1,1] {
            detail.box(length,0.16,0.27,curb,0,0.08,sign*7.14)
            for d in stride(from:CGFloat(6),to:length,by:16) {
                detail.box(0.72,0.02,0.26,gutter,d-length/2,0.067,sign*6.81)
            }
        }
        detail.bake(into:node,at:v3(0,0,0))
    }

    func buildRoads() {
        let xs = roadXs, zs = roadZs
        for z in zs {
            for (a,b) in zip([CGFloat(-307)]+xs,xs+[307]) {
                road(a+7,b-7,alongZ:false,centre:z)
            }
        }
        for x in xs {
            for (a,b) in zip((abs(x)==240 ? [CGFloat(-307)] : [])+zs,
                             (abs(x)==240 ? zs : Array(zs.dropFirst()))+[297]) {
                road(a+7,b-7,alongZ:true,centre:x)
            }
        }
        let concrete = tile(aggregate,1,1)
        weather.register(concrete)
        let paint = solid(rgb(0.89,0.89,0.83))
        let yellow = solid(rgb(0.98,0.72,0.1))
        for x in xs { for z in zs {
            scene.rootNode.patch(14,14,concrete,x,0.06,z)
            let details = SCNNode()
            for i in 0..<4 {
                if i == 2 && z == -40 && abs(x) < 240 { continue }
                let arm = SCNNode()
                arm.eulerAngles.y = CGFloat(i) * .pi/2
                details.addChildNode(arm)
                arm.box(5.9,0.012,0.32,paint,-3.45,0.07,10.6)
                for j in 0..<12 {
                    arm.box(0.52,0.012,2.3,paint,CGFloat(j)*1.04-5.72,0.07,8.45)
                }
                arm.box(12,0.014,0.12,yellow,0,0.07,6)
            }
            for sign: CGFloat in [-1,1] { details.box(16.95,0.012,0.12,yellow,0,0.07,0).eulerAngles.y = sign * .pi/4 }
            details.bake(into:scene.rootNode,at:v3(x,0,z))
        } }
        groundPatch(Box(minX:-150,maxX:150,minZ:-75,maxZ:-47),color:rgb(0.75,0.72,0.65),y:0.03)
        buildStreetFurniture()
    }

    func buildStreetFurniture() {
        let pole = solid(rgb(0.27,0.31,0.33),shiny:true)
        let bulb = solid(rgb(0.86,0.84,0.74),emissive:rgb(1,0.88,0.65))
        nightMaterials.append(bulb)
        let lamp = SCNNode()
        lamp.rod(v3(0,0,0),v3(0,7,0),0.13,pole,end:0.072)
        lamp.rod(v3(0,6.98,0),v3(0,7.7,2.25),0.075,pole)
        lamp.box(0.47,0.18,1.2,pole,0,7.68,2.57,0.08)
        lamp.box(0.39,0.06,1.1,bulb,0,7.57,2.57)
        let light = lamp.flattenedClone()
        let pool = halo(rgb(1,0.71,0.41),strength:0.47,additive:true)
        let glow = halo(rgb(1,0.8,0.51),strength:0.85,additive:true)
        nightOverlays += [pool,glow]
        func install(_ x: CGFloat,_ z: CGFloat,_ yaw: CGFloat) {
            let n = light.clone()
            n.position = v3(x,0,z)
            n.eulerAngles.y = yaw
            scene.rootNode.addChildNode(n)
            n.patch(18,14,pool,0,0.102,4)
            let sprite = n.part(SCNPlane(width:3,height:3),glow,0,7.49,2.57)
            sprite.geometry?.firstMaterial?.isDoubleSided = true
            sprite.eulerAngles.y = .pi/2
            sprite.castsShadow = false
            addCollider(Box(minX:x-0.14,maxX:x+0.14,minZ:z-0.14,maxZ:z+0.14))
        }
        for z in roadZs {
            for (i,x) in stride(from:CGFloat(-262),through:260,by:40).enumerated() {
                install(x,z+(i%2==0 ? -7.6 : 7.6),i%2==0 ? 0 : .pi)
            }
        }
        for x in roadXs {
            for (i,z) in stride(from:CGFloat(abs(x)==240 ? -285 : -5),through:280,by:35).enumerated() {
                if roadZs.contains(where:{ abs($0-z)<14 }) { continue }
                install(x+(i%2==0 ? -7.6 : 7.6),z,i%2==0 ? .pi/2 : -.pi/2)
            }
        }
        let green = rgb(0.025,0.33,0.23)
        let names = ["Bayfront Ave","Cross St","Maxwell Rd"]
        let streets = ["Marina Way","South Bridge Rd","Raffles Quay","Shenton Way","Temasek Ave"]
        let signs = (names+streets).map { decal($0,green,.white,aspect:5.4) }
        for (i,x) in roadXs.enumerated() { for (j,z) in roadZs.enumerated() {
            let n = SCNNode()
            n.rod(v3(0,0,0),v3(0,3.9,0),0.069,pole)
            n.box(3.4,0.62,0.09,signs[j],0,3.55,0)
            n.box(3.4,0.62,0.09,signs[i+3],0,2.91,0).eulerAngles.y = .pi/2
            n.bake(into:scene.rootNode,at:v3(x-9.1,0,z-9.1))
            addCollider(Box(minX:x-9.2,maxX:x-9,minZ:z-9.2,maxZ:z-9))
        } }
    }

    func distantCity() {
        var rng = Seed(state:1905)
        let styles = ["glass","glass2","concrete","hdbCream","glass2"]
        for i in 0..<82 {
            let a = CGFloat(i) * .pi*2/82
            let radius = (330+rng.unit()*72)/max(abs(cos(a)),abs(sin(a)))
            let x = cos(a)*radius, z = sin(a)*radius
            let h = 20 + rng.unit()*rng.unit()*145
            let w = 18+rng.unit()*26
            let n = building(x,z,w,w*0.9,h,styles[i % styles.count],collide:false)
            if i%4 == 0 {
                n.box(w*0.6,6,w*0.48,solid(rgb(0.33,0.39,0.46)),0,h/2+3,0)
            }
        }
    }
}

extension World {
    func groundHeight(_ x: CGFloat,_ z: CGFloat) -> CGFloat {
        if roadZs.contains(where:{ abs($0-z)<7 }) || roadXs.contains(where:{ abs($0-x)<7 && (z >= -40 || abs($0)==240) }) { return 0.074 }
        if (25...95).contains(x) && (157...193).contains(z) { return 0.3 }
        return 0.03
    }
}
