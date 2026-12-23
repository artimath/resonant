import { readFileSync } from "node:fs"
import assert from "node:assert/strict"
import { Chamber } from "../Web/engine.mjs"
const module = new WebAssembly.Module(readFileSync(".build/site/resonant.wasm"))
const box = new Chamber(module)
for (const [i,name] of ["Fixed","Wood","Glass","Steel","Bell"].entries()) {
  box.reset(true)
  box.controls.set([i ? i-1 : 3, Number(!i)])
  const wav = readFileSync(".build/audio/"+name+".wav")
  const data = wav.indexOf("data") + 8
  assert.ok(data >= 12)
  let error = 0
  for(let tick=0;tick<2880;tick++) {
    box.tick()
    for(let j=0;j<400;j++) {
      const native = wav.readIntLE(data+3*(400*tick+j),3)/8388608
      error = Math.max(error,Math.abs(native-box.pcm[j]))
    }
  }
  console.log(name, box.view[48], "hits, max sample error", error)
  assert.equal(box.view[48],96)
  assert.ok(error < 0.0001)
}
