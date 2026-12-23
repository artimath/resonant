import AppKit

typealias Point = CGPoint
typealias Rect = CGRect
typealias Ink = NSColor
let tau = 2 * Double.pi
let center = Point(x: 338, y: 364)
let radius = 219.0
let width = 1080.0, height = 710.0
let materials = [0xF29661, 0x83E3DD, 0xB5C9FF, 0xFFB94C]
let chalk = color(0xF8F5EC), dim = color(0xA5ACB1), line = color(0x34393D)
let mono = NSFont.monospacedSystemFont
func color(_ hex: Int, _ alpha: Double = 1) -> Ink {
    Ink(srgbRed: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255,
        blue: Double(hex & 255) / 255, alpha: alpha)
}
func circle(_ p: Point, _ r: Double) -> NSBezierPath {
    NSBezierPath(ovalIn: Rect(x: p.x-r, y: p.y-r, width: r*2, height: r*2))
}
func box(_ r: Rect, _ rad: Double, _ fill: Ink, _ stroke: Ink? = nil) {
    let path = NSBezierPath(roundedRect: r, xRadius: rad, yRadius: rad)
    fill.setFill(); path.fill()
    if let stroke { stroke.setStroke(); path.lineWidth = 1; path.stroke() }
}
func text(_ s: String, _ x: Double, _ y: Double, _ size: Double, _ ink: Ink = chalk,
          _ weight: NSFont.Weight = .medium, code: Bool = false, center: Bool = false, kern: Double = 0) {
    let font = code ? mono(size, weight) : NSFont.systemFont(ofSize: size, weight: weight)
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: ink, .kern: kern]
    let w = (s as NSString).size(withAttributes: attrs)
    (s as NSString).draw(at: Point(x: x - (center ? w.width/2 : 0), y: y-w.height/2), withAttributes: attrs)
}
func stroke(_ path: NSBezierPath, _ ink: Ink, _ weight: Double = 1) {
    ink.setStroke(); path.lineWidth = weight; path.lineCapStyle = .round; path.stroke()
}
func segment(_ p: Point, _ q: Point, _ ink: Ink, _ weight: Double = 1) {
    let path = NSBezierPath(); path.move(to: p); path.line(to: q); stroke(path, ink, weight)
}
func polar(_ a: Double, _ r: Double, at p: Point = center) -> Point {
    Point(x: p.x + sin(a)*r, y: p.y - cos(a)*r)
}
func arc(_ o: Point, _ radius: Double, _ a: Double, _ b: Double, _ ink: Ink, _ thick: Double) {
    let path = NSBezierPath()
    path.appendArc(withCenter: o, radius: radius, startAngle: a*360/tau-90, endAngle: b*360/tau-90)
    stroke(path, ink, thick)
}
func glow(_ p: Point, _ radius: Double, _ ink: Ink) {
    NSGradient(starting: ink, ending: ink.withAlphaComponent(0))!.draw(fromCenter:p, radius:0, toCenter:p, radius:radius, options:[])
}
func logo(_ p: Point, _ r: Double, _ accent: Ink) {
    for j in 0..<3 {
        let a = Double(j)*1.45
        arc(p,r*(1-Double(j)*0.32),a+0.2,a+tau-0.95,accent,r*0.13)
    }
    accent.setFill(); circle(polar(-0.4,r,at:p),r*0.15).fill()
}
func texture(_ i: Int, in rect: Rect) {
    let palettes = [[0x824524,0xF1AF73,0xAC5D37,0x69311B], [0x2A616B,0xD8FFFF,0x438A99,0x0F454F],
                    [0x606D80,0xE8F2FF,0x77869A,0x434B5A], [0x7C451C,0xFFE5A0,0xD68C2E,0x794519]]
    let shape = NSBezierPath(roundedRect: rect, xRadius: 5, yRadius: 5)
    NSGradient(colors: palettes[i].map {color($0)})!.draw(in: shape, angle: i == 0 ? 60 : 12)
    NSGraphicsContext.saveGraphicsState(); shape.addClip()
    for j in 0..<80 {
        let t = Double(j)
        let ink = j%2 == 0 ? color(0xFFFFFF,0.14) : color(0x050304,0.13)
        if i == 0 {
            let path = NSBezierPath()
            for k in 0...32 {
                let x = Double(k)*2.5, y = t*0.87-14 + 3*sin(0.09*x+t*0.24) - x*0.34 + sin(t+x*0.12)
                let p = Point(x:rect.minX+x,y:rect.minY+y)
                if k == 0 {path.move(to:p)} else {path.line(to:p)}
            }
            stroke(path,ink,0.85)
        } else if i == 1 {
            if j%13 == 0 {
                segment(Point(x:rect.minX+t-19,y:rect.maxY),Point(x:rect.minX+t+6,y:rect.minY),
                        color(0xFFFFFF,0.38), j%3 == 0 ? 5 : 1)
            }
        } else {
            let y = rect.minY + t*0.48
            segment(Point(x:rect.minX,y:y),Point(x:rect.maxX,y:y-0.8*sin(t*3)),ink,0.4+0.2*sin(t))
        }
    }
    NSGraphicsContext.restoreGraphicsState()
    stroke(shape,color(0xFFFFFF,0.22))
}

