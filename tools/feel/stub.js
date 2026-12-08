// Minimal DOM stub so the v0.5 prototype script runs headless in node.
const vals={mode:'hybrid',assist:'high',deadzone:'0.30'};
const ctxProxy=new Proxy({}, {get:(t,k)=>k==='createLinearGradient'?()=>({addColorStop(){}}):(typeof k==='string'?(()=>{}):undefined), set:()=>true});
function el(id){return {id,textContent:'',innerHTML:'',style:{},checked:true,get value(){return vals[id]},set value(v){vals[id]=v},getContext:()=>ctxProxy,addEventListener(){},getBoundingClientRect:()=>({left:0,top:0,width:256,height:256}),setPointerCapture(){}};}
const els={};
global.document={getElementById:id=>els[id]||(els[id]=el(id))};
global.window={addEventListener(){}};
global.performance={now:()=>0};
global.requestAnimationFrame=()=>0;global.cancelAnimationFrame=()=>{};
global.navigator={getGamepads:()=>[]};
global.__vals=vals;
