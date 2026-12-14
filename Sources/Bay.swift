import SceneKit

extension World {
    // A compressed waterfront, arranged so all three towers face the bay.
    func marinaBaySands() {
        let shell = solid(rgb(0.84,0.84,0.8),shiny:true)
        let rail = solid(rgb(0.58,0.65,0.65))
        let light = solid(rgb(0.73,0.68,0.55),emissive:rgb(1,0.72,0.38))
        let leaf = solid(rgb(0.135,0.32,0.15))
        nightMaterials.append(light)
        let hotel = SCNNode()
        for i in 0..<3 {
            let z = -117-CGFloat(i)*36
            building(182,z,20,25,93,"glass2")
            for side: CGFloat in [-1,1] {
                let wing = hotel.box(19.2,93.6,1.26,shell,181.9,46.45,z+side*12.4)
                wing.eulerAngles.z = -0.029
                hotel.box(0.35,93.1,0.39,light,171.78,46.55,z+side*12.03)
                hotel.box(0.37,93,0.6,rail,171.83,46.5,z+side*5.95)
            }
            for j in 1..<30 {
                hotel.box(1.62,0.22,24.6,rail,171.55,CGFloat(j)*3.11,z)
            }
            hotel.box(22,2.1,26,shell,182,92,z)
        }
        hotel.box(23,4,116,shell,182,94,-155,1.9)
        hotel.oval(11.4,2.17,23,shell,182,94.3,-205,segments:32)
        hotel.oval(11.42,1.57,19,shell,182,94.52,-104,segments:32)
        hotel.box(23.25,0.57,116,light,182,95.56,-155)
        hotel.box(22.8,0.62,114,rail,182,96.1,-155)
        hotel.box(8,0.72,63,solid(rgb(0.17,0.65,0.72)),176,96.43,-156)
        for i in 0..<23 {
            let z = -101-CGFloat(i)*5
            hotel.rod(v3(183,96,z),v3(183,98.5,z),0.19,rail)
            hotel.oval(2,1.46,2.3,leaf,183,98.72,z)
        }
        hotel.bake(into:scene.rootNode,at:v3(0,0,0))
        building(195,-75,60,14,12,"concrete")
        let sign = decal("MARINA   BAY",rgb(0.08,0.14,0.18),rgb(1,0.86,0.57),aspect:7.5,lit:0.64)
        scene.rootNode.part(SCNPlane(width:24,height:3.2),sign,195,8,-67.92)
    }

    func helix() {
        let white = solid(rgb(0.78,0.8,0.83),shiny:true)
        let glow = solid(rgb(0.61,0.65,0.71),emissive:rgb(0.51,0.72,1))
        nightMaterials.append(glow)
        let bridge = SCNNode()
        let len: CGFloat = 141
        bridge.box(7.4,0.58,len,white,0,3.3,0)
        for i in -3...3 {
            let z = CGFloat(i)*22
            bridge.rod(v3(0,-0.1,z),v3(0,3.3,z),0.74,white,end:1.08)
        }
        for s: CGFloat in [-1,1] {
            bridge.box(0.18,0.19,len,glow,3.5*s,4.7,0)
            bridge.box(0.23,0.24,len,glow,3.6*s,3.51,0)
            for j in 0...48 {
                bridge.box(0.1,1.4,0.12,white,3.47*s,4.03,CGFloat(j)*len/48-len/2)
            }
        }
        for k in 0..<4 {
            func point(_ j: Int) -> SCNVector3 {
                let a = CGFloat(j)*CGFloat.pi/12*(k < 2 ? 1 : -1)+CGFloat(k)*CGFloat.pi
                return v3(4.7*cos(a),5.96+3.55*sin(a),len*(CGFloat(j)/144-0.5))
            }
            for j in 0..<144 { bridge.rod(point(j),point(j+1),k < 2 ? 0.139 : 0.087,k < 2 ? white : glow,sides:5) }
        }
        bridge.bake(into:scene.rootNode,at:v3(121,0,-137),heading:-0.464)
        for (x,z) in [(CGFloat(89.5),CGFloat(-74)),(153,-200)] {
            scene.rootNode.box(10,3.6,10,white,x,1.8,z)
            addCollider(Box(minX:x-5,maxX:x+5,minZ:z-5,maxZ:z+5))
        }
    }

