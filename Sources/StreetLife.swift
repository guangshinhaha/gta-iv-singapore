import SceneKit

extension World {
    func entrances(_ x: CGFloat,_ z: CGFloat,_ w: CGFloat,_ d: CGFloat,_ style: String) {
        let shop = style.hasPrefix("shop")
        let white = solid(rgb(0.77,0.76,0.7))
        let chrome = solid(rgb(0.29,0.32,0.33),shiny:true)
        let glass = solid(rgb(0.105,0.16,0.19),emissive:rgb(0.42,0.32,0.18),shiny:true)
        nightMaterials.append(glass)
        let colours = [rgb(0.56,0.14,0.091),rgb(0.055,0.27,0.18),rgb(0.18,0.22,0.33),rgb(0.57,0.32,0.12)]
        let names = ["KOPI  88","Ah Seng Bakery","CHINATOWN  TEA","KAYA  &  CO","日  昌  茶  室","Bay Tailors","Hainan Rice"]
        let offices = ["RAFFLES   TOWER","THE   QUAY","SOUTH   BANK","MARINA   CENTRE","BAY   PLAZA"]
        let id = abs(Int(x*3+z))
        let colour = shop ? colours[id%4] : rgb(0.066,0.113,0.133)
        let sign = decal(shop ? names[id%names.count] : offices[id%offices.count],colour,rgb(0.99,0.87,0.62),aspect:6.4,lit:0.63)
        let fascia = solid(colour)
        for i in 0..<(shop ? 2 : 4) {
            let a = CGFloat(i) * (shop ? .pi : .pi/2)
            let across = i%2 == 0 || shop ? w : d
            let depth = i%2 == 0 || shop ? d : w
            let face = SCNNode()
            face.box(across,3.65,0.16,glass,0,1.825,0)
            let bays = max(2,Int(across/2.6))
            for j in 0...bays {
                let offset = CGFloat(j)*across/CGFloat(bays)-across/2
                face.box(j%3 == 0 ? 0.36 : 0.083,3.87,0.23,j%3 == 0 ? white : chrome,offset,1.94,0.11)
            }
            face.box(across,0.29,0.23,white,0,0.15,0.12)
            face.box(across,0.1,0.17,chrome,0,2.63,0.16)
            face.box(across,0.34,1.52,fascia,0,3.47,0.72)
            face.box(across,0.102,1.55,white,0,3.68,0.72)
            face.box(7.2,1.16,0.22,fascia,0,3.96,1.42)
            face.part(SCNPlane(width:7.15,height:1.12),sign,0,3.96,1.54)
            if shop {
                for j in 0..<14 {
                    let awning = face.box(across/14,0.11,1.72,j%2==0 ? white : fascia,(CGFloat(j)+0.5)*across/14-across/2,3.03,0.87)
                    awning.eulerAngles.x = 0.31
                }
            }
            face.bake(into:scene.rootNode,at:v3(x+sin(a)*depth/2,0,z+cos(a)*depth/2),heading:a)
        }
    }

    func makeRainTree() -> SCNNode {
        let n = SCNNode()
        let bark = solid(rgb(0.29,0.235,0.17))
        let foliage = [solid(rgb(0.115,0.267,0.106)),solid(rgb(0.19,0.356,0.138)),solid(rgb(0.24,0.42,0.15))]
        n.rod(v3(0,0,0),v3(0,3.3,0),0.32,bark,end:0.17)
        for i in 0..<9 {
            let a = CGFloat(i)*2.3999
            let spread = 2.1+cos(a*3)
            let x = spread*cos(a), z = spread*sin(a), y = 5.74+sin(a*3)
            n.rod(v3(0,2.63,0),v3(x,y,z),0.143,bark,end:0.05)
            for j in 0...2 {
                let angle = a+CGFloat(j)*2.1
                n.oval(1.71,1.1,1.44,foliage[(j+i)%3],x+cos(angle)*0.84,y+0.54*CGFloat(j),z+sin(angle)*0.93,segments:8)
            }
        }
        return n.flattenedClone()
    }

