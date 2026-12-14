import AVFoundation

// Procedural four-cylinder, rolling noise, handbrake and dual-note horn.
// Only the audio thread owns the oscillator phases and smoothing state.
final class CityAudio {
    struct Mix {
        var hz: Float = 29
        var motor: Float = 0
        var road: Float = 0
        var skid: Float = 0
        var horn: Float = 0
        var siren: Float = 0
    }
    private let engine = AVAudioEngine()
    private let lock = NSLock()
    private var requested = Mix()
    private var target = Mix(), value = Mix()
    private var phase: Float = 0, clock: Float = 0, sweep: Float = 0
    private var noise: Float = 0
    private var seed: UInt32 = 728
    private var dt: Float = 1/48000
    private let tau: Float = 2 * .pi

    func start() {
        let format = engine.outputNode.outputFormat(forBus:0)
        guard format.channelCount > 0, format.sampleRate > 0,
              let mono = AVAudioFormat(standardFormatWithSampleRate:format.sampleRate,channels:1) else { return }
        dt = Float(1/format.sampleRate)
        let source = AVAudioSourceNode(format:mono) { [weak self] _,_,frames,output in
            guard let self = self, let data = output.pointee.mBuffers.mData else { return noErr }
            self.render(data.assumingMemoryBound(to:Float.self),Int(frames))
            return noErr
        }
        engine.attach(source)
        engine.connect(source,to:engine.mainMixerNode,format:mono)
        do { try engine.start() } catch { NSLog("Audio unavailable: %@",error.localizedDescription) }
    }

    func update(_ g: Game) {
        var mix = Mix()
        if !g.muted && !g.paused && g.started {
            if let car = g.car {
                let speed = abs(car.speed)
                let gear: CGFloat = speed < 9 ? 1.0 : (speed < 16 ? 0.68 : (speed < 25 ? 0.49 : 0.36))
                let throttle = g.down(13) || g.down(126) || car.speed < -0.1
                mix.hz = Float(speed * gear) * 8 + (throttle ? 35 : 28)
                mix.motor = throttle ? 0.105 : 0.046
                mix.road = Float(speed)*0.0027
                mix.skid = min(0.09,Float(abs(car.slip))*0.025)
            }
            mix.road += Float(g.world.weather.wetness)*0.075
            if g.hornCool > 0.25 { mix.horn = 0.104 }
            for p in g.police {
                mix.siren = max(mix.siren,0.077/(1+Float(hypot(p.x-g.px,p.z-g.pz))*0.044))
            }
        }
        lock.lock(); requested = mix; lock.unlock()
    }

    func render(_ data: UnsafeMutablePointer<Float>, _ count: Int) {
        if lock.try() { target = requested; lock.unlock() }
        let fade = dt*85
        for i in 0..<count {
            value.hz += (target.hz-value.hz)*dt*12
            value.motor += (target.motor-value.motor)*fade
            value.road += (target.road-value.road)*fade
            value.skid += (target.skid-value.skid)*fade
            value.horn += (target.horn-value.horn)*fade
            value.siren += (target.siren-value.siren)*fade
            clock += dt
            if clock >= 2 { clock -= 2 }
            phase += dt*tau*value.hz
            if phase >= tau*2 { phase -= tau*2 }
            sweep += dt*tau*(735+215*sin(clock*tau))
            if sweep >= tau { sweep -= tau }
            seed = 1664525 &* seed &+ 1013904223
            let white = Float(seed >> 8)/8388608-1
            noise += 0.18*(white-noise)
            let pulse = sin(phase)+0.41*sin(phase*2)+0.24*sin(phase*3.5)+0.12*sin(phase*6)
            let motor = value.motor*(pulse+noise*0.35)
            let asphalt = value.road*noise+value.skid*(0.4*white+sin(clock*tau*914+noise*0.6))
            let horn = value.horn*(sin(clock*tau*410)+sin(clock*tau*515))
            data[i] = motor+asphalt+horn+value.siren*sin(sweep)
        }
    }
}
