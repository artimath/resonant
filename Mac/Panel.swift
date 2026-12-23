import AppKit
import UniformTypeIdentifiers

private let buttons = [Rect(x:623,y:16,width:105,height:38), Rect(x:738,y:16,width:88,height:38),
                       Rect(x:836,y:16,width:80,height:38), Rect(x:926,y:16,width:128,height:38)]
private let sliderY = [382.0, 436, 490]
private let ranges = [(0.0,6.0),(0.45,1.0),(0.0,0.85)]
private let sliderNames = ["Gravity", "Bounce", "Room"]
private let keys = Array("asdfghjkl;'\\")
private func norm(_ p: Point) -> Point { Point(x:(p.x-center.x)/radius,y:(p.y-center.y)/radius) }
private func index(_ p: Point) -> Int { Int(floor(atan2(p.x,-p.y)*12/tau+12.5))%12 }
private func modeRect(_ i: Int) -> Rect { Rect(x:708+Double(i)*162,y:130,width:159,height:36) }
private func materialRect(_ i: Int) -> Rect { Rect(x:704+Double(i)*84,y:242,width:78,height:79) }

final class Panel: NSView {
    let unit = Instrument()
    lazy var output = Output(unit)
    var hovered: Int?
    var hoverButton: Int?
    var redrawPending = false
    private let dots: NSBezierPath = {
        let path = NSBezierPath()
        for y in stride(from:88,through:646,by:18) {
            for x in stride(from:16,through:660,by:18) {path.appendRect(Rect(x:x,y:y,width:1,height:1))}
        }
        return path
    }()
    var origin: Point?
    var target: Point?
    var slider: Int?
    var scrub: Int?
    var timer: Timer?
    var caption: String?
    var scale: Double { min(bounds.width/width,bounds.height/height) }
    var inset: Point { Point(x:(bounds.width-width*scale)/2,y:(bounds.height-height*scale)/2) }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas { removeTrackingArea(area) }
        addTrackingArea(NSTrackingArea(rect:bounds,options:[.mouseMoved,.mouseEnteredAndExited,.activeInKeyWindow,.inVisibleRect],owner:self))
    }
    func start() {
        let t = Timer(timeInterval:1/60,repeats:true) { [weak self] _ in
            guard let self else { return }
            if self.unit.playing || self.redrawPending {
                self.redrawPending = false
                self.needsDisplay = true
            }
        }
        RunLoop.main.add(t,forMode:.common)
        timer = t
        NotificationCenter.default.addObserver(self,selector:#selector(reconnect),name:.AVAudioEngineConfigurationChange,object:output.engine)
        reset(true)
    }
    @objc func reconnect() {
        DispatchQueue.main.async { [weak self] in
            self?.output.stop()
            self?.sync()
        }
    }
    func sync() {
        do { try output.update() }
        catch {
            unit.playing = false
            output.stop()
            NSAlert(error:error).runModal()
        }
        needsDisplay = true
    }
    func reset(_ demo: Bool) {
        output.stop()
        unit.reset(demo:demo)
        sync()
    }
    func save() {
        let data = output.queue.sync { unit.samples() }
        guard !data.isEmpty else { NSSound.beep(); return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.wav]
        panel.nameFieldStringValue = "Resonant.wav"
        panel.message = String(format:"Save the last %.1f seconds as a stereo WAV.",Double(data.count)/96000)
        panel.beginSheetModal(for:window!) { reply in
            guard reply == .OK, let url = panel.url else { return }
            do { try saveWave(data,to:url) } catch { NSAlert(error:error).runModal() }
        }
    }
    func action(_ i: Int) {
        switch i {
        case 0: reset(true)
        case 1:
            if output.queue.sync(execute:{ unit.count == 0 }) { reset(true) }
            else { unit.playing.toggle(); sync() }
        case 2: reset(false)
        default: save()
        }
    }
    func locate(_ e: NSEvent) -> Point {
        let p = convert(e.locationInWindow,from:nil)
        return Point(x:(p.x-inset.x)/scale,y:(p.y-inset.y)/scale)
    }
    override func mouseMoved(with e: NSEvent) {
        let p = locate(e), q = norm(p), d = hypot(q.x,q.y)
        let button = buttons.firstIndex(where:{$0.contains(p)})
        let rim = (1...1.3).contains(d) ? index(q) : nil
        let cursor: NSCursor = d < 1 ? .crosshair : ((rim != nil || p.x > 694 || button != nil) ? .pointingHand : .arrow)
        if NSCursor.current !== cursor {cursor.set()}
        if button != hoverButton || rim != hovered {
            hoverButton = button; hovered = rim; redrawPending = true
        }
    }
    override func mouseExited(with e: NSEvent) { hovered = nil; hoverButton = nil; redrawPending = true }
    func setSlider(_ i: Int, _ x: Double) {
        let (lo,hi) = ranges[i]
        output.queue.sync { unit.settings[i] = lo + (hi-lo)*max(0,min(1,(x-708)/320)) }
        redrawPending = true
    }
    override func mouseDown(with e: NSEvent) {
        let p = locate(e), q = norm(p), d = hypot(q.x,q.y)
        if let i = buttons.firstIndex(where:{$0.contains(p)}) { action(i); return }
        for i in 0..<2 where modeRect(i).insetBy(dx:-2,dy:-4).contains(p) {
            output.queue.sync { unit.fixed = i == 0 }; needsDisplay = true; return
        }
        for i in 0..<4 where materialRect(i).contains(p) {
            output.queue.sync { unit.material = i }; needsDisplay = true; return
        }
        for i in 0..<3 where abs(p.y-sliderY[i]) < 16 && (696...1040).contains(p.x) {
            slider = i; setSlider(i,p.x); return
        }
        if d < 1 { origin = p; target = p }
        else if d <= 1.3 {
            let strength = e.modifierFlags.contains(.shift) ? 1.35 : 3.9
            scrub = index(q); output.queue.sync {unit.hit(atan2(q.x,-q.y),speed:strength)}; sync()
        }
    }
    override func mouseDragged(with e: NSEvent) {
        let p = locate(e), q = norm(p)
        if let slider { setSlider(slider,p.x) }
        if origin != nil { target = p; redrawPending = true }
        if let scrub, index(q) != scrub && hypot(q.x,q.y) > 0.88 {
            self.scrub = index(q); output.queue.sync {unit.hit(atan2(q.x,-q.y))}; sync()
        }
    }
    override func mouseUp(with e: NSEvent) {
        if let origin {
            let end = norm(locate(e))
            output.queue.sync { unit.launch(from:norm(origin),to:end) }; sync()
        }
        origin = nil; target = nil; slider = nil; scrub = nil
    }
    override func keyDown(with e: NSEvent) {
        guard !e.isARepeat, let key = e.charactersIgnoringModifiers?.lowercased().first else { return }
        switch key {
        case " ": action(1)
        case "r": action(0)
        case "c": action(2)
        case "x": output.queue.sync { unit.fixed.toggle() }
        case "1"..."4": output.queue.sync { unit.material = Int(String(key))!-1 }
        default:
            if let i = keys.firstIndex(of:key) {
                let strength = e.modifierFlags.contains(.shift) ? 1.35 : 3.9
                output.queue.sync { unit.hit(Double(i)*tau/12,speed:strength) }; sync()
            } else { super.keyDown(with:e) }
        }
        needsDisplay = true
    }

    override func draw(_ dirtyRect: Rect) {
        color(0x111416).setFill(); bounds.fill()
        NSGraphicsContext.saveGraphicsState()
        let ctx = NSGraphicsContext.current!.cgContext
        ctx.translateBy(x:inset.x,y:inset.y); ctx.scaleBy(x:scale,y:scale)
        paint()
        NSGraphicsContext.restoreGraphicsState()
    }
    func paint() {
        let unit = output.queue.sync { Reading(self.unit) }
        let accent = color(unit.fixed ? 0xB9BEC4 : materials[unit.material])
        color(0x111416).setFill(); Rect(x:0,y:0,width:width,height:height).fill()
        color(0xFFFFFF,0.095).setFill(); dots.fill()
        segment(Point(x:0,y:70),Point(x:1080,y:70),line)
        logo(Point(x:44,y:35),17,accent)
        text("Resonant",76,34,26,chalk,.bold,kern:-1)
        text("PHYSICAL SOUND LAB",224,36,11,dim,.medium,code:true,kern:1.3)
        let titles = ["↻  Replay",unit.playing ? "Ⅱ  Pause" : "▶  Play","Clear","↓  Save WAV"]
        for (i,r) in buttons.enumerated() {
            let over = hoverButton == i
            box(r,9,i == 3 ? accent : color(over ? 0x35393B : 0x202427),i == 3 ? nil : line)
            text(titles[i],r.midX,r.midY,14,i == 3 ? color(0x171515) : chalk,.semibold,center:true)
        }
        dial(unit,accent,hovered)
        if let p = origin, let q = target {
            accent.setFill(); circle(p,8).fill(); segment(p,q,accent,2)
            let a = atan2(q.x-p.x,p.y-q.y)
            for d in [-0.5,0.5] { segment(q,polar(a + .pi+d,12,at:q),accent,2) }
        } else if unit.trails.allSatisfy({$0.isEmpty}) && !unit.playing {
            box(Rect(x:205,y:338,width:266,height:52),26,color(0x1F2426),line)
            text("Drag to launch a marble",338,364,17,chalk,.medium,center:true)
        }
        text("D MINOR",26,100,11,dim,.medium,code:true,kern:1)
        text(String(format:"%02d / 12",unit.trails.filter{!$0.isEmpty}.count),585,100,11,dim,.medium,code:true)
        if let caption {
            text(caption,338,669,19,accent,.semibold,center:true)
        } else {
            text("Drag to throw   ·   Sweep the rim to play   ·   Shift for a soft hit",338,669,14,dim,.medium,center:true)
        }
        box(Rect(x:680,y:92,width:374,height:594),18,color(0x1A1E21),line)
        text("SOUND MODEL",705,113,11,dim,.semibold,code:true,kern:1.4)
        box(Rect(x:704,y:126,width:329,height:44),10,color(0x101315))
        for i in 0..<2 {
            let r = modeRect(i), selected = unit.fixed == (i == 0)
            if selected { box(r,7,color(0x34393C),color(0x4A5053)) }
            text(i == 0 ? "A   Fixed" : "B   Physical",r.midX,r.midY,14,selected ? chalk : dim,.semibold,center:true)
        }
        text(unit.fixed ? "One identical knock for every impact." : "Force, position and material shape each hit.",705,189,13,dim)
        text("MATERIAL",705,224,11,dim,.semibold,code:true,kern:1.4)
        text("1 – 4",987,224,11,dim,.regular,code:true)
        for i in 0..<4 {
            let r = materialRect(i), selected = unit.material == i
            box(r,9,selected ? accent.withAlphaComponent(0.09) : color(0x222629),selected ? accent : line)
            texture(i,in:r.insetBy(dx:8,dy:0).offsetBy(dx:0,dy:8).divided(atDistance:38,from:.minYEdge).slice)
            text(Instrument.names[i],r.midX,r.minY+61,13,selected ? accent : chalk,.semibold,center:true)
        }
        for (i,y) in sliderY.enumerated() {
            let (lo,hi) = ranges[i], v = unit.settings[i], x = 708+320*(v-lo)/(hi-lo)
            text(sliderNames[i],705,y-21,14,chalk,.medium)
            let label = i == 0 ? String(format:"%.1f r/s²",v) : String(format:"%.0f%%",v*100)
            text(label,1030-(label as NSString).size(withAttributes:[.font:mono(12,.regular)]).width,y-21,12,dim,.regular,code:true)
            segment(Point(x:708,y:y),Point(x:1028,y:y),color(0x3A4043),4)
            segment(Point(x:708,y:y),Point(x:x,y:y),accent,4)
            chalk.setFill(); circle(Point(x:x,y:y),6.5).fill()
        }
        segment(Point(x:705,y:519),Point(x:1030,y:519),line)
        text("OUTPUT",705,543,11,dim,.semibold,code:true,kern:1.4)
        text("48 kHz  /  STEREO",909,543,11,dim,.regular,code:true)
        box(Rect(x:704,y:562,width:327,height:62),7,color(0x0F1213))
        for (i,v) in unit.scope.enumerated() {
            let h = min(26,max(0.55,Double(v)*60)), x = 714+Double(i)*2.14
            segment(Point(x:x,y:593-h),Point(x:x,y:593+h),accent.withAlphaComponent(h < 1 ? 0.45 : 0.94),1.25)
        }
        let note = unit.hits == 0 || unit.fixed ? "—" : unit.note
        text("HITS  \(unit.hits)",705,651,12,chalk,.medium,code:true)
        text("RIM  \(note)",819,651,12,chalk,.medium,code:true)
        text(String(format:"FORCE %3.0f%%",unit.view[50]*100),946,651,12,chalk,.medium,code:true)
    }
}
