import AVFoundation

final class Instrument {
    static let names = ["Wood", "Glass", "Steel", "Bell"]
    static let notes = ["D3","A3","D4","F4","A4","C5","D5","F5","A5","G4","C4","G3"]
    private let memory = UnsafeMutableRawPointer.allocate(byteCount: Int(rs_size()), alignment: 64)
    private var address: UInt64 { UInt64(UInt(bitPattern: memory)) }
    private var room = [Float](repeating: 0, count: 10128)
    private var pcm = [Float](repeating: 0, count: 400)
    private var tape = [Float](repeating: 0, count: 30 * 96000)
    private var commands = [[Double]]()
    private var cursor = 0
    private var serials = Array(repeating: 0.0, count: 12)
    private(set) var count = 0
    private(set) var ticks = 0
    private(set) var view = [Double](repeating: 0, count: 64)
    private(set) var trails = [[CGPoint]](repeating: [], count: 12)
    var material = 3
    var fixed = false
    var settings = [2.4, 0.87, 0.26]
    var demo = false
    var playing = false
    var hits: Int { Int(view[48]) }
    var note: String { Self.notes[Int(view[49])] }
    var scope: [Float] {
        (0..<144).map { i in
            guard (144-i)*128 <= count else { return 0 }
            let pos = (cursor + tape.count - 144 * 128 + i * 128) % tape.count
            var value: Float = 0
            // The 400-sample render quantum and the 128-sample meter bucket
            // realign only every eighth tick. The last bucket can straddle zero.
            for j in pos..<(pos+128) { value = max(value, abs(tape[j % tape.count])) }
            return value
        }
    }

    init() { rs_init(address) }
    deinit { memory.deallocate() }

    func reset(demo: Bool) {
        rs_init(address)
        room = Array(repeating: 0, count: 10128)
        view = Array(repeating: 0, count: 64)
        trails = Array(repeating: [], count: 12)
        cursor = 0
        count = 0
        ticks = 0
        commands.removeAll()
        self.demo = demo
        playing = demo
    }

    func launch(from p: CGPoint, to q: CGPoint) {
        let dx = q.x - p.x, dy = q.y - p.y
        let distance = hypot(dx, dy)
        let scale = min(6.2, distance * 4.2) / max(0.001, distance)
        let tap = distance < 0.04
        commands.append([1, p.x, p.y, tap ? (p.x > 0 ? -2.7 : 2.7) : dx * scale,
                         tap ? -1.9 : dy * scale])
        playing = true
    }

    func hit(_ angle: Double, speed: Double = 3.4) {
        commands.append([2, sin(angle), -cos(angle), speed, 0])
        playing = true
    }

    // The interactive player and offline bounce use precisely the same path.
    func tick(into buffer: AVAudioPCMBuffer? = nil, offset: Int = 0) {
        let command = commands.isEmpty ? [Double](repeating: 0, count: 5) : commands.removeFirst()
        let input = [Double(material), fixed ? 1.0 : 0, settings[0], settings[1], settings[2], demo ? 1 : 0] + command
        let status = rs_block(address, input, 11, &room, 10128, &pcm, 400, &view, 64)
        precondition(status == 0 && blood_last_trap_code() == 0, "Blood render failed")
        for j in 0..<12 {
            let serial = view[4*j+2]
            if serial == 0 { trails[j].removeAll(keepingCapacity: true); continue }
            if serial != serials[j] {
                serials[j] = serial
                trails[j].removeAll(keepingCapacity: true)
            }
            trails[j].append(CGPoint(x: view[4*j], y: view[4*j+1]))
            if trails[j].count > 110 { trails[j].removeFirst() }
        }
        if let dst = buffer?.floatChannelData {
            for i in 0..<200 {
                dst[0][offset+i] = pcm[i*2]
                dst[1][offset+i] = pcm[i*2+1]
            }
        }
        tape.replaceSubrange(cursor..<(cursor+400), with: pcm)
        cursor = (cursor+400) % tape.count
        count = min(tape.count, count+400)
        ticks += 1
        if ticks > 1935 { demo = false }
    }

    func samples() -> [Float] {
        if count < tape.count { return Array(tape.prefix(count)) }
        return Array(tape[cursor...]) + Array(tape[..<cursor])
    }
}

func saveWave(_ samples: [Float], to url: URL) throws {
    let format = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 2)!
    let file = try AVAudioFile(forWriting: url, settings: [
        AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 48000,
        AVNumberOfChannelsKey: 2, AVLinearPCMBitDepthKey: 24,
        AVLinearPCMIsFloatKey: false, AVLinearPCMIsBigEndianKey: false
    ])
    let frames = samples.count / 2
    let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
    buffer.frameLength = buffer.frameCapacity
    for i in 0..<frames {
        buffer.floatChannelData![0][i] = samples[2*i]
        buffer.floatChannelData![1][i] = samples[2*i+1]
    }
    try file.write(from: buffer)
}

// Keep synthesis off both the main thread and Core Audio's realtime callback.
// Completions from a stopped player cannot refill the new performance.
final class Output {
    let queue = DispatchQueue(label:"resonant.audio",qos:.userInteractive)
    let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 2)!
    private var generation = 0
    private var queued = 0
    private var running = false
    let instrument: Instrument

    init(_ instrument: Instrument) {
        self.instrument = instrument
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
    }
    func stop() {
        queue.sync {
            running = false
            generation += 1
            player.stop()
            queued = 0
        }
    }
    func update() throws {
        try queue.sync {
            running = instrument.playing
            if !running { player.pause(); return }
            if !engine.isRunning { try engine.start() }
            while queued < 3 { schedule() }
            if !player.isPlaying { player.play() }
        }
    }
    private func schedule() {
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 400)!
        buffer.frameLength = 400
        instrument.tick(into: buffer)
        instrument.tick(into: buffer, offset: 200)
        queued += 1
        let token = generation
        player.scheduleBuffer(buffer, completionCallbackType: .dataConsumed) { [weak self] _ in
            self?.queue.async { [weak self] in
                guard let self, token == self.generation else { return }
                self.queued -= 1
                if self.running { self.schedule() }
            }
        }
    }
}

// Copy on write separates painting from the next audio block. Drawing never
// holds the render queue, even during a live resize or an event flood.
struct Reading {
    let view: [Double], trails: [[CGPoint]], scope: [Float], hits: Int, note: String
    let material: Int, fixed: Bool, settings: [Double], playing: Bool
    init(_ box: Instrument) {
        view=box.view; trails=box.trails; scope=box.scope; hits=box.hits; note=box.note
        material=box.material; fixed=box.fixed; settings=box.settings; playing=box.playing
    }
}
