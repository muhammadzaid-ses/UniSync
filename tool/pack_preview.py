import base64, json, gzip
from pathlib import Path
web=Path('build/web')
files=['canvaskit/canvaskit.js','canvaskit/canvaskit.wasm','main.dart.js'] + [str(f.relative_to(web)) for f in (web/'assets').rglob('*') if f.is_file()]
data={name:base64.b64encode(gzip.compress((web/name).read_bytes(),compresslevel=6,mtime=0)).decode() for name in files}
html="""<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>UniSync</title>
<link rel="icon" href="data:image/png;base64,__ICON__">
<style>html,body{margin:0;background:#f5ebdb;color:#4b2e21}#progress{font:700 18px system-ui;position:fixed;inset:0;display:grid;align-content:center;justify-items:center;z-index:100000;background:#f5ebdb}#progress span{width:44px;height:5px;border-radius:5px;background:#d3a576;animation:load .8s infinite alternate;margin-top:14px}@keyframes load{to{transform:scaleX(.4);opacity:.4}}@media(prefers-reduced-motion:reduce){#progress span{animation:none}}</style>
</head>
<body><div role="status" id="progress">UniSync<span></span></div>
<script>
__ENGINE__
</script>
<script>
(async()=>{
const packaged=__FILES__;
const raw=async name=>{
  const decoded=atob(packaged[name]);
  const bytes=Uint8Array.from(decoded,c=>c.charCodeAt(0));
  return new Response(new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer();
};
const script=async name=>URL.createObjectURL(new Blob([await raw(name)],{type:'text/javascript'}));
window.fetch=async function(resource) {
 const loc=decodeURIComponent(new URL(resource.url||String(resource),document.baseURI).pathname);
 const key=loc.slice(loc.indexOf('/assets/')+1);
 if (Object.prototype.hasOwnProperty.call(packaged,key)) {
   return new Response(await raw(key),{headers:{'Content-Type':key.endsWith('.json')?'application/json':'application/octet-stream'}});
 }
 return new Response('This local preview has no network access.',{status:404});
};
window.addEventListener('flutter-first-frame',()=>document.getElementById('progress')?.remove(),{once:true});
const [url,wasm,main]=await Promise.all([script('canvaskit/canvaskit.js'),raw('canvaskit/canvaskit.wasm'),script('main.dart.js')]);
const kit=await import(url);
window.flutterCanvasKit=await kit.default({instantiateWasm:(imports,receive)=>{WebAssembly.instantiate(wasm,imports).then(({instance,module})=>receive(instance,module));return {};}});
_flutter.buildConfig={useLocalCanvasKit:true,builds:[{compileTarget:'dart2js',renderer:'canvaskit',mainJsPath:main}]};
await _flutter.loader.load({config:{canvasKitVariant:'full',fontFallbackBaseUrl:'assets/local/'}});
})().catch(e=>{
 console.error(e);
 document.getElementById('progress').textContent='Open the downloaded file in a recent version of Chrome or Edge to run UniSync.';
});
</script></body></html>"""
html=html.replace('__ENGINE__',(web/'flutter.js').read_text()).replace('__FILES__',json.dumps(data)).replace('__ICON__',base64.b64encode(Path('web/favicon.png').read_bytes()).decode())
Path('UniSync.html').write_text(html)
print(len(html),files)
