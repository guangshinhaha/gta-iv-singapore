import AppKit
import SceneKit

final class GameView: SCNView {
    weak var game: Game?
    override var acceptsFirstResponder: Bool { true }
    override func keyDown(with event: NSEvent) { if !event.isARepeat { game?.enqueue(.press(event.keyCode)) } }
    override func keyUp(with event: NSEvent) { game?.enqueue(.release(event.keyCode)) }
    override func flagsChanged(with event: NSEvent) { game?.enqueue(.shift(event.modifierFlags.contains(.shift))) }
    override func mouseDragged(with event: NSEvent) { game?.enqueue(.drag(event.deltaX,event.deltaY)) }
    override func rightMouseDragged(with event: NSEvent) { game?.enqueue(.drag(event.deltaX,event.deltaY)) }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    var game: Game!
    var snapPath: String?
    var snapTime: CGFloat = 0
    var snapPos: (CGFloat, CGFloat, CGFloat)?

    func applicationDidFinishLaunching(_ n: Notification) {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--snap"), i + 1 < args.count { snapPath = args[i + 1] }
        let rect = NSRect(x: 0, y: 0, width: 1280, height: 800)
        window = NSWindow(contentRect: rect, styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "Bay Shift — Singapore"
        window.contentMinSize = NSSize(width:800,height:530)
        window.center()
        let view = GameView(frame: rect)
        view.autoresizingMask = [.width, .height]
        window.contentView = view
        let world = World()
        world.build()
        let hud = HUD(size: rect.size)
        hud.buildMap(world: world)
        game = Game(view: view, world: world, hud: hud)
        view.game = game
        #if SIMULATION_TESTS
        if args.contains("--self-test") { game.runChecks(); exit(0) }
        #endif
        if snapPath == nil { window.makeKeyAndOrderFront(nil) } else { window.orderBack(nil) }
        window.makeFirstResponder(view)
        if snapPath == nil { NSApp.activate(ignoringOtherApps: true) }

        if let i = args.firstIndex(of: "--at"), i + 3 < args.count {
            game.px = CGFloat(Double(args[i + 1])!); game.pz = CGFloat(Double(args[i + 2])!); game.camYaw = CGFloat(Double(args[i + 3])!)
        }
        if let i = args.firstIndex(of: "--tod"), i + 1 < args.count { game.tod = CGFloat(Double(args[i + 1])!) }
        if args.contains("--start") || (snapPath != nil && !args.contains("--title")) { game.started = true; hud.hideTitle() }
        if args.contains("--drive") { game.toggleVehicle() }
        world.weather.raining = args.contains("--rain")
        game.hood = args.contains("--hood")
        game.paused = args.contains("--pause")
        game.applyTime()
        if snapPath == nil && !args.contains("--silent") { game.audio = CityAudio(); game.audio?.start() }
        game.beginRendering()
        if let p = snapPath {
            let wait = args.contains("--wait") ? 3.0 : 1.5
            DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
                print("Frames:",view.game?.frames ?? -1)
                let img = view.snapshot()
                if let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: p))
                }
                NSApp.terminate(nil)
            }
        }
    }
    func applicationDidResignActive(_ notification: Notification) { if snapPath == nil { game?.enqueue(.deactivate) } }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }
}

if let i = CommandLine.arguments.firstIndex(of: "--make-icon") {
    let dir = CommandLine.arguments[i + 1]
    try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
    let img = makeImage(CGSize(width: 1024, height: 1024)) { r in
        NSGradient(colors: [rgb(0.98, 0.5, 0.25), rgb(0.5, 0.15, 0.4), rgb(0.05, 0.08, 0.25)])?.draw(in: r, angle: 90)
        fillRect(CGRect(x: 120, y: 200, width: 120, height: 420), rgb(0.1, 0.1, 0.2))
        fillRect(CGRect(x: 300, y: 200, width: 100, height: 560), rgb(0.1, 0.1, 0.2))
        fillRect(CGRect(x: 460, y: 200, width: 110, height: 500), rgb(0.1, 0.1, 0.2))
        fillRect(CGRect(x: 280, y: 740, width: 340, height: 46), rgb(0.12, 0.12, 0.22))
        let a: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 230, weight: .black), .foregroundColor: NSColor.white]
        NSString(string: "SG").draw(at: CGPoint(x: 600, y: 130), withAttributes: a)
        NSString(string: "BS").draw(at: CGPoint(x: 620, y: 360), withAttributes: [.font: NSFont.systemFont(ofSize: 160, weight: .black), .foregroundColor: rgb(1, 0.85, 0.2)])
    }
    let tiff = img.tiffRepresentation!
    let rep = NSBitmapImageRep(data: tiff)!
    let png = rep.representation(using: .png, properties: [:])!
    for s in [16, 32, 64, 128, 256, 512, 1024] {
        let out = NSImage(size: CGSize(width: s, height: s))
        out.lockFocus(); img.draw(in: CGRect(x: 0, y: 0, width: s, height: s)); out.unlockFocus()
        let p = NSBitmapImageRep(data: out.tiffRepresentation!)!.representation(using: .png, properties: [:])!
        try? p.write(to: URL(fileURLWithPath: "\(dir)/icon_\(s)x\(s).png"))
        if s <= 512 { try? p.write(to: URL(fileURLWithPath: "\(dir)/icon_\(s / 2)x\(s / 2)x.png")) }
    }
    _ = png
    exit(0)
}
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let menu = NSMenu()
let appItem = NSMenuItem()
menu.addItem(appItem)
let sub = NSMenu()
sub.addItem(NSMenuItem(title: "Quit Bay Shift", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
let fs = NSMenuItem(title: "Toggle Full Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
fs.keyEquivalentModifierMask = [.command, .control]
sub.addItem(fs)
appItem.submenu = sub
app.mainMenu = menu
let delegate = AppDelegate()
app.delegate = delegate
app.run()
