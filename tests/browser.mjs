import {chromium} from "playwright"
import assert from "node:assert/strict"
import {mkdir} from "node:fs/promises"
const url = new URL(process.argv[2] || "http://localhost:56747")
const args = process.env.TEST_ADDRESS ? ["--host-resolver-rules=MAP "+url.hostname+" "+process.env.TEST_ADDRESS] : []
const browser = await chromium.launch({channel:"chrome",args})
try {
  await mkdir(".build/proof",{recursive:true})
  for (const width of [390,1280]) {
    const page = await browser.newPage({viewport:{width,height:844},hasTouch:width===390})
    const errors=[]
    page.on("response",r=>{if(r.status()>=400)console.error(r.status(),r.url())})
    page.on("pageerror",e=>errors.push(e.message))
    page.on("console",m=>{if(m.type()==="error")errors.push(m.text())})
    await page.goto(url.href)
    const wheel = page.locator("#dial")
    assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth))
    if (width===390) {
      await page.tap("#sound")
      await page.waitForFunction(()=>document.querySelector("#hits").textContent==="Hits 3",null,{timeout:5000})
      await page.tap("#reset")
    } else await page.click("#start")
    await page.waitForFunction(()=>Number(document.querySelector("#hits").textContent.split(" ")[1])>=2,null,{timeout:7000})
    await page.click("#clear")
    await page.click("#material button:nth-child(2)")
    await page.click("#model button:first-child")
    await page.keyboard.press("x")
    const b=await wheel.boundingBox()
    await page.mouse.move(b.x+b.width*.31,b.y+b.height*.35)
    await page.mouse.down()
    await page.mouse.move(b.x+b.width*.78,b.y+b.height*.56,{steps:10})
    await page.mouse.up()
    await page.waitForFunction(()=>document.querySelector("#hits").textContent!=="Hits 0",null,{timeout:3000})
    await page.click("#record")
    await page.click("#reset")
    await page.waitForTimeout(2900)
    await page.screenshot({path:".build/proof/"+width+".png",fullPage:true})
    for(const id of ["#record","#wav"]) {
      const [file]=await Promise.all([page.waitForEvent("download",{timeout:8000}),page.click(id)])
      await file.saveAs(".build/proof/"+width+"-"+file.suggestedFilename())
      console.log(width,file.suggestedFilename())
    }
    assert.deepEqual(errors,[])
    await page.close()
  }
} finally {await browser.close()}
