import SceneKit

// Cross sections are measured from the road in metres. Positive Z is forward.
private func coachwork(_ sections: [(CGFloat,CGFloat,CGFloat,CGFloat)], _ m: SCNMaterial) -> SCNNode {
    var points = [SCNVector3]()
    var normals = [SCNVector3]()
    var faces = [Int32]()
    let count = 24
    for (y,half,back,front) in sections {
        for k in 0..<count {
            let a = 2*CGFloat.pi*CGFloat(k)/CGFloat(count)
            func rounded(_ f: CGFloat) -> CGFloat { (f < 0 ? -1 : 1)*pow(abs(f),0.36) }
            let x = half*rounded(cos(a))
            let z = (back+front)/2+(front-back)/2*rounded(sin(a))
            points.append(v3(x,y,z))
        }
    }
    for j in sections.indices {
        for k in 0..<count {
            let i = j*count+k
            let l = j*count+(k+count-1)%count, r = j*count+(k+1)%count
            let b = max(0,j-1)*count+k, t = min(sections.count-1,j+1)*count+k
            let u = SIMD3<Float>(points[t])-SIMD3<Float>(points[b])
            let v = SIMD3<Float>(points[r])-SIMD3<Float>(points[l])
            normals.append(SCNVector3(simd_normalize(simd_cross(u,v))))
            if j > 0 { faces += [b,i,r,b,r,r-count].map(Int32.init) }
        }
    }
    let start = (sections.count-1)*count
    for i in 1..<(count-1) {
        faces += [start,start+i+1,start+i,0,i,i+1].map(Int32.init)
    }
    let g = SCNGeometry(sources:[SCNGeometrySource(vertices:points),SCNGeometrySource(normals:normals)],
                        elements:[SCNGeometryElement(indices:faces,primitiveType:.triangles)])
    g.firstMaterial = m
    return SCNNode(geometry:g)
}

private func finish(_ color: NSColor, glass: Bool = false) -> SCNMaterial {
    let m = solid(color,shiny:true)
    m.shininess = 0.68
    m.specular.contents = rgb(0.84,0.85,0.86)
    m.shaderModifiers = [.surface: """
    #pragma body
    float3 v = normalize(-_surface.position);
    float3 ref = (scn_frame.inverseViewTransform * float4(reflect(-v,_surface.normal),0.)).xyz;
    float grazing = pow(1.-saturate(dot(v,_surface.normal)),3.);
    float az = atan2(ref.x,ref.z);
    float blocks = floor(az*8.);
    float h = .04+.39*fract(sin(blocks*37.72)*721.2);
    float sky = smoothstep(h-.014,h+.014,ref.y);
    float3 tint = mix(float3(.06,.095,.14),mix(float3(.87,.91,.96),float3(.21,.39,.64),saturate(ref.y)),sky);
    float detail = step(.86,fract(ref.y*56.))*step(.5,fract(az*48.));
    tint += (1.-sky)*detail*.17*step(0.,ref.y);
    _surface.diffuse.rgb = mix(_surface.diffuse.rgb,tint,\(glass ? "0.44" : "0.105")+grazing*.46);
    """]
    return m
}

final class MotorPool {
    private let trim = solid(rgb(0.055,0.065,0.075))
    private let alloy = solid(rgb(0.73,0.76,0.79),shiny:true)
    private let glass = finish(rgb(0.055,0.105,0.16),glass:true)
    private let sign = decal("TAXI",rgb(1,0.87,0.24),rgb(0.055,0.068,0.08),aspect:3.4,lit:0.68)
    private let plate = decal("SH  4821 K",rgb(0.98,0.83,0.28),rgb(0.045,0.05,0.06),aspect:4.35,lit:0.29)
    private let service = decal("BAY   CAB",rgb(0.06,0.11,0.16),.white,aspect:4.6)
    private let patrol = decal("POLICE",rgb(0.09,0.18,0.43),.white,aspect:4.6)
    private var templates = [String:SCNNode]()
    private lazy var wheel: SCNNode = {
        let n = SCNNode()
        n.rod(v3(-0.12,0,0),v3(0.12,0,0),0.338,solid(rgb(0.045,0.046,0.05)),sides:24)
        n.rod(v3(-0.124,0,0),v3(0.124,0,0),0.226,alloy,sides:24)
        n.rod(v3(-0.127,0,0),v3(0.127,0,0),0.197,trim,sides:20)
        for i in 0..<5 {
            n.box(0.26,0.422,0.028,alloy,0,0,0).eulerAngles.x = CGFloat(i) * .pi/5
        }
        n.rod(v3(-0.134,0,0),v3(0.134,0,0),0.07,alloy)
        return n.flattenedClone()
    }()

