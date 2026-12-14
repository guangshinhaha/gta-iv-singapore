import SceneKit

func blend(_ a: NSColor, _ b: NSColor, _ t: CGFloat) -> NSColor {
    let k = max(0, min(1, t))
    return rgb(a.redComponent * (1-k) + b.redComponent * k,
               a.greenComponent * (1-k) + b.greenComponent * k,
               a.blueComponent * (1-k) + b.blueComponent * k)
}

// The sky and the bay use the same sun and horizon in world space. Metal shader
// modifiers receive linear colours. Horizon fog on the surrounding buildings
// uses the equivalent display-space colour.
final class Atmosphere {
    let sky = SCNNode()
    let skyMaterial = SCNMaterial()
    let sea = SCNMaterial()
    private var lastHour: CGFloat = -1
    private(set) var night: CGFloat = 0
    private static let noise = """
    #pragma arguments
    float3 zenith;
    float3 horizon;
    float3 solar;
    float twilight;
    float dark;
    #pragma declaration
    float hashBay(float2 p) {
        float3 q = fract(p.xyx * float3(0.1031,0.11369,0.13787));
        q += dot(q, q.yzx + 19.19);
        return fract((q.x + q.y) * q.z);
    }
    float noiseBay(float2 p) {
        float2 i = floor(p), f = fract(p);
        f = f*f*(3.-2.*f);
        return mix(mix(hashBay(i), hashBay(i+float2(1,0)), f.x),
                   mix(hashBay(i+float2(0,1)), hashBay(i+1.), f.x), f.y);
    }
    float cloudBay(float2 p) {
        float v = 0., a = .5;
        for(int i=0; i<6; ++i) {
            v += noiseBay(p)*a;
            p = float2(p.x*1.62-p.y*1.26,p.y*1.62+p.x*1.26)+5.7;
            a *= .5;
        }
        return v;
    }
    #pragma body
    float3 ray = normalize((scn_frame.inverseViewTransform * float4(_surface.position,0.)).xyz);
    float t = scn_frame.time;
    """
    init() {
        sky.geometry = SCNSphere(radius: 38)
        skyMaterial.isDoubleSided = true
        skyMaterial.lightingModel = .lambert
        skyMaterial.writesToDepthBuffer = false
        skyMaterial.shaderModifiers = [.fragment: Self.noise + """

        float y = max(ray.y,0.);
        float3 skyRGB = mix(horizon, zenith, 1.-exp(-y*4.7));
        float dp = max(dot(ray,solar),0.);
        float3 glow = mix(float3(1.,.93,.8),float3(1.,.38,.105),twilight);
        skyRGB += glow * (pow(dp,8.)*.35 + pow(dp,90.)*.52) * (1.-dark);
        float2 uv = ray.xz/(y+.08)*1.37 + float2(t*.006,0);
        float c = cloudBay(uv);
        float cover = smoothstep(.45,.73,c)*smoothstep(.015,.16,y);
        float3 clouds = mix(float3(.94,.956,1.),float3(.32,.41,.54),smoothstep(.49,.82,c));
        clouds = mix(clouds, mix(float3(1.,.63,.39),float3(.18,.16,.24),smoothstep(.45,.75,c)), twilight);
        skyRGB = mix(skyRGB,mix(clouds,float3(.021,.034,.067),dark),cover*.87);
        skyRGB += glow * (1.-dark) * (1.-cover*.93) * (smoothstep(.99983,.9999,dp)*2. + .36*pow(dp,1250.));
        float2 st = ray.xz/(y+.3)*310.;
        skyRGB += dark * smoothstep(.1,.6,y)*step(.996,hashBay(floor(st))) * (1.-smoothstep(.05,.33,length(fract(st)-.5)))*.45;
        _output.color = float4(skyRGB,1.);
        """]
        sky.geometry?.firstMaterial = skyMaterial
        sky.castsShadow = false
        sky.renderingOrder = -100
        sea.lightingModel = .lambert
        sea.shaderModifiers = [.fragment: Self.noise + """

        float2 wp = (scn_frame.inverseViewTransform * float4(_surface.position,1.)).xz;
        float2 p = wp * float2(1.4,4.);
        float ripple = noiseBay(p+float2(t*.43,t)) + .42*noiseBay(p*2.4-t*1.3) + .22*noiseBay(p*5.+t);
        float3 normal = normalize(float3(.053*(noiseBay(p*.9-t)-.5),1.,.14*(ripple-.82)));
        float3 r = reflect(ray, normal);
        float fresnel = pow(1.-abs(ray.y),4.);
        float3 deep = mix(float3(.012,.14,.168),float3(.002,.018,.042),dark);
        float3 reflected = mix(horizon,zenith,smoothstep(0.,.55,r.y));
        float3 seaRGB = mix(deep,reflected,.12+.52*fresnel) * (.56+.47*ripple);
        // Trace the reflected ray against the hotel frontage and sky deck.
        // The wave normal breaks the reflection into short vertical streaks.
        float travel = (171.-wp.x)/max(.0001,r.x);
        float2 hit = float2(wp.y+r.z*travel,r.y*travel);
        float bayZ = abs(hit.x+153.);
        float span = abs(fract((hit.x+153.)/36.+.5)-.5)*36.;
        if (r.x>0. && hit.y>0. && hit.y<96.5 && ((bayZ<49. && span<12.6) || (hit.y>92. && bayZ<68.))) {
            float win = step(.65,hashBay(floor(hit/3.1)));
            float3 tower = mix(float3(.062,.122,.156),float3(.013,.033,.07)+float3(.78,.51,.26)*win,dark);
            if (hit.y>92.) tower = mix(float3(.56,.49,.44),float3(1.,.64,.31),dark);
            seaRGB = mix(seaRGB,tower,.68*fresnel);
        }
        float shine = max(0.,dot(r,solar));
        seaRGB += float3(1.,.67,.32)*(pow(shine,625.)*1.4+.3*pow(shine,30.))*(1.-dark);
        float column = noiseBay(float2(atan2(r.x,r.z)*70.,.5));
        seaRGB += float3(.95,.55,.26)*dark*smoothstep(.72,.94,column)*smoothstep(.7,1.26,ripple)*fresnel;
        _output.color = float4(seaRGB,1.);
        """]
    }

