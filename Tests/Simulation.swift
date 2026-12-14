import SceneKit
import AppKit

// Compiled only by test.sh. Uses the same simulation, input queue, geometry
// and renderer delegate as the app, with a fixed clock and isolated test lane.
extension Game {
    func runChecks() {
        var checks = 0
        func check(_ ok: @autoclosure () -> Bool, _ name: String) {
            if !ok() { print("FAILED",name); exit(1) }
            checks += 1
        }
        var time: Double = 1
        func frames(_ count: Int) {
            for _ in 0..<count {
                time += 1.0/60
                renderer(view,updateAtTime:time)
            }
        }
        func tap(_ key: UInt16) {
            enqueue(.press(key)); enqueue(.release(key)); frames(1)
        }
        check(!started && car == nil,"title")
        for stop in landmarks {
            check(!world.blocked(stop.x,stop.z),"accessible stop "+stop.name)
            for finish in landmarks {
                let p = CGPoint(x:stop.x,y:stop.z), q = CGPoint(x:finish.x,y:finish.z)
                let path = navigation.route(from:p,to:q)
                check(path.first == p && path.last == q,"route endpoints")
                for (x,y) in zip(path,path.dropFirst()) {
                    check(x.x == y.x || x.y == y.y,"route axes")
                    let midpoint = CGPoint(x:(x.x+y.x)/2,y:(x.y+y.y)/2)
                    check(!world.blocked(midpoint.x,midpoint.y),"midpoint \(stop.name) to \(finish.name)")
                }
            }
        }
        check(vehicles.count > 25 && peds.count > 25,"population")
        tap(36)
        check(started && !hud.play.isHidden,"Return starts shift")
        let clock = missionTime
        frames(12)
        check(clock == missionTime,"no fare timer on foot")
        tap(3)
        guard let cab = car else { print("FAILED initial taxi entry"); exit(1) }
        check(cab.kind == .taxi && wanted == 0,"start in nearby taxi")
        vehicles = [cab]; peds.removeAll(); cash.removeAll()
        enqueue(.press(13))
        frames(146)
        check(cab.speed > 11 && cab.x > -83,"accelerate")
        tap(3)
        check(car === cab,"no exit at speed")
        enqueue(.release(13)); enqueue(.press(1))
        while cab.speed > 0 { frames(1) }
        enqueue(.release(1)); frames(1)
        check(missionStage == 1,"passenger pickup after braking at \(cab.x)")
        tap(53)
        let pausedTime = tod
        frames(30)
        check(paused && pausedTime == tod,"pause")
        tap(53)
        tap(8)
        check(hood,"hood camera")
        let balance = money
        enqueue(.press(13))
        for _ in 0..<1200 {
            frames(1)
            if 200-cab.x < cab.speed*cab.speed/25.2 { break }
        }
        check(cab.x > 145 && cab.x < 199,"unobstructed waterfront drive \(cab.x)")
        check(money == balance-4,"two tolls")
        enqueue(.release(13)); enqueue(.press(1))
        while cab.speed > 0 { frames(1) }
        enqueue(.release(1)); frames(1)
        check(completed == 1 && money > balance,"fare paid \(cab.x)")
        tap(15)
        check(abs(cab.x+98)<0.01 && cab.speed == 0,"reset")
        enqueue(.press(1)); frames(36); enqueue(.release(1))
        check(cab.speed < 0 && cab.x < -98,"reverse")
        tap(15)
        enqueue(.press(13)); enqueue(.press(0)); frames(36)
        check(cab.h > .pi/2,"steering")
        enqueue(.release(0)); enqueue(.release(13)); enqueue(.press(49)); frames(40)
        check(cab.speed == 0,"handbrake")
        enqueue(.release(49)); tap(15); tap(3)
        check(car == nil && !player.isHidden && !world.blocked(px,pz),"safe exit")
        let start = CGPoint(x:px,y:pz)
        enqueue(.press(13)); frames(30); enqueue(.release(13))
        check(start.distance(to:CGPoint(x:px,y:pz)) > 0.9,"walking")
        tap(3)
        let sound = CityAudio()
        sound.update(self)
        var samples = [Float](repeating:0,count:4096)
        sound.render(&samples,4096)
        check(samples.allSatisfy { $0.isFinite && abs($0)<1 } && samples.contains { abs($0)>0.01 },"engine audio")
        tap(46)
        sound.update(self); sound.render(&samples,4096)
        check(samples.suffix(64).allSatisfy { abs($0)<0.001 },"mute")
        enqueue(.deactivate); frames(1)
        check(paused && keys.isEmpty,"focus loss clears input")
        print("PASS",checks,"checks including a full waterfront fare and audio")
    }
}
