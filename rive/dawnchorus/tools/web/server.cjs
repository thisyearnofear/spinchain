const http=require('http');
const fs=require('fs');
const path=require('path');
const root=__dirname;
const types={'.html':'text/html','.js':'text/javascript','.mjs':'text/javascript','.wasm':'application/wasm','.riv':'application/octet-stream','.png':'image/png','.json':'application/json'};
const isolate=process.env.NO_ISOLATION!=='1';
http.createServer((req,res)=>{
  let url=new URL(req.url,'http://x').pathname;
  if(url==='/') url='/index.html';
  const file=path.normalize(path.join(root,url));
  if(!file.startsWith(root)) {res.writeHead(403);res.end();return;}
  fs.readFile(file,(err,data)=>{
    if(err){res.writeHead(404);res.end('missing');return;}
    const headers={'content-type':types[path.extname(file)]||'application/octet-stream','cache-control':'no-store'};
    if(isolate){headers['cross-origin-opener-policy']='same-origin';headers['cross-origin-embedder-policy']='require-corp';}
    res.writeHead(200,headers);
    res.end(data);
  });
}).listen(Number(process.env.PORT||8177),'0.0.0.0',()=>console.log('listening '+(process.env.PORT||8177)));
