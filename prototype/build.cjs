const fs=require("node:fs"),path=require("node:path"),vm=require("node:vm");
const src=p=>fs.readFileSync(path.join(__dirname,p),"utf8");
let html=src("index.html");
const code=[];
html=html.replace(/<script src="([^"]+)"><\/script>/g,(_,f)=>{
 const js=src(f);
 new vm.Script(js,{filename:f});
 if(!f.startsWith('vendor/'))code.push(js);
 return '<script>\n'+js.replace(/<\/script/gi,'<\\/script')+'\n</script>';
});
new vm.Script(code.join("\n;\n"));
html+='\n<!--\n'+src('vendor/THREE-LICENSE.txt')+'\n-->\n';
fs.writeFileSync(path.resolve(__dirname,"..","小满的房间.html"),html,"utf8");
console.log(Buffer.byteLength(html),"bytes. Offline build OK.");