func plate(_ index: Int, _ glowValue: Double, _ accent: Ink, _ hover: Bool) {
    let a = Double(index)*tau/12, span = tau/24-0.048
    let hot = hover ? 0.7 : glowValue
    let pos = polar(a,238)
    if hot > 0.04 { glow(pos,74,accent.withAlphaComponent(0.34*hot)) }
    arc(center,239,a-span,a+span,color(0x050708),21)
    arc(center,237,a-span,a+span,color(0x43484B),19)
    arc(center,238,a-span,a+span,color(0x242A2E),17)
    arc(center,232,a-span,a+span,accent.withAlphaComponent(0.48 + hot*0.45),5)
    arc(center,237,a-span,a+span,accent.withAlphaComponent(hot),18)
    for k in -3...3 {
        let phi = a+Double(k)*0.049
        segment(polar(phi,238),polar(phi, k == 0 ? 244 : 241),color(0xFDF9F0,0.37))
    }
    let label = polar(a,271)
    text(Instrument.notes[index],label.x,label.y,13, hot > 0.1 ? accent : dim,.semibold,code:true,center:true)
}

func dial(_ unit: Reading, _ accent: Ink, _ hover: Int?) {
    glow(center,305,accent.withAlphaComponent(0.075))
    for r in [55.0,110,165,219,256] { stroke(circle(center,r),color(0xFFFFFF,0.07)) }
    for i in 0..<120 {
        let a = Double(i)*tau/120
        if i%10 == 5 { segment(polar(a,19),polar(a,222),color(0xFFFFFF,0.06)) }
        segment(polar(a,i%5 == 0 ? 210 : 216),polar(a,219),color(0xFFFFFF,i%5 == 0 ? 0.30 : 0.16))
    }
    for i in 0..<4 {segment(polar(Double(i)*tau/4,3),polar(Double(i)*tau/4,9),dim)}
    for i in 0..<12 {
        plate(i,unit.view[i*4+3],accent,hover == i)
    }
    for j in 0..<12 {
        let trail = unit.trails[j]
        guard let last = trail.last else { continue }
        let p = Point(x:center.x+last.x*radius,y:center.y+last.y*radius)
        let tone = j%3 == 1 ? color(0x8CE1D8) : (j%3 == 2 ? color(0xF68857) : accent)
        for k in stride(from: 1, to: trail.count, by: 3) {
            let a = trail[k-1], b = trail[min(k+2,trail.count-1)]
            let f = Double(k)/Double(trail.count)
            segment(Point(x:center.x+a.x*radius,y:center.y+a.y*radius),
                    Point(x:center.x+b.x*radius,y:center.y+b.y*radius),tone.withAlphaComponent(f*f*0.75),0.7+3*f)
        }
        glow(p,27,tone.withAlphaComponent(0.5))
        let body = circle(p,8.8)
        NSGradient(colors: [chalk,tone,color(0x512C20)])!.draw(in: body,relativeCenterPosition:Point(x:-0.4,y:-0.47))
        stroke(body,tone,1.1)
        chalk.setFill();circle(Point(x:p.x-3,y:p.y-3),2.4).fill()
    }
}
