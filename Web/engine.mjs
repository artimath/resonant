// AudioWorklet and the parity test share this exact ABI.
export class Chamber {
  constructor(module) {
    const e = this.e = new WebAssembly.Instance(module).exports
    e.__wasm_call_ctors?.()
    const allocate = size => {
      const address = e.blood_alloc(size, 64)
      if (!address) throw Error("Could not allocate the chamber")
      return address
    }
    this.state = BigInt(allocate(Number(e.rs_size())))
    const parameters = allocate(11 * 8), delays = allocate(10128 * 4)
    const samples = allocate(400 * 4), display = allocate(64 * 8)
    const mem = e.memory.buffer
    this.controls = new Float64Array(mem, parameters, 11)
    this.room = new Float32Array(mem, delays, 10128)
    this.pcm = new Float32Array(mem, samples, 400)
    this.view = new Float64Array(mem, display, 64)
    this.controls.set([3, 0, 2.4, 0.87, 0.26])
    this.reset(true)
  }
  reset(demo) {
    this.e.rs_init(this.state)
    this.room.fill(0)
    this.view.fill(0)
    this.controls[5] = Number(demo)
    this.controls[6] = 0
    this.ticks = 0
  }
  tick() {
    const result = this.e.rs_block(this.state, this.controls.byteOffset, 11,
      this.room.byteOffset, 10128, this.pcm.byteOffset, 400, this.view.byteOffset, 64)
    if (result !== 0 || this.e.blood_last_trap_code?.()) throw Error("Blood render failed")
    this.controls[6] = 0
    this.ticks++
  }
}
