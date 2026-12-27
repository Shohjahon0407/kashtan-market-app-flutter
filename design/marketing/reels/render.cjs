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
 const t=f/30,k=Math.min(6,Math.floor(t/2)),u=k===6?(t-12)/4:t/2-k;
 const rise=85*Math.pow(Math.max(0,1-u*6),3);
 c.fillStyle=green;c.fillRect(0,0,1080,1920);
 if(k<6){
 const i=[2,0,1,4,2,3][k];
 pic(i,0,0,1080,1920,0,1.03+.16*u);
 const g=c.createLinearGradient(0,0,0,1920);
 g.addColorStop(0,"#001c19bb");g.addColorStop(.36,"#001c1900");g.addColorStop(.53,"#001c1911");g.addColorStop(.78,"#001c19ee");g.addColorStop(1,green);
 c.fillStyle=g;c.fillRect(0,0,1080,1920);
 logo(77,224,98);text("Besh Kashtan",293,47,white,375);
 if(!k){
 c.save();c.translate(525,590+rise);c.rotate(-.044);box(-450,-110,900,215,55,white);
 text("OILAVIY GURUH",-29,31,green,0);text("Biz yo‘ldamiz!",55,76,green,0);c.restore();
 text("Mehmonlar yo‘lda.",1270,90,white);
 if(u>.27)text("Uyda nima bor?",1405+65*Math.max(0,1-(u-.27)*8),108,gold)
 }else{
 const [brand,a,b]=[[],["Ofiyat","Oshga vaqt yo‘q?","Tayyor osh!"],["Pokiza Halol","Shashlik-chi?","Marinadi tayyor."],["Go‘sht do‘koni","O‘zingiz pishirasizmi?","Go‘sht tanlang."],["Misqol Market","Salatga-chi?","Sabzavotlar!"],["Xozmak","Voy, piyola","yetmaydi-ku!"]][k];
 box(74,1075+rise,442,84,42,gold);text(brand,1133+rise,42,green,295,395);
 text(a,1280+rise,86,white);text(b,1415+rise,108,gold);
 for(let n=0;n<5;n++)box(80+n*176,1510,158,9,5,n<k?gold:"#ffffff66");
 }
 }else{
 for(let j=0;j<5;j++){
 c.save();c.translate(530+(j-2)*207,505+Math.abs(j-2)*39+rise+12*Math.sin(t*3+j));c.rotate((j-2)*.13);
 box(-128,-188,256,376,38,white);pic(j,-120,-180,240,360,32);c.restore()
 }
 logo(423,754,214);text("Besh Kashtan",1090,105,white);
 text("5 do‘kon. 1 ilova.",1210,82,gold);
 box(102,1320,846,142,71,gold);text("Google Play’dan yuklang",1411,52,green,525,765);
 text("beshkashtan.uz",1550,42,white);
 }
 if(k<6&&u>.92){c.fillStyle=gold;c.fillRect(0,1920*(1-u)/.08,1080,1920)}
 return canvas.toDataURL("image/jpeg",.94).split(",")[1]
 }
 },files.map(file=>"data:image/"+(file.endsWith("jpg")?"jpeg":file.split(".").pop())+";base64,"+fs.readFileSync("../beshkashtan_site/public/"+file).toString("base64")));
 const out=spawn("ffmpeg",["-v","error","-y","-f","image2pipe","-framerate","30","-i","-","-c:v","libx264","-threads","5","-preset","veryfast","-crf","17","-pix_fmt","yuv420p","-movflags","+faststart",__dirname+"/Besh-Kashtan-Reels.mp4"],{stdio:["pipe","inherit","inherit"]});
 for(let i=0;i<480;i++){
 const bytes=Buffer.from(await page.evaluate(i=>window.frame(i),i),"base64");
 if(!out.stdin.write(bytes))await once(out.stdin,"drain");
 }
 out.stdin.end();await browser.close();
})().catch(e=>{console.error(e);process.exit(1)});
