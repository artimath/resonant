import { Chamber } from "./engine.mjs"
class Resonant extends AudioWorkletProcessor {
  constructor(options) {
    super()
    this.box = new Chamber(options.processorOptions.module)
    this.box.reset(false)
    this.tape = new Float32Array(48000*2*30)
    this.queue = []
    this.checkAt = -1
    this.playing = false
    this.index = 400
    this.head = 0
    this.count = 0
    this.peak = 0
    this.port.onmessage = ({data}) => {
      if (data.action === "save") {
        const out = new Float32Array(this.count)
        const start = (this.head+this.tape.length-this.count)%this.tape.length
        const tail = this.tape.subarray(start,start+this.count)
        out.set(tail)
        out.set(this.tape.subarray(0,this.count-tail.length),tail.length)
        this.port.postMessage({wav:out},[out.buffer])
        return
      }
      if (data.action === "reset") {
        this.box.reset(data.demo)
        this.checkAt = -1
        this.queue.length = this.head = this.count = this.peak = 0
        this.index = 400
      }
      if (data.gesture) this.queue.push(data.gesture)
      if (data.action === "check") {
        this.box.controls[5] = 0
        this.checkAt = this.box.ticks
      }
      if (data.params) this.box.controls.set(data.params)
      this.playing = data.playing
    }
  }
  process(_,outputs) {
    if (!this.playing) return true
    const [l,r] = outputs[0]
    for (let j=0;j<l.length;j++) {
      if (this.index === 400) {
        const t=this.box.ticks-this.checkAt
        if(this.checkAt>=0 && (t===0||t===66||t===132)) {
          const a=(t===0?2:t===66?4:6)*Math.PI/6
          this.box.controls.set([2,Math.sin(a),-Math.cos(a),4.4,0],6)
        } else if (this.queue.length) this.box.controls.set(this.queue.shift(),6)
        this.box.tick()
        if (this.box.ticks%4 === 0) {
          this.port.postMessage({view:this.box.view,peak:this.peak})
          this.peak = 0
        }
        this.index = 0
      }
      l[j] = this.tape[this.head++] = this.box.pcm[this.index++]
      r[j] = this.tape[this.head++] = this.box.pcm[this.index++]
      this.peak = Math.max(this.peak,Math.abs(l[j]),Math.abs(r[j]))
      if (this.head === this.tape.length) this.head = 0
      if (this.count < this.tape.length) this.count += 2
    }
    return true
  }
}
registerProcessor("resonant",Resonant)
