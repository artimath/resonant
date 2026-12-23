import {colors, notes, tau, scope, dial, portrait} from "./draw.mjs"
const $ = id => document.getElementById(id)
const wheel=$("dial"), ctx=wheel.getContext("2d"), meter=$("scope").getContext("2d")
const model=[...$("model").children], material=[...$("material").children]
const sliders=[...document.querySelectorAll("input")]
const hint=$("hint").textContent
const state={accent:colors[3],trails:Array.from({length:12},()=>[]),view:new Float64Array(64),hover:-1}
const peaks=new Float32Array(144)
let medium=3, fixed=false, playing=false, started=false, boot, node, context, stream
let frame=0, recorder, film, deadline, stopTimer
let hintTimer
function tell(message) {
  clearTimeout(hintTimer)
  $("hint").textContent=message
  hintTimer=setTimeout(()=>{if(recorder?.state!=="recording")$("hint").textContent=hint},5500)
}
function draw() {
  frame=0
  ctx.clearRect(0,0,1260,1260)
  dial(ctx,state)
  meter.clearRect(0,0,652,116)
  scope(meter,peaks,state.accent,652,116)
  const v=state.view
  $("hits").textContent="Hits "+v[48]
  $("note").textContent="Rim "+(fixed||!v[48]?"–":notes[v[49]])
  $("force").textContent="Force "+Math.round(v[50]*100)+"%"
  if (recorder?.state==="recording") {
    portrait(film,wheel,state,peaks,material[medium].textContent,fixed)
    $("record").textContent="■ Stop "+Math.max(0,Math.ceil((deadline-performance.now())/1000))
  }
}
function redraw() { if (!frame) frame=requestAnimationFrame(draw) }
function download(data,name) {
  const a=document.createElement("a")
  a.href=URL.createObjectURL(data)
  a.download="Resonant."+name
  a.click()
  setTimeout(()=>URL.revokeObjectURL(a.href),60000)
}
function wav(audio) {
  const buf=new ArrayBuffer(44+audio.length*2), v=new DataView(buf)
  const str=(offset,s)=>new Uint8Array(buf,offset,s.length).set(new TextEncoder().encode(s))
  str(0,"RIFF");v.setUint32(4,buf.byteLength-8,true);str(8,"WAVEfmt ")
  v.setUint32(16,16,true);v.setUint16(20,1,true);v.setUint16(22,2,true)
  v.setUint32(24,48000,true);v.setUint32(28,192000,true)
  v.setUint16(32,4,true);v.setUint16(34,16,true);str(36,"data");v.setUint32(40,audio.length*2,true)
  audio.forEach((x,i)=>v.setInt16(44+i*2,Math.round(x*32767),true))
  download(new Blob([buf],{type:"audio/wav"}),"wav")
}
function receive({data}) {
  if(data.wav) return wav(data.wav)
  const v=data.view
  state.trails.forEach((trail,j)=>{
    const serial=v[4*j+2]
    if(serial!==state.view[4*j+2]) trail.length=0
    if(serial) trail.push({x:227*v[j*4],y:227*v[j*4+1]})
    if(trail.length>29) trail.shift()
  })
  state.view=v
  peaks.copyWithin(0,1);peaks[143]=data.peak
  $("wav").disabled=false
  redraw()
}
function fail(error) {
  $("hint").textContent="Audio unavailable. "+error.message
  console.error(error)
}
async function init() {
  // iOS treats an ambient audio graph differently from intentional media.
  // Request playback only in response to a gesture, never on page load.
  if (navigator.audioSession) navigator.audioSession.type="playback"
  context=new AudioContext({sampleRate:48000,latencyHint:"interactive"})
  context.onstatechange=()=>{
    if (context.state==="interrupted"||context.state==="suspended")
      tell("Audio paused. Tap Sound check to resume.")
  }
  const [module]=await Promise.all([
    WebAssembly.compileStreaming(fetch("./resonant.wasm")),
    context.audioWorklet.addModule("./worklet.mjs"),context.resume()
  ])
  node=new AudioWorkletNode(context,"resonant",{numberOfInputs:0,numberOfOutputs:1,
    outputChannelCount:[2],processorOptions:{module}})
  node.onprocessorerror=()=>fail(Error("The audio processor stopped. Reload to restart."))
  node.port.onmessage=receive
  const ceiling=context.createDynamicsCompressor()
  ceiling.threshold.value=-7
  ceiling.knee.value=4
  ceiling.ratio.value=8
  ceiling.attack.value=.003
  ceiling.release.value=.1
  const gain=context.createGain()
  gain.gain.value=1.6
  node.connect(gain).connect(ceiling).connect(context.destination)
  stream=context.createMediaStreamDestination()
  node.connect(stream)
}
function params() {return [medium,Number(fixed),...sliders.map(s=>+s.value)]}
function send(message={}) {
  const packet={playing,params:params(),...message}
  if(node) node.port.postMessage(packet)
  else if(boot) boot.then(()=>node.port.postMessage(packet)).catch(fail)
}
function wake() {
  boot ??= init()
  if(context && context.state!=="running") context.resume().catch(fail)
  playing=started=true
  $("play").textContent="Pause"
  $("start").hidden=true
}
function reset(demo) {
  if(demo) wake()
  playing=started=demo
  $("play").textContent=playing?"Pause":"Play"
  $("start").hidden=true
  $("wav").disabled=true
  state.view.fill(0);peaks.fill(0);state.trails.forEach(t=>t.length=0)
  send({action:"reset",demo})
  redraw()
}
function toggle() {
  if(!started) return reset(true)
  if(!playing) wake()
  else {playing=false;$("play").textContent="Play"}
  send()
}
function update() {
  model.forEach((b,i)=>b.setAttribute("aria-pressed",fixed===(i===0)))
  material.forEach((b,i)=>b.setAttribute("aria-pressed",i===medium))
  sliders.forEach((s,i)=>s.previousElementSibling.value=i?Math.round(s.value*100)+"%":Number(s.value).toFixed(1)+" r/s²")
  $("explain").textContent=fixed?"One identical knock for every impact.":"Force, position and material shape each hit."
  state.accent=fixed?"#c3cacf":colors[medium]
  document.documentElement.style.setProperty("--accent",state.accent)
  send(); redraw()
}
model.forEach((b,i)=>b.onclick=()=>{fixed=i===0;update()})
material.forEach((b,i)=>b.onclick=()=>{medium=i;update()})
sliders.forEach(s=>s.oninput=update)
$("play").onclick=toggle
$("reset").onclick=$("start").onclick=()=>reset(true)
$("clear").onclick=()=>reset(false)
$("wav").onclick=()=>send({action:"save"})
function point(e) {
  const r=wheel.getBoundingClientRect()
  const x=((e.clientX-r.left)/r.width-.5)*630/227,y=((e.clientY-r.top)/r.height-.5)*630/227
  const angle=Math.atan2(x,-y),d=Math.hypot(x,y)
  return {x,y,d,angle,key:Math.floor(angle*12/tau+12.5)%12}
}
function hit(a,soft) { wake();send({gesture:[2,Math.sin(a),-Math.cos(a),soft?1.35:3.9,0]}) }
$("sound").onclick=()=>{
  wake()
  tell("Listen for three notes. Check media volume and Bluetooth.")
  send({action:"check"})
}
// Touch browsers may grant user activation only on release.
window.addEventListener("touchend",()=>{
  if(context && playing && context.state!=="running")context.resume().catch(fail)
},{passive:true})
const pointers=new Map()
wheel.onpointerdown=e=>{
  const p=point(e)
  if(p.d>1.35)return
  wheel.setPointerCapture(e.pointerId)
  pointers.set(e.pointerId,p)
  if(p.d>=1)hit(p.angle,e.shiftKey)
  else {wake();state.aim=[p,p];redraw()}
}
wheel.onpointermove=e=>{
  const p=point(e),a=pointers.get(e.pointerId)
  const h=p.d>=1&&p.d<1.35?p.key:-1
  if(h!==state.hover) {state.hover=h;redraw()}
  if(!a)return
  if(a.d<1){state.aim=[a,p];redraw()}
  else if(h>=0&&a.key!==h){a.key=h;hit(p.angle,e.shiftKey)}
}
wheel.onpointerup=e=>{
  const a=pointers.get(e.pointerId),p=point(e)
  pointers.delete(e.pointerId);state.aim=null;state.hover=-1;redraw()
  if(!a||a.d>=1)return
  const dx=p.x-a.x,dy=p.y-a.y,d=Math.hypot(dx,dy),s=Math.min(6.2,d*4.2)/Math.max(.001,d)
  wake()
  send({gesture:[1,a.x,a.y,d<.04?(a.x>0?-2.7:2.7):dx*s,d<.04?-1.9:dy*s]})
}
wheel.onpointercancel=e=>{pointers.delete(e.pointerId);state.aim=null;redraw()}
wheel.onpointerleave=()=>{state.hover=-1;redraw()}
window.onkeydown=e=>{
  if(e.metaKey||e.ctrlKey||e.altKey||e.repeat)return
  const k=e.key.toLowerCase(), i="asdfghjkl;'\\".indexOf(k)
  if(i>=0)hit(i*tau/12,e.shiftKey)
  if(k==="r")reset(true)
  if(k==="x"){fixed=!fixed;update()}
  if(k==="c")reset(false)
  if(k===" "){e.preventDefault();toggle()}
  if(/^[1-4]$/.test(k)){medium=Number(k)-1;update()}
}
const mime=window.MediaRecorder && ["video/mp4;codecs=avc1.42E028,mp4a.40.2","video/webm;codecs=vp9,opus","video/webm"].find(t=>MediaRecorder.isTypeSupported(t))
if(!mime||!wheel.captureStream) $("record").hidden=true
function stop() {
  if(recorder?.state==="recording") recorder.stop()
  clearTimeout(stopTimer)
}
$("record").onclick=async()=>{
  if(recorder?.state==="recording")return stop()
  const fresh=!started
  try {
    wake();await boot
    const canvas=document.createElement("canvas")
    canvas.width=1080;canvas.height=1920;film=canvas.getContext("2d")
    const video=canvas.captureStream(30)
    video.addTrack(stream.stream.getAudioTracks()[0])
    const chunks=[]
    recorder=new MediaRecorder(video,{mimeType:mime,videoBitsPerSecond:6500000})
    recorder.ondataavailable=e=>chunks.push(e.data)
    recorder.onstop=()=>{
      video.getVideoTracks()[0].stop()
      if(chunks.length)download(new Blob(chunks,{type:mime}),mime.includes("mp4")?"mp4":"webm")
      $("record").textContent="● Record";$("record").classList.remove("on")
      $("hint").textContent=hint
    }
    recorder.start()
    deadline=performance.now()+30000
    stopTimer=setTimeout(stop,30000)
    $("record").classList.add("on")
    $("hint").textContent="Recording vertical video with instrument audio · Stop to download"
    if(fresh)reset(true)
    else send()
    redraw()
  }catch(error){fail(error)}
}
update()
