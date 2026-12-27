const { chromium } = require("../../../../beshkashtan_site/node_modules/playwright");
const fs = require("node:fs");
const {spawn} = require("node:child_process");
const {once} = require("node:events");
(async()=>{
 const browser=await chromium.launch({channel:"chrome"});
 const page=await browser.newPage();
 const files=["ofiyat-osh.webp","shashlik-jaz.jpg","grocery.webp","xozmak.webp","gosht.webp","app-logo.png"];
 await page.evaluate(async sources=>{
 const images=await Promise.all(sources.map(async src=>{const im=new Image();im.src=src;await im.decode();return im}));
 const canvas=document.createElement("canvas");canvas.width=1080;canvas.height=1920;
 const c=canvas.getContext("2d",{alpha:false,willReadFrequently:true});
 const green="#003c32",gold="#ffda65",white="#fffaf0";
 function box(x,y,w,h,r,color){c.fillStyle=color;c.beginPath();c.roundRect(x,y,w,h,r);c.fill()}
 function pic(i,x,y,w,h,r,z=1){
 const im=images[i],s=Math.max(w/im.width,h/im.height)*z;
 c.save();c.beginPath();c.roundRect(x,y,w,h,r);c.clip();
 c.drawImage(im,x+(w-im.width*s)/2,y+(h-im.height*s)/2,im.width*s,im.height*s);c.restore()
 }
 function text(s,y,size,color,x=525,max=914){c.font="bold "+size+"px DejaVu Sans";c.fillStyle=color;c.textAlign="center";c.fillText(s,x,y,max)}
 function logo(x,y,d){box(x,y,d,d,d*.24,"white");pic(5,x+4,y+4,d-8,d-8,d*.22)}
 window.frame=f=>{
 const t=f/30, rise=90*Math.max(0,1-(t-19.38)*4)**2;
 c.fillStyle=green;c.fillRect(0,0,1080,1920);
 if(t<19.38){
 const rows=[[0,"Voy, tashqari","sovuuuqq!"],[3.5,"Aziz, ochvor!","Muzlab qoldim!"],[7.35,"Iye, senga","nima bo‘ldi?"],[10,"Birpas isinib olay,","o‘rtoq."],[12.1,"Oyim shu sovuqda","do‘konga chiqarvordilar-a!"],[15.6,"Iye, sizlar hali ham","do‘konga chiqib yuribsizlarmi?"]];
 const i=rows.findLastIndex(r=>r[0]<=t), [at,a,b]=rows[i], d=t-at,az=i===2||i===5;
 pic([2,3,0,0,2,3][i],0,0,1080,1920,0,1.05+d*.035);
 c.fillStyle=az?"#002b24a6":"#072946ad";c.fillRect(0,0,1080,1920);
 for(let n=0;n<100;n++){c.beginPath();c.arc((n*337+t*25)%1080,(n*159+t*(90+n))%1920,2+n%6,0,7);c.fillStyle="#ffffff88";c.fill()}
 logo(77,224,98);text("Besh Kashtan",293,47,white,375);
 text("QISH  /  PARKENT",510,41,white);
 c.save();c.translate(az?560:507,935+130*Math.max(0,1-d*4)**3);c.rotate(az?.036:-.036);
 box(-455,-224,910,448,62,az?gold:white);
 text(az?"AZIZ":"DO‘STI",-115,42,green,0);
 text(a,0,79,green,0,835);text(b,118,82,green,0,830);c.restore();
 box(90,1480,860,9,4,"#ffffff66");box(90,1480,860*t/19.38,9,4,gold);
 }else{
 for(let j=0;j<5;j++){
 c.save();c.translate(530+(j-2)*207,505+Math.abs(j-2)*39+rise+12*Math.sin(t*3+j));c.rotate((j-2)*.13);
 box(-128,-188,256,376,38,white);pic(j,-120,-180,240,360,32);c.restore()
 }
 logo(423,754,214);text("Besh Kashtan",1090,105,white);
 text("Uydan buyurtma bering!",1210,82,gold);
 box(102,1320,846,142,71,gold);text("Google Play’dan yuklang",1411,52,green,525,765);
 text("beshkashtan.uz",1550,42,white);
 }
 return canvas.toDataURL("image/jpeg",.94).split(",")[1]
 }
 },files.map(file=>"data:image/"+(file.endsWith("jpg")?"jpeg":file.split(".").pop())+";base64,"+fs.readFileSync("../beshkashtan_site/public/"+file).toString("base64")));
 const out=spawn("ffmpeg",["-v","error","-y","-f","image2pipe","-framerate","30","-i","-","-i","/home/shohjahon/Downloads/Besh_Kashtan_Gemini_19s.wav","-af","apad=whole_dur=23","-c:a","aac","-b:a","192k","-c:v","libx264","-threads","5","-preset","veryfast","-crf","17","-pix_fmt","yuv420p","-movflags","+faststart",__dirname+"/Besh-Kashtan-Qish.mp4"],{stdio:["pipe","inherit","inherit"]});
 for(let i=0;i<690;i++){
 const bytes=Buffer.from(await page.evaluate(i=>window.frame(i),i),"base64");
 if(!out.stdin.write(bytes))await once(out.stdin,"drain");
 }
 out.stdin.end();await browser.close();
})().catch(e=>{console.error(e);process.exit(1)});

