export const colors = ["#fa9262","#83e3dd","#b5c9ff","#ffb94c"]
export const notes = "D3 A3 D4 F4 A4 C5 D5 F5 A5 G4 C4 G3".split(" ")
export const tau = Math.PI*2
export function scope(ctx,values,accent,w,h) {
  ctx.fillStyle = accent
  values.forEach((v,i) => {
    const a = Math.min(h*.47,Math.max(1,v*h))
    ctx.fillRect(i*w/values.length,h/2-a,w/values.length*.63,2*a)
  })
}
function glow(ctx,x,y,r,ink) {
  const grad = ctx.createRadialGradient(x,y,0,x,y,r)
  grad.addColorStop(0,ink)
  grad.addColorStop(1,ink.slice(0,7)+"00")
  ctx.fillStyle = grad
  ctx.fillRect(x-r,y-r,2*r,2*r)
}
export function dial(ctx,{accent,trails,view,aim,hover}) {
  ctx.save()
  ctx.scale(2,2)
  ctx.translate(315,315)
  ctx.lineCap="round"
  function arc(r,s,e,color,w) {
    ctx.beginPath()
    ctx.arc(0,0,r,s-Math.PI/2,e-Math.PI/2)
    ctx.strokeStyle=color
    ctx.lineWidth=w
    ctx.stroke()
  }
  function line(x,y,x2,y2,color,w) {
    ctx.beginPath()
    ctx.moveTo(x,y)
    ctx.lineTo(x2,y2)
    ctx.lineWidth=w
    ctx.strokeStyle=color
    ctx.stroke()
  }
  glow(ctx,0,0,313,accent+"19")
  for(const r of [56,112,168,224,268]) arc(r,0,tau,"#ffffff15",1)
  for(let i=0;i<120;i++) {
    ctx.save()
    ctx.rotate(tau*i/120)
    if(i%10===5) line(0,-15,0,-225,"#ffffff11",1)
    line(0,i%5===0 ? -216 : -222,0,-226,"#ffffff3a",1)
    ctx.restore()
  }
  ctx.font="600 15px ui-monospace, monospace"
  ctx.textAlign="center"
  ctx.textBaseline="middle"
  for(let i=0;i<12;i++) {
    const a=tau*i/12, x=Math.sin(a), y=-Math.cos(a)
    const hot=i===hover ? .7 : view[4*i+3]
    const s=a-.211,e=a+.211
    if(hot>.04) glow(ctx,246*x,246*y,68,accent+Math.round(95*hot).toString(16).padStart(2,"0"))
    arc(247,s,e,"#060809",23)
    arc(245,s,e,"#40474b",21)
    arc(246,s,e,"#252a2e",19)
    arc(240,s,e,accent+"95",5)
    ctx.globalAlpha=hot
    arc(245,s,e,accent,19)
    ctx.globalAlpha=1
    ctx.fillStyle=hot>.13 ? accent : "#b4bbbf"
    ctx.fillText(notes[i],285*x,285*y)
    for(let k=-3;k<=3;k++) {
      const u=Math.sin(a+k*.048),v=-Math.cos(a+k*.048),r=k===0?253:249
      line(246*u,246*v,r*u,r*v,"#ffffff66",1)
    }
  }
  for(const [j,trail] of trails.entries()) {
    if(!trail.length) continue
    const c=[accent,"#8ce1d8","#f68857"][j%3]
    for(let i=1;i<trail.length;i++) {
      const a=trail[i-1],b=trail[i]
      ctx.globalAlpha=(i/trail.length)**2*.92
      line(a.x,a.y,b.x,b.y,c,1+2.5*i/trail.length)
    }
    ctx.globalAlpha=1
    const {x,y}=trail.at(-1)
    glow(ctx,x,y,34,c+"9a")
    const g=ctx.createRadialGradient(x-3,y-3,1,x,y,10)
    g.addColorStop(0,"white");g.addColorStop(.6,c);g.addColorStop(1,"#351d1b")
    ctx.fillStyle=g
    ctx.beginPath();ctx.arc(x,y,9,0,tau);ctx.fill()
    ctx.lineWidth=1;ctx.strokeStyle=c;ctx.stroke()
  }
  if(aim) {
    const [a,b]=aim
    line(227*a.x,227*a.y,227*b.x,227*b.y,accent,2)
    line(227*a.x,227*a.y,227*a.x+.1,227*a.y,accent,16)
  }
  ctx.restore()
}

// Portrait master has its own composition. No pointer, buttons or browser UI.
export function portrait(ctx, wheel, state, peaks, name, fixed) {
  const {accent,view}=state
  ctx.fillStyle="#101315";ctx.fillRect(0,0,1080,1920)
  glow(ctx,540,850,850,accent+"18")
  ctx.textAlign="center"
  ctx.fillStyle=accent
  ctx.font="600 30px monospace";ctx.fillText("R E S O N A N T",540,215)
  ctx.fillStyle="#faf7ef"
  ctx.font="700 84px sans-serif";ctx.fillText(name,540,324)
  ctx.drawImage(wheel,0,355,1080,1080)
  ctx.save();ctx.translate(140,1436);scope(ctx,peaks,accent,800,144);ctx.restore()
  ctx.font="500 31px monospace";ctx.fillStyle="#ecf0f0"
  ctx.fillText((fixed?"FIXED":"PHYSICAL")+"    /    "+view[48]+" HITS",540,1672)
}
