import SceneKit

final class Weather {
    private let cloud = SCNNode()
    private let drops = SCNParticleSystem()
    private var asphalt: [SCNMaterial] = []
    private(set) var wetness: CGFloat = 0
    var raining = false
    private var previousNight: CGFloat = -1

    init() {
        let streak = makeImage(CGSize(width:32,height:32)) { _ in
            let g = NSGradient(colors:[NSColor(white:1,alpha:0),NSColor(white:1,alpha:0.86),NSColor(white:1,alpha:0)])
            g?.draw(in:CGRect(x:15,y:0,width:2,height:32),angle:90)
        }
        drops.particleImage = streak
        drops.emitterShape = SCNBox(width:35,height:0.01,length:35,chamferRadius:0)
        drops.birthLocation = .volume
        drops.emittingDirection = v3(0.12,-1,0.05)
        drops.spreadingAngle = 3
        drops.particleVelocity = 22
        drops.particleVelocityVariation = 3.5
        drops.particleLifeSpan = 0.55
        drops.particleSize = 0.54
        drops.particleSizeVariation = 0.16
        drops.particleColor = rgb(0.76,0.87,1,0.32)
        drops.blendMode = .alpha
        drops.orientationMode = .billboardScreenAligned
        drops.particleAngle = 6
        drops.loops = true
        drops.birthRate = 0
        drops.isLocal = false
        cloud.addParticleSystem(drops)
    }

    func register(_ m: SCNMaterial) {
        asphalt.append(m)
        m.setValue(Float(0),forKey:"wetness")
        m.setValue(Float(0),forKey:"nightMix")
        m.shaderModifiers = [.fragment: """
        #pragma arguments
        float wetness;
        float nightMix;
        #pragma declaration
        float streetHash(float2 p) {
            float3 q = fract(p.xyx * .1031);
            q += dot(q, q.yxz+33.33);
            return fract((q.x+q.y)*q.z);
        }
        #pragma body
        if (wetness > .001) {
            float3 w = (scn_frame.inverseViewTransform*float4(_surface.position,1.)).xyz;
            float3 ray = normalize((scn_frame.inverseViewTransform*float4(_surface.position,0.)).xyz);
            float2 cell = floor(w.xz*float2(12.,24.));
            float grain = streetHash(cell)-.5;
            float patch = .64+.16*sin(w.x*1.5+w.z*.43)+.13*cos(w.z*2.3-w.x)+grain*.37;
            float3 normal = normalize(float3(.038*grain,1.,.018*(streetHash(cell+4.)-.5)));
            float3 r = reflect(ray,normal);
            float3 sky = mix(float3(.35,.46,.57),float3(.023,.05,.099),nightMix);
            float fresnel = pow(1.-abs(ray.y),2.);
            // Project a reflected ray up to streetlamp height. The two sets of
            // lamps follow the same spacing as the horizontal and vertical roads.
            float2 hit = w.xz+r.xz*(7.5/max(.02,r.y));
            float ix = round((hit.x+262.)/40.);
            float iz = round((hit.y+40.)/140.);
            float2 hLamp = float2(ix*40.-262.,iz*140.-40.+(fract(ix*.5)-.25)*20.);
            float vx = round(hit.x/120.);
            float vz = round((hit.y+5.)/35.);
            float2 vLamp = float2(vx*120.+(fract(vz*.5)-.25)*20.,vz*35.-5.);
            float2 dh = (hit-hLamp)*float2(.32,1.);
            float2 dv = (hit-vLamp)*float2(1.,.32);
            float halo = exp(-min(dot(dh,dh),dot(dv,dv))*.22);
            float3 reflected = sky + float3(1.,.57,.23)*halo*nightMix;
            float amount = wetness * smoothstep(.28,.91,patch) * fresnel;
            _output.color.rgb = mix(_output.color.rgb*(1.-.21*wetness),reflected,amount*.77);
        }
        """]
    }

    func update(_ game: Game, dt: CGFloat) {
        let night = game.world.atmosphere.night
        let previous = wetness
        wetness = raining ? min(1,wetness+dt*0.55) : max(0,wetness-dt*0.21)
        if raining && cloud.parent == nil { game.scene.rootNode.addChildNode(cloud) }
        if !raining && wetness == 0 { cloud.removeFromParentNode() }
        if cloud.parent != nil {
            let f = game.car?.fwd ?? (0,0)
            let lead = (game.car?.speed ?? 0)*0.43
            cloud.position = v3(game.px+f.0*lead,12,game.pz+f.1*lead)
            drops.birthRate = raining ? 6800 : 0
        }
        if previous != wetness || abs(night-previousNight)>0.02 {
            for m in asphalt {
                m.setValue(Float(wetness),forKey:"wetness")
                m.setValue(Float(night),forKey:"nightMix")
            }
            previousNight = night
            game.scene.fogEndDistance = 605-225*wetness
        }
    }
}