    func merlion() {
        let statue = SCNNode()
        let ivory = solid(rgb(0.91,0.9,0.86),emissive:rgb(0.15,0.126,0.09))
        let stone = solid(rgb(0.79,0.78,0.74))
        let dark = solid(rgb(0.21,0.23,0.23))
        let white = solid(rgb(0.93,0.94,0.92))
        scene.rootNode.box(23,0.9,14,stone,-70,0.43,-81,0.35)
        statue.rod(v3(0,0.83,0),v3(0,1.59,0),4.14,stone,end:3.79,sides:40)
        statue.rod(v3(0,1.55,0),v3(0,7.18,0.35),2.47,ivory,end:1.38,sides:36)
        for row in 0..<6 {
            let r = 2.37-CGFloat(row)*0.156
            for k in 0..<18 {
                let a = (CGFloat(k)+CGFloat(row%2)*0.5)*CGFloat.pi/9
                let scale = statue.oval(0.53,0.58,0.17,row%2==0 ? white : ivory,r*sin(a),1.96+CGFloat(row)*0.78,r*cos(a)+CGFloat(row)*0.055)
                scale.eulerAngles.y = a
            }
        }
        statue.oval(1.73,1.84,1.59,ivory,0,8.1,0.41,segments:24)
        for i in 0..<22 {
            let a = CGFloat(i)*CGFloat.pi/11
            let lock = statue.oval(0.42,0.85,0.83,i%2 == 0 ? white : ivory,sin(a)*1.69,8.18+cos(a)*1.68,0.2)
            lock.eulerAngles.z = -a
        }
        for s: CGFloat in [-1,1] {
            statue.oval(0.49,0.58,0.28,ivory,s*1.36,9.64,0.62)
            statue.oval(0.18,0.115,0.115,dark,s*0.625,8.54,1.864)
            statue.oval(0.475,0.134,0.2,white,s*0.65,8.78,1.795).eulerAngles.z = s*0.24
            statue.oval(0.67,0.5,0.56,white,s*0.44,7.94,2.01)
        }
        statue.oval(0.43,0.23,0.22,stone,0,8.16,2.49)
        statue.oval(0.6,0.35,0.46,dark,0,7.41,2.04)
        statue.oval(0.71,0.24,0.6,ivory,0,7.12,1.95)
        let water = solid(rgb(0.69,0.88,0.94),emissive:rgb(0.12,0.19,0.23))
        for strand in 0..<3 {
            func arc(_ i: Int) -> SCNVector3 {
                let t = CGFloat(i)/26
                return v3(CGFloat(strand-1)*(0.06+t*0.27),7.42+2.42*t-9.84*t*t,2.38+t*(13.5+CGFloat(strand)*0.45))
            }
            for j in 0..<26 { statue.rod(arc(j),arc(j+1),0.111+CGFloat(j)*0.002,water) }
        }
        statue.bake(into:scene.rootNode,at:v3(-70,0,-82),heading:1.96)
    }

    func gardenTower(_ x: CGFloat,_ z: CGFloat,_ h: CGFloat) {
        let n = SCNNode()
        let foliage = solid(rgb(0.13,0.31,0.163))
        let pink = solid(rgb(0.46,0.23,0.32),emissive:rgb(0.88,0.15,0.48))
        let violet = solid(rgb(0.33,0.23,0.36),emissive:rgb(0.38,0.15,0.82))
        nightMaterials += [pink,violet]
        n.rod(v3(0,0,0),v3(0,h-3,0),2.25,foliage,end:1.07,sides:16)
        for i in 0..<24 {
            let a = CGFloat(i) * .pi/12
            let m = i%2==0 ? pink : violet
            func p(_ r: CGFloat,_ y: CGFloat,_ angle: CGFloat) -> SCNVector3 { v3(sin(angle)*r,y,cos(angle)*r) }
            let u = p(1.53,h-8,a)
            let v = p(3.2,h-1,a+0.23)
            let w = p(7,h+2.6,a+0.36)
            n.rod(p(2.16,0,a-0.24),u,0.091,m,sides:5)
            n.rod(u,v,0.135,m,sides:5)
            n.rod(v,w,0.137,m,sides:5)
            for s: CGFloat in [-1,1] { n.rod(w,p(10.8,h+4.5+sin(3*a),a+0.36+s*0.16),0.089,m,sides:5) }
        }
        n.bake(into:scene.rootNode,at:v3(x,0,z))
        addCollider(Box(minX:x-2.2,maxX:x+2.2,minZ:z-2.2,maxZ:z+2.2))
    }
}