    func build(_ color: NSColor, _ kind: VKind) -> (SCNNode,[SCNNode]) {
        let key = "\(kind)-\(color)"
        let root = SCNNode()
        let body = SCNNode()
        body.name = "suspension"
        root.addChildNode(body)
        if templates[key] == nil {
            let n = SCNNode()
            let paint = finish(color)
            n.addChildNode(coachwork([
                (0.215,0.77,-2.08,2.07),(0.29,0.89,-2.23,2.21),
                (0.52,0.922,-2.274,2.272),(0.73,0.924,-2.25,2.245),
                (0.84,0.912,-2.21,2.16),(0.925,0.882,-2.16,1.86),
                (0.97,0.834,-2.04,1.26),(0.978,0.72,-1.71,0.9)
            ],paint))
            n.addChildNode(coachwork([
                (0.939,0.856,-1.822,1.26),(1.04,0.835,-1.685,1.11),
                (1.366,0.704,-1.09,0.54),(1.435,0.652,-0.94,0.42)
            ],glass))
            n.addChildNode(coachwork([(1.374,0.706,-1.105,0.55),(1.448,0.665,-0.96,0.418),(1.48,0.555,-0.82,0.31)],paint))
            n.box(1.68,0.13,0.055,trim,0,0.32,-2.206,0.026)
            n.box(1.75,0.047,0.06,alloy,0,0.88,-2.19,0.015)
            n.box(1.74,0.09,0.065,paint,0,0.966,-2.108,0.03)
            n.box(0.58,0.16,0.045,trim,0,0.545,-2.275)
            n.part(SCNPlane(width:0.54,height:0.126),plate,0,0.55,-2.301).eulerAngles.y = .pi
            n.box(0.88,0.28,0.034,trim,0,0.62,2.27,0.016)
            for k in 0..<4 { n.box(0.79,0.016,0.02,alloy,0,0.55+CGFloat(k)*0.05,2.29) }
            for s: CGFloat in [-1,1] {
                n.box(0.05,0.072,3.91,trim,0.895*s,0.3,0)
                n.box(0.046,0.027,2.78,alloy,0.85*s,0.97,-0.23)
                n.rod(v3(0.8*s,0.96,1.215),v3(0.65*s,1.41,0.49),0.049,paint)
                n.rod(v3(0.78*s,0.95,-1.755),v3(0.63*s,1.412,-1.014),0.096,paint)
                n.rod(v3(0.852*s,0.96,-0.224),v3(0.69*s,1.409,-0.26),0.054,trim)
                n.box(0.025,0.595,0.012,trim,0.918*s,0.61,-0.23)
                for z: CGFloat in [-1.032,-0.063] { n.box(0.043,0.037,0.184,alloy,0.926*s,0.828,z,0.017) }
                n.oval(0.174,0.079,0.108,paint,0.986*s,1.035,0.863)
                n.oval(0.129,0.057,0.044,glass,0.992*s,1.038,0.799)
                n.box(0.45,0.19,0.115,trim,s*0.621,0.741,-2.185,0.042)
                n.box(0.4,0.143,0.09,trim,s*0.628,0.744,2.183,0.033)
                n.rod(v3(s*0.59,0.29,-2.18),v3(s*0.59,0.29,-2.255),0.062,alloy)
                for z: CGFloat in [-1.397,1.397] {
                    n.rod(v3(s*0.83,0.34,z),v3(s*0.931,0.34,z),0.373,trim,sides:24)
                }
                if kind != .civil {
                    let stripe = kind == .police ? solid(rgb(0.055,0.16,0.44)) : trim
                    n.box(0.026,0.162,2.04,stripe,0.92*s,0.643,0)
                    n.part(SCNPlane(width:0.72,height:0.154),kind == .police ? patrol : service,0.938*s,0.645,0.38).eulerAngles.y = s * .pi/2
                }
            }
            if kind == .taxi {
                n.box(0.678,0.203,0.233,trim,0,1.568,-0.223,0.048)
                for s: CGFloat in [-1,1] {
                    n.part(SCNPlane(width:0.612,height:0.17),sign,0,1.572,-0.223+0.119*s).eulerAngles.y = s < 0 ? .pi : 0
                }
            }
            templates[key] = n.flattenedClone()
        }
        body.addChildNode(templates[key]!.clone())
        root.patch(2.83,5.9,contactShadow,0,0.042,0)
        let tail = solid(rgb(0.48,0.018,0.016),emissive:rgb(1,0.018,0.006))
        let head = solid(rgb(0.8,0.84,0.9),emissive:rgb(0.93,0.97,1))
        var bars: [SCNNode] = []
        for s: CGFloat in [-1,1] {
            body.box(0.4,0.088,0.09,tail,s*0.623,0.777,-2.205,0.031).name = "tail"
            body.box(0.28,0.035,0.065,tail,s*0.57,0.692,-2.23,0.014)
            body.box(0.355,0.095,0.076,head,s*0.624,0.745,2.211,0.031).name = "head"
            for z: CGFloat in [-1.397,1.397] {
                let pivot = SCNNode()
                pivot.name = z > 0 ? "front" : "rear"
                pivot.position = v3(s*0.822,0.345,z)
                pivot.addChildNode(wheel.clone())
                root.addChildNode(pivot)
            }
            if kind == .police {
                let light = s < 0 ? rgb(1,0.035,0.02) : rgb(0.045,0.22,1)
                bars.append(body.box(0.48,0.138,0.236,solid(light,emissive:light),s*0.26,1.537,-0.2,0.036))
            }
        }
        return (root,bars)
    }
}
