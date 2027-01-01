const fs = require("node:fs"), vm = require("node:vm"), assert = require("node:assert/strict");
const path = require("node:path");
const context = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname,"../services/PrivacyGraph.js"),"utf8").replace(/^\.pragma library\s*/,""),context);
const types={audioInput:1,videoSource:2,videoSink:3,untracked:0};
const node=(type,name,props,ready=true)=>({type,name,properties:props,ready});
const mic=node(1,"synthetic.input",{"media.class":"Stream/Input/Audio","application.name":"Discord"});
const source=node(4,"synthetic.source",{"media.class":"Audio/Source"});
const camera=node(2,"camera.synthetic",{"media.class":"Video/Source"});
const consumer=node(0,"synthetic.video",{"media.class":"Stream/Input/Video","application.name":"Camera Demo"});
const screen=node(0,"kwin-screencast-test",{"media.class":"Stream/Output/Video"});
const sharing=node(0,"synthetic.share",{"media.class":"Stream/Input/Video","application.name":"Share Demo"});
const grouped=(a,b)=>({source:a,target:b});
const all=[mic,source,camera,consumer,screen,sharing];
const allLinks=[grouped(source,mic),grouped(camera,consumer),grouped(screen,sharing)];
const results=(ready,nodes,groups,details=false)=>JSON.parse(JSON.stringify(context.describe(context.prepare(ready,nodes,groups,types),details)));
let tests=0;
function check(name,fn) { fn(); tests++; console.log("PASS",name); }
function kinds(nodes,groups) {return results(true,nodes,groups).map(r=>r.kind);}
check("idle and unready graph have no indicators",()=> {
 assert.deepEqual(results(true,all,[]),[]);
 assert.deepEqual(results(false,all,allLinks),[]);
});
check("linked eligible audio input even when counterpart is not mic source",()=> {
 assert.deepEqual(kinds(all,[grouped(source,mic)]),["mic"]);
 assert.deepEqual(kinds(all,[grouped(mic,source)]),["mic"]);
});
check("unlinked input, absent peer, stale endpoint omitted",()=>{
 assert.deepEqual(kinds(all,[grouped(source,null)]),[]);
 assert.deepEqual(kinds([mic],[grouped(source,mic)]),[]);
 assert.deepEqual(kinds([source,mic],[grouped(source,{...mic})]),[]);
});
check("filter plumbing excluded by exact native flags",()=>{
 for (const p of [{"node.link-group":"filter"},{"node.passive":"true"},{"node.passive":"1"},{"stream.capture.sink":"true"},{"stream.capture.sink":"1"}]) {
  const m=node(1,"fixture",{...mic.properties,...p}); assert.deepEqual(kinds([source,m],[grouped(source,m)]),[]);
 }
 const m=node(1,"fixture",{...mic.properties,"node.passive":"false","stream.capture.sink":"0"});
 assert.deepEqual(kinds([source,m],[grouped(source,m)]),["mic"]);
});
check("unready input cannot claim usage",()=>{
 const m=node(1,"fixture",mic.properties,false); assert.deepEqual(kinds([source,m],[grouped(source,m)]),[]);
});
check("camera only linked video consumer",()=>{
 assert.deepEqual(kinds(all,[grouped(camera,consumer)]),["camera"]);
 const c=node(0,"video",{"media.class":"Stream/Output/Video"}); assert.deepEqual(kinds([camera,c],[grouped(camera,c)]),[]);
});
check("KineticWE and explicit screen node marker",()=>{
 assert.deepEqual(kinds(all,[grouped(screen,sharing)]),["screen"]);
 const cast=node(2,"screen-capture-virtual",{"media.class":"Video/Source"});
 assert.deepEqual(kinds([cast,sharing],[grouped(cast,sharing)]),["screen"]);
 const unknown=node(0,"ordinary.video",{"media.class":"Stream/Output/Video"});
 assert.deepEqual(kinds([unknown,sharing],[grouped(unknown,sharing)]),[]);
});
check("deduplicated all three kinds in stable order",()=>{
 assert.deepEqual(kinds(all,[...allLinks,allLinks[0]]),["mic","camera","screen"]);
 assert.deepEqual(kinds(all,[allLinks[2],allLinks[0]]),["mic","screen"]);
});
check("details hidden leaves no application fields",()=>{
 assert.deepEqual(results(true,all,allLinks),[
  {kind:"mic",apps:[],more:false},{kind:"camera",apps:[],more:false},{kind:"screen",apps:[],more:false}
 ]);
 let reads=0;
 const m=node(1,"fixture",{"media.class":"Stream/Input/Audio",get "application.name"(){reads++;return "Discord";}});
 results(true,[source,m],[grouped(source,m)],false); assert.equal(reads,0);
 results(true,[source,m],[grouped(source,m)],true); assert.equal(reads,1);
});
check("hover identity exactly safe application.name, never title",()=>{
 assert.deepEqual(results(true,all,allLinks,true).map(r=>r.apps),[["Discord"],["Camera Demo"],["Share Demo"]]);
 const m=node(1,"fixture",{"media.class":"Stream/Input/Audio","media.title":"PRIVATE_TITLE","application.id":"private.id"});
 assert.deepEqual(results(true,[source,m],[grouped(source,m)],true)[0].apps,[]);
 for (const value of ["abc\nsecret","x\u202ey","x".repeat(257)]) {
  m.properties["application.name"]=value;
  assert.deepEqual(results(true,[source,m],[grouped(source,m)],true)[0].apps,[]);
 }
 m.properties["application.name"]="   Discord   Demo   ";
 assert.deepEqual(results(true,[source,m],[grouped(source,m)],true)[0].apps,["Discord Demo"]);
 m.properties["application.name"]="x".repeat(60);
 assert.equal(Array.from(results(true,[source,m],[grouped(source,m)],true)[0].apps[0]).length,40);
});
check("name count cap and duplicate handling",()=>{
 const clients=["One","Two","One","Three","Four"].map(name=>node(1,"fixture",{"media.class":"Stream/Input/Audio","application.name":name}));
 const r=results(true,[source,...clients],clients.map(c=>grouped(source,c)),true)[0];
 assert.deepEqual(r.apps,["One","Two","Three"]); assert.equal(r.more,true);
});
check("bounded object tracking and overflow fail closed",()=>{
 assert.equal(context.prepare(true,all,allLinks,types).tracked.length,5);
 assert.equal(context.prepare(true,Array(513).fill(source),allLinks,types).valid,false);
 assert.equal(context.prepare(true,all,Array(513).fill(allLinks[0]),types).valid,false);
 const clients=Array.from({length:129},()=>node(1,"fixture",mic.properties));
 assert.equal(context.prepare(true,[source,...clients],clients.map(c=>grouped(source,c)),types).valid,false);
});
console.log("PRIVACY_GRAPH_RESULT",tests,"tests passed");
