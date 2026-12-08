// Shared scripted-input scenarios. Each frame = gamepad snapshot in v0.5 screen space (y down).
// Fields: lx,ly (left stick), lb (jump), rb (boost), rt (0..1), rx,ry (right stick), b (cancel).
const F=(n,f)=>Array.from({length:n},(_,i)=>f(i));
const S={};
const blank=()=>({lx:0,ly:0,lb:false,rb:false,lt:false,rt:0,rx:0,ry:0,b:false});
const at=(n,map)=>F(n,i=>Object.assign(blank(),map(i)||{}));
// start: feet on floor at x=1.90 m unless 'start' given ({x, feet} in metres)
S.jump_tap   ={frames:at(80,i=>i===3?{lb:true}:{})};
S.jump_hold  ={frames:at(80,i=>i>=3&&i<70?{lb:true}:{})};
S.run_full   ={frames:at(60,i=>i<40?{lx:1}:{})};
S.run_half   ={frames:at(60,i=>i<40?{lx:0.5}:{})};
S.ground_boost={frames:at(45,i=>i===3?{rb:true}:{})};
S.air_boosts ={frames:at(150,i=>i===2?{lb:true}:i===20?{rb:true,lx:.7,ly:-.7}:(i>=19&&i<=21)?{lx:.7,ly:-.7}:i===45?{rb:true,ly:-1}:(i>=44&&i<=46)?{ly:-1}:i===72?{rb:true,ly:-1}:(i>=71&&i<=73)?{ly:-1}:{})};
S.boost_25deg={frames:at(40,i=>(i>=2&&i<=4)?{lx:.906,ly:-.423,rb:i===3}:{}),start:{x:1.9,feet:0}};
S.jump_up_through={start:{x:3.95,feet:0},frames:at(90,i=>i===3?{lb:true}:{})};
S.boost_through_side={start:{x:2.6,feet:0},frames:at(60,i=>i===2?{lb:true}:i===12?{rb:true,lx:1}:i===11||i===13?{lx:1}:{})};
S.drop_through={start:{x:3.95,feet:1.02},frames:at(60,i=>i>=2&&i<=6?{ly:1,lb:i===4}:{})};
S.ledge_walk ={start:{x:4.30,feet:1.02},frames:at(90,i=>({lx:0.3}))};
S.down_diag_land={frames:at(70,i=>i===2?{lb:true}:(i>=29&&i<=31)?{lx:.7,ly:.7,rb:i===30}:{})};
// --- drawing (RT held + right stick) ---
const ring=(a0,sweep,frames,r=1)=>F(frames,i=>{let a=a0+sweep*i/(frames-1);return {rx:Math.cos(a)*r,ry:Math.sin(a)*r}});
function drawScenario(path,{pre=2,post=8,hold=0}={}){
  const fr=[];for(let i=0;i<pre;i++)fr.push(Object.assign(blank(),{rt:1}));
  for(const p of path)fr.push(Object.assign(blank(),{rt:1},p));
  for(let i=0;i<hold;i++)fr.push(Object.assign(blank(),{rt:1},path.at(-1)));
  for(let i=0;i<post;i++)fr.push(blank());
  return {frames:fr};
}
S.draw_flick_hold_right=drawScenario([{rx:1,ry:0}],{hold:6});
S.draw_flick_hold_up   =drawScenario([{rx:0,ry:-1}],{hold:6});
S.draw_flick_return    =drawScenario([{rx:1,ry:0},{rx:1,ry:0},{rx:0,ry:0},{rx:0,ry:0}]);
S.draw_flick_ramp      =drawScenario([{rx:.5,ry:0},{rx:1,ry:0},{rx:1,ry:0}]);
S.draw_quarter_cw      =drawScenario(ring(-Math.PI/2,Math.PI/2,8));
S.draw_half_cw         =drawScenario(ring(-Math.PI/2,Math.PI,12));
S.draw_half_ccw        =drawScenario(ring(-Math.PI/2,-Math.PI,12));
S.draw_threeq_cw       =drawScenario(ring(Math.PI,1.5*Math.PI,18));
S.draw_full_cw         =drawScenario(ring(0,2*Math.PI,22));
S.draw_full_fast       =drawScenario(ring(0,2*Math.PI,10));
S.draw_arch_top        =drawScenario(ring(Math.PI,Math.PI,14));
S.draw_short_arc       =drawScenario(ring(0,0.9,5));
S.draw_partial_tilt_half=drawScenario(ring(-Math.PI/2,Math.PI,12,.7));
S.rt_tap_quickcast     ={frames:at(20,i=>i>=2&&i<=5?{rt:1}:{})};
S.rt_light_touch       ={frames:at(20,i=>i>=2&&i<=10?{rt:.35,rx:i>4?1:0}:{})};
module.exports=S;
if(require.main===module)require('fs').writeFileSync(__dirname+'/../../tests/feel/scenarios.json',JSON.stringify(S));
