import AppKit
import AVFoundation

let args = CommandLine.arguments
if args.count == 3 && args[1] == "--render" {
    let dir = URL(fileURLWithPath: args[2], isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    var reference = [Int]()
    for mode in 0...4 {
        let box = Instrument()
        box.reset(demo: true)
        box.fixed = mode == 0
        box.material = box.fixed ? 3 : mode-1
        let title = box.fixed ? "Fixed" : Instrument.names[box.material]
        var times = [Int]()
        for i in 0..<2880 {
            let n = box.hits
            box.tick()
            if box.hits != n { times.append(i) }
        }
        if mode == 0 { reference = times }
        precondition(times == reference && times.count > 22)
        let audio = box.samples()
        let peak = audio.map(abs).max()!
        precondition(audio.allSatisfy(\.isFinite) && peak > 0.05 && peak < 0.9)
        print(title, box.hits, "contacts, peak", peak)
        try saveWave(audio, to: dir.appendingPathComponent(title + ".wav"))
        if mode == 0 {
            for i in 2880..<7296 {
                box.tick()
                if i >= 7190 {
                    let tape = box.samples()
                    let levels = box.scope
                    for j in 0..<144 {
                        let k = tape.count-(144-j)*128
                        precondition(levels[j] == tape[k..<(k+128)].map(abs).max()!)
                    }
                }
            }
        }
    }
    exit(0)
}

let app = NSApplication.shared
let playfield = Panel(frame:Rect(x:0,y:0,width:width,height:height))

func raster(_ w: Int, _ h: Int, _ draw: () -> Void) -> NSBitmapImageRep {
    let image = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:w,pixelsHigh:h,bitsPerSample:8,
                                 samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,
                                 bytesPerRow:w*4,bitsPerPixel:32)!
    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep:image)!.cgContext
    NSGraphicsContext.current = NSGraphicsContext(cgContext:ctx,flipped:true)
    ctx.translateBy(x:0,y:Double(h));ctx.scaleBy(x:1,y:-1)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return image
}
if args.count == 3 && args[1] == "--icon" {
    let image = raster(1024,1024) {
        box(Rect(x:85,y:85,width:854,height:854),190,color(0x151A1C),color(0x323734))
        glow(Point(x:512,y:512),411,color(0xFC9720,0.22))
        logo(Point(x:512,y:512),304,color(0xFFB94C))
    }
    try image.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:args[2]))
    exit(0)
}
if args.count == 3 && args[1] == "--poster" {
    playfield.unit.reset(demo:true)
    for _ in 0..<1190 {playfield.unit.tick()}
    let image = raster(1080,710) {playfield.paint()}
    try image.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:args[2]))
    exit(0)
}

if args.count == 3 && args[1] == "--film" {
    let dir = URL(fileURLWithPath:args[2],isDirectory:true)
    let unit = playfield.unit
    for part in 0..<6 {
        unit.reset(demo:part < 2)
        unit.material = part < 2 ? 3 : part-2
        unit.fixed = part == 0
        let phrases = ["A   /   One sound for every collision", "B   /   Same throws. Each hit shapes the sound."]
        playfield.caption = part < 2 ? phrases[part] : Instrument.names[part-2]+"   /   Same eight strikes"
        for frame in 0..<(part < 2 ? 180 : 75) {
            try autoreleasepool {
                if part >= 2 && frame % 7 == 0 && frame < 56 {
                    let k = frame/7
                    let key = [0,1,2,3,4,7,6,2][k]
                    unit.hit(Double(key)*tau/12, speed:[4.5,2.6,3.2,4.2,2.6,2.5,3.5,4.3][k])
                }
                for _ in 0..<8 { unit.tick() }
                let bitmap = raster(1080,710) {playfield.paint()}
                try FileHandle.standardOutput.write(contentsOf:Data(bytes:bitmap.bitmapData!,count:1080*710*4))
            }
        }
        try saveWave(unit.samples(),to:dir.appendingPathComponent("part\(part).wav"))
    }
    exit(0)
}

final class Delegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        let sub = NSMenu()
        sub.addItem(withTitle:"Quit Resonant",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let root = NSMenuItem()
        root.submenu = sub
        menu.addItem(root)
        app.mainMenu = menu
        window = NSWindow(contentRect:playfield.bounds,styleMask:[.titled,.closable,.miniaturizable,.resizable],
                          backing:.buffered,defer:false)
        window.title = "Resonant"
        window.appearance = NSAppearance(named:.darkAqua)
        window.contentView = playfield
        window.contentMinSize = NSSize(width:810,height:532.5)
        window.contentAspectRatio = NSSize(width:width,height:height)
        window.center()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(playfield)
        app.activate(ignoringOtherApps:true)
        playfield.start()
        if args.contains("--smoke") {
            let start = ProcessInfo.processInfo.systemUptime
            DispatchQueue.main.asyncAfter(deadline:.now()+0.3) {
                // Stress the native event path while the audio clock runs independently.
                for i in 0..<10000 {
                    let p = Point(x:200+i%300,y:285+i%90)
                    let event = NSEvent.mouseEvent(with:.mouseMoved,location:p,modifierFlags:[],timestamp:0,
                        windowNumber:self.window.windowNumber,context:nil,eventNumber:i,clickCount:0,pressure:0)!
                    playfield.mouseMoved(with:event)
                }
            }
            DispatchQueue.main.asyncAfter(deadline:.now()+1.6) {
                playfield.action(1)
                let elapsed = ProcessInfo.processInfo.systemUptime-start
                let frames = playfield.unit.count/2
                print("10,000 mouse events ·",frames,"frames in",elapsed,"s ·",playfield.unit.hits,"hits")
                precondition(abs(Double(frames)/48000-elapsed)<0.15 && playfield.unit.hits>1)
                playfield.action(2)
                precondition(playfield.unit.count==0 && playfield.unit.hits==0)
                app.terminate(nil)
            }
        }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}
let delegate = Delegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