    func waterfront() {
        let steel = solid(rgb(0.22,0.26,0.27),shiny:true)
        let timber = solid(rgb(0.42,0.255,0.13))
        let stone = solid(rgb(0.67,0.65,0.61))
        let lights = solid(rgb(0.8,0.76,0.7),emissive:rgb(1,0.76,0.42))
        nightMaterials.append(lights)
        for i in -5..<5 {
            let x = CGFloat(i)*30+15
            let fence = SCNNode()
            for y: CGFloat in [0.36,0.67,1.04] {
                fence.box(30,0.049,0.06,steel,0,y,0)
            }
            for j in 0..<12 { fence.box(0.063,1.04,0.064,steel,CGFloat(j)*2.5-15,0.54,0) }
            fence.box(30,0.26,0.46,stone,0,0.13,0)
            fence.bake(into:scene.rootNode,at:v3(x,0,-74.68))
        }
        for i in -7...7 {
            let x = CGFloat(i)*19
            if abs(x+70)<9 || abs(x-90)<9 { continue }
            palm(x,-63.3)
            let bench = SCNNode()
            for j in 0..<5 { bench.box(2.43,0.066,0.095,timber,0,0.53,CGFloat(j)*0.115-0.23) }
            for j in 0..<3 { bench.box(2.43,0.094,0.058,timber,0,0.67+CGFloat(j)*0.119,0.256) }
            for sign: CGFloat in [-1,1] {
                bench.box(0.085,0.52,0.47,steel,sign*0.87,0.26,0)
                bench.box(0.074,0.95,0.068,steel,sign*0.87,0.48,0.285)
            }
            bench.bake(into:scene.rootNode,at:v3(x+3.1,0,-63.3))
            addCollider(Box(minX:x+1.87,maxX:x+4.33,minZ:-63.6,maxZ:-63))
            let planter = SCNNode()
            planter.box(3.5,0.51,2.6,stone,0,0.26,0,0.11)
            let hedge = solid(rgb(0.19,0.38,0.14))
            for j in 0..<9 {
                planter.oval(0.63,0.44,0.62,hedge,CGFloat(j%3)-1,0.62,CGFloat(j/3)*0.72-0.72)
            }
            planter.bake(into:scene.rootNode,at:v3(x,0,-63.3))
            addCollider(Box(minX:x-1.75,maxX:x+1.75,minZ:-64.6,maxZ:-62))
            scene.rootNode.box(0.25,0.87,0.25,steel,x-4,0.43,-70)
            scene.rootNode.box(0.248,0.23,0.248,lights,x-4,0.92,-70)
            scene.rootNode.patch(3,4.5,contactShadow,x+3.1,0.046,-63.3)
        }
        for z: CGFloat in [-28,88,112,228] {
            for x: CGFloat in [-217,-151,-96,-27,26,94,147,217] where !blocked(x,z) {
                if z == 88 || z == 112 { tree(x,z) } else { palm(x,z) }
            }
        }
    }

    func makePalm() -> SCNNode {
        let n = SCNNode()
        let bark = solid(rgb(0.38,0.31,0.235))
        let green = [solid(rgb(0.115,0.29,0.105)),solid(rgb(0.24,0.43,0.119)),solid(rgb(0.16,0.36,0.091))]
        n.rod(v3(0,0,0),v3(0.36,4,0),0.244,bark,end:0.143)
        n.rod(v3(0.36,4,0),v3(0.39,7.43,0),0.143,bark,end:0.114)
        n.oval(0.28,0.55,0.28,green[0],0.39,7.2,0)
        for i in 0..<16 {
            let frond = SCNNode()
            let m = green[i%3]
            frond.position = v3(0.39,7.45,0)
            frond.eulerAngles.y = CGFloat(i)*2.4
            let rise = CGFloat(i%4)*0.38
            func point(_ j: Int) -> SCNVector3 {
                let t = CGFloat(j)/8
                return v3(0,t*(2.4+rise*2.5)-t*t*3.8,t*(3.7-rise))
            }
            for j in 0..<8 {
                let a = point(j), b = point(j+1)
                frond.rod(a,b,0.048,m,end:0.039,sides:4)
                let spread = 0.16+0.42*sin(CGFloat(j) * .pi/8)
                for s: CGFloat in [-1,1] {
                    let leaflet = frond.oval(spread*0.59,0.043,0.36,m,s*spread*0.47,(a.y+b.y)/2-0.084,b.z,segments:6)
                    leaflet.eulerAngles = v3(-atan2(b.y-a.y,b.z-a.z),s*0.52,-s*0.36)
                }
            }
            for leaf in frond.childNodes {
                let transform = frond.simdTransform * leaf.simdTransform
                leaf.removeFromParentNode()
                leaf.simdTransform = transform
                n.addChildNode(leaf)
            }
        }
        return n.flattenedClone()
    }
}
