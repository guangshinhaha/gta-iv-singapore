import SceneKit

enum SignalPhase {
    case green, amber, red
    static func phase(_ t: CGFloat, alongX: Bool) -> SignalPhase {
        let s = (t+(alongX ? 0 : 12)).truncatingRemainder(dividingBy:24)
        return s < 9 ? .green : s < 11 ? .amber : .red
    }
}

final class Signals {
    private let lamps = [rgb(1,0.04,0.03),rgb(1,0.58,0.02),rgb(0.02,0.91,0.42)]
    private lazy var palettes = (0...1).map { _ in lamps.map { solid(rgb(0.08,0.08,0.075),emissive:$0) } }
    private var previous: [SignalPhase] = [.red,.red]
    func build(_ world: World) {
        let black = solid(rgb(0.08,0.09,0.096))
        let steel = solid(rgb(0.27,0.28,0.29))
        for x in world.roadXs { for z in world.roadZs {
            for i in 0..<4 {
                if i == 2 && z == -40 && abs(x)<240 { continue }
                let n = SCNNode()
                let a = CGFloat(i) * .pi/2
                // Each light faces the incoming lane, just outside the kerb.
                let sx = x-7.85*cos(a)+10.7*sin(a)
                let sz = z+7.85*sin(a)+10.7*cos(a)
                n.rod(v3(0,0,0),v3(0,4,0),0.083,steel)
                n.box(0.51,1.35,0.29,black,0,3.58,0,0.058)
                for j in 0..<3 {
                    let mat = palettes[i%2][j]
                    n.oval(0.175,0.175,0.059,mat,0,3.98-CGFloat(j)*0.4,0.148)
                }
                n.bake(into:world.scene.rootNode,at:v3(sx,0,sz),heading:a)
                world.addCollider(Box(minX:sx-0.1,maxX:sx+0.1,minZ:sz-0.1,maxZ:sz+0.1))
            }
        } }
        update(0)
    }
    func update(_ t: CGFloat) {
        for i in 0...1 {
            let phase = SignalPhase.phase(t,alongX:i==1)
            if phase == previous[i] && t != 0 { continue }
            previous[i] = phase
            for (j,m) in palettes[i].enumerated() {
                m.emission.intensity = [SignalPhase.red,.amber,.green][j] == phase ? 1 : 0.025
            }
        }
    }
}

extension Game {
    func makeTraffic(taxi: Bool) -> Vehicle? {
        for _ in 0..<80 {
            let i = Int.random(in:0..<4), j = Int.random(in:0..<2)
            let route = loopRoute(i:i,j:j,clockwise:Bool.random())
            let k = Int.random(in:0..<4)*2
            let p = route[k], q = route[k+1]
            let t = CGFloat.random(in:0.12...0.84)
            let x = p.x+(q.x-p.x)*t, z = p.y+(q.y-p.y)*t
            if abs(z+43.2)<1 && x < 0 { continue }
            if vehicles.contains(where:{ hypot($0.x-x,$0.z-z)<13 }) { continue }
            let h = atan2(q.x-p.x,q.y-p.y)
            let v = addVehicle(x,z,h,kind:taxi ? .taxi : .civil)
            v.route = route; v.ri = k+1
            v.cruise = CGFloat.random(in:8...13)
            v.speed = min(6,v.cruise)
            return v
        }
        return nil
    }

    func updateTraffic(_ dt: CGFloat) {
        trafficTime += dt
        world.signals.update(trafficTime)
        let all = vehicles+police
        for v in vehicles where v !== car && !v.route.isEmpty {
            let next = v.route[v.ri]
            let dx = next.x-v.x, dz = next.y-v.z
            let distance = hypot(dx,dz)
            let corner = v.ri%2 == 0
            let f = v.fwd
            var desired = v.cruise
            let phase = SignalPhase.phase(trafficTime,alongX:abs(f.0)>0.7)
            if !corner && phase != .green && distance > 2.5 && (phase == .red || distance > 8) {
                desired = min(desired,sqrt(10*max(0,distance-4.1)))
            }
            if corner { desired = min(desired,5.6) }
            else { desired = min(desired,5.6+0.36*distance) }
            // Follow the car ahead and leave room for its rear bumper.
            for o in all where o !== v {
                let ox = o.x-v.x, oz = o.z-v.z
                let along = ox*f.0+oz*f.1
                if along > 0 && along < 26 && abs(ox*f.1-oz*f.0)<2.12 {
                    let lead = max(0,o.speed*cos(o.h-v.h))
                    desired = min(desired,max(0,lead+(along-6.3)*0.9))
                }
            }
            if car == nil {
                let ahead = (px-v.x)*f.0+(pz-v.z)*f.1
                if ahead > 0 && ahead < 13 && abs((px-v.x)*f.1-(pz-v.z)*f.0)<1.6 { desired = 0 }
            }
            if v.hitCooldown>0 { desired = 0; v.hitCooldown -= dt }
            v.braking = desired+0.4 < v.speed || desired < 0.1
            v.speed += max(-10*dt,min(3.7*dt,desired-v.speed))
            if distance < 0.45 {
                v.ri = (v.ri+1)%v.route.count
                continue
            }
            let speed = min(distance,v.speed*dt)
            v.x += dx/distance*speed; v.z += dz/distance*speed
            let yaw = wrapAngle(atan2(dx,dz)-v.h)
            v.steering = min(0.46,max(-0.46,yaw))
            v.h = wrapAngle(v.h+yaw*min(1,dt*7))
            v.sync()
        }
    }
}