    func update(_ hour: CGFloat, _ world: World, _ sun: SCNNode, _ ambient: SCNNode) {
        guard abs(hour-lastHour) > 0.003 else { return }
        lastHour = hour
        let a = (hour - 7) * .pi / 12
        let elevation = sin(a)
        let day = max(0,min(1,elevation * 2.8))
        let dusk = max(0,1-abs(elevation)*3.6)
        night = max(0,min(1,0.37-elevation*3.9))
        let top = blend(blend(rgb(0.14,0.44,0.76),rgb(0.24,0.28,0.52),dusk),rgb(0.024,0.049,0.13),night)
        let haze = blend(blend(rgb(0.82,0.9,0.94),rgb(1,0.62,0.39),dusk),rgb(0.16,0.23,0.34),night)
        let dir = v3(-cos(a)*0.68, elevation, cos(a)*0.733)
        func linear(_ c: NSColor) -> NSValue {
            NSValue(scnVector3: v3(pow(c.redComponent,2.2),pow(c.greenComponent,2.2),pow(c.blueComponent,2.2)))
        }
        for mat in [skyMaterial, sea] {
            mat.setValue(linear(top), forKey:"zenith")
            mat.setValue(linear(haze), forKey:"horizon")
            mat.setValue(NSValue(scnVector3: dir), forKey:"solar")
            mat.setValue(Float(dusk), forKey:"twilight")
            mat.setValue(Float(night), forKey:"dark")
        }
        world.scene.fogColor = haze
        world.scene.background.contents = haze
        sun.light?.intensity = (720 + day*620) * (1-night) + 155 * night
        sun.light?.color = blend(blend(rgb(1,0.96,0.87),rgb(1,0.66,0.4),dusk),rgb(0.51,0.67,1),night)
        ambient.light?.intensity = 660 + day*55 - night*180
        ambient.light?.color = blend(rgb(0.86,0.92,1),rgb(0.62,0.73,0.95),night)
        sun.eulerAngles = v3(-max(0.32,asin(max(0,elevation))),atan2(dir.x,dir.z),0)
        for m in world.nightOverlays { m.transparency = night }
        for m in world.nightMaterials { m.emission.intensity = night }
    }
}
