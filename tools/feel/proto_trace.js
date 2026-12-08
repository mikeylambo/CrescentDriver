const Lab=require('./run_proto.js');Lab.pause();
const S=JSON.parse(require('fs').readFileSync(__dirname+'/../../tests/feel/scenarios.json'));
const out={};
const pad=f=>({mapping:'standard',axes:[f.lx,f.ly,f.rx,f.ry],buttons:Array.from({length:17},(_,i)=>{let v=i===4?+f.lb:i===5?+f.rb:i===6?+f.lt:i===7?f.rt:i===1?+f.b:0;return {pressed:v>0.5,value:v}})});
for(const [name,sc] of Object.entries(S)){
  Lab.input(null);Lab.reset();
  const st=sc.start||{x:1.9,feet:0};
  Lab.setPlayer({x:st.x*100,y:472-st.feet*100-37,ground:472-st.feet*100,on:true,vx:0,vy:0});
  const tr=[],casts=[];let e0=Lab.state().energy;
  for(const f of sc.frames){
    const g=pad(f);Lab.input(g,1/60);Lab.step(1/60,g);
    const s=Lab.state();
    if(s.energy<e0-2)casts.push({frame:tr.length,type:s.lastCast,cost:Math.round(e0-s.energy)});
    e0=s.energy;
    tr.push({x:+(s.x/100).toFixed(4),feet:+((472-(s.y+37))/100).toFixed(4),vx:+(s.vx/100).toFixed(3),vy:+(-s.vy/100).toFixed(3),on:s.on,boosts:s.airBoosts,dash:s.dash>0});
  }
  out[name]={trace:tr,casts};
}
require('fs').writeFileSync(__dirname+'/../../tests/feel/proto_out.json',JSON.stringify(out));
for(const [n,o] of Object.entries(out)){const t=o.trace;const apex=Math.max(...t.map(q=>q.feet));console.log(n.padEnd(24),'end x',t.at(-1).x,'feet',t.at(-1).feet,'apex',apex.toFixed(3),'casts',JSON.stringify(o.casts))}
