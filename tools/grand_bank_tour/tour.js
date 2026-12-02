import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

const byId = id => document.getElementById(id);
const panel = byId('panel');
const enter = byId('enter');
const status = byId('status');
const plan = byId('plan').getContext('2d');
const { rooms, boxes, signs, points, spawn, lights = [] } = JSON.parse(byId('layout').textContent);
const names = ['B2 · BULLION','B1 · CASH SERVICES','G · GRAND HALL','01 · TRADING','02 · EXECUTIVE','R · ROOF'];
const shortcuts = ['Bullion','Cash services','Grand Hall','Trading','Executive','Roof'];
const eye = 1.67;
const radius = 0.27;
const step = 0.28;
const cellSize = 4;
const cells = new Map();
const cellKey = (x,z) => Math.floor(x / cellSize) + ':' + Math.floor(z / cellSize);
const keys = new Set();
const foot = new THREE.Vector3(...spawn);
let yaw = Math.atan2(spawn[0],spawn[2]), pitch = 0.16, falling = 0, renderer;

for (const [[x,y,z],[w,h,d],angle] of boxes) {
  const c = Math.cos(angle), s = Math.sin(angle);
  const edgeX = Math.abs(w*c/2)+Math.abs(d*s/2)+radius;
  const edgeZ = Math.abs(w*s/2)+Math.abs(d*c/2)+radius;
  const box = { x,z,c,s,w:w/2,d:d/2,bottom:y-h/2,top:y+h/2 };
  for(let i=Math.floor((x-edgeX)/cellSize);i<=Math.floor((x+edgeX)/cellSize);i++) {
    for(let j=Math.floor((z-edgeZ)/cellSize);j<=Math.floor((z+edgeZ)/cellSize);j++) {
      const key = i+':'+j;
      if(!cells.has(key)) cells.set(key,[]);
      cells.get(key).push(box);
    }
  }
}

function touched(x,z,margin) {
  return (cells.get(cellKey(x,z)) ?? []).filter(b => {
    const dx=x-b.x, dz=z-b.z;
    return Math.abs(dx*b.c-dz*b.s)<b.w+margin && Math.abs(dx*b.s+dz*b.c)<b.d+margin;
  });
}
function moveAxis(x,z) {
  const contacts = touched(x,z,radius);
  const floor = Math.max(foot.y, ...touched(x,z,0.065).filter(b=>b.top<=foot.y+step).map(b=>b.top));
  if (contacts.some(b=>b.top>floor+0.025 && b.bottom<floor+eye && b.top>foot.y+step)) return;
  foot.set(x,floor,z);
}

const scene = new THREE.Scene();
scene.background = new THREE.Color('#7b9eae');
scene.fog = new THREE.FogExp2('#8ba5ac',0.008);
const camera = new THREE.PerspectiveCamera(68,innerWidth/innerHeight,0.045,185);
camera.rotation.order='YXZ';
scene.add(new THREE.HemisphereLight(0xfff4de,0x9babb7,2.05));
const sun = new THREE.DirectionalLight(0xffe6bc,1.65);
sun.position.set(18,35,27);
scene.add(sun);
sun.castShadow=true;
sun.shadow.mapSize.set(2048,2048);
Object.assign(sun.shadow.camera,{left:-45,right:45,top:36,bottom:-40,near:0.1,far:140});
sun.shadow.camera.updateProjectionMatrix();
sun.shadow.normalBias=0.028;
sun.position.set(-32,51,37);
sun.target.position.set(0,2,-12);
scene.add(sun.target);
for(const [at,tint,energy,range] of lights){
  const light=new THREE.PointLight('#'+tint,energy*22,range,2);
  light.position.set(...at);scene.add(light);
}
const facing = [];

function batch(root) {
  root.updateMatrixWorld(true);
  const groups = new Map();
  const fallback = [];
  root.traverse(o=>{
    if(!o.isMesh) return;
    if(Array.isArray(o.material)||o.isSkinnedMesh||o.geometry.morphAttributes.position) {
      fallback.push(o); return;
    }
    const key=o.material.uuid+':'+Object.keys(o.geometry.attributes).sort().join(',');
    if(!groups.has(key)) groups.set(key,{material:o.material, geometries:[]});
    groups.get(key).geometries.push((o.geometry.index?o.geometry.toNonIndexed():o.geometry.clone()).applyMatrix4(o.matrixWorld));
  });
  for(const {material,geometries} of groups.values()){
    const geometry=mergeGeometries(geometries);
    if(geometry) {
      const mesh = new THREE.Mesh(geometry,material);
      mesh.castShadow = !material.transparent;
      mesh.receiveShadow = true;
      scene.add(mesh);
    }
    geometries.forEach(g=>g.dispose());
  }
  for(const o of fallback) {
    if(o.isSkinnedMesh) continue;
    const copy=o.clone(false);
    o.matrixWorld.decompose(copy.position,copy.quaternion,copy.scale);
    scene.add(copy);
  }
}

function addSigns() {
  for(const [text,position,size,billboard] of signs){
    const ca=document.createElement('canvas');
    ca.width=1024;ca.height=134;
    const ctx=ca.getContext('2d');
    ctx.font='bold 51px Georgia';
    const w=Math.min(1010,Math.ceil(ctx.measureText(text).width)+76);
    ctx.fillStyle='#19332e';ctx.fillRect((1024-w)/2,17,w,100);
    ctx.strokeStyle='#c49b55';ctx.lineWidth=4;ctx.strokeRect((1024-w)/2+5,22,w-10,90);
    ctx.fillStyle='#f0d092';ctx.textAlign='center';ctx.fillText(text,512,85,996);
    const map=new THREE.CanvasTexture(ca);map.colorSpace=THREE.SRGBColorSpace;
    const width=Math.min(8, size*590);
    const plate=new THREE.Mesh(new THREE.PlaneGeometry(width,width*134/1024),new THREE.MeshBasicMaterial({map,transparent:true,side:THREE.DoubleSide,toneMapped:false}));
    plate.position.set(...position);
    if(billboard) facing.push(plate);
    scene.add(plate);
  }
}

function updateMap() {
  const k = Math.max(-2,Math.min(3,Math.floor((foot.y+0.7)/3.7)));
  const cx=x=>80+x*2.24, cz=z=>13+(z+48)*2.24;
  plan.clearRect(0,0,160,157);
  const onFloor=rooms.filter(r=>r[0]===k);
  const room=onFloor.find(r=>r[2]!=='void'&&r[3].some(([x,z,w,d])=>foot.x>=x&&foot.x<x+w&&foot.z>=z&&foot.z<z+d));
  byId('floor').textContent=names[k+2];
  byId('location').textContent=room?.[1] ?? (k===0?'Street & front steps':'Landing');
  for(const [,,kind,rects] of onFloor){
    plan.fillStyle=kind==='void'||kind==='shaft'?'#182320':kind==='open'||kind==='well'?'#436251':'#53615a';
    plan.strokeStyle='#293b34';
    for(const [x,z,w,d] of rects){
      plan.fillRect(cx(x),cz(z),w*2.24,d*2.24);
      plan.strokeRect(cx(x),cz(z),w*2.24,d*2.24);
    }
  }
  plan.save();
  plan.translate(Math.max(6,Math.min(154,cx(foot.x))),Math.max(7,Math.min(150,cz(foot.z))));
  plan.rotate(-yaw);
  plan.fillStyle='#ffe19d';
  plan.beginPath();plan.moveTo(0,-7);plan.lineTo(4,5);plan.lineTo(-4,5);plan.fill();plan.restore();
}

const locked = () => document.pointerLockElement === renderer.domElement;
enter.onclick = () => {
  try {
    const request = renderer.domElement.requestPointerLock();
    request?.catch(()=>status.textContent='Click and drag to look. WASD still moves you.');
  } catch { status.textContent='Click and drag to look. WASD still moves you.'; }
  enter.blur();
  panel.hidden=true;
  byId('dot').hidden=false;
};
document.addEventListener('pointerlockchange',()=>{
  panel.hidden=locked(); byId('dot').hidden=!locked();keys.clear();
});
document.addEventListener('keydown',e=>{
  if(e.code==='Escape') { panel.hidden=false; keys.clear(); }
  if(!panel.hidden) return;
  keys.add(e.code);
  if(['KeyW','KeyA','KeyS','KeyD','ArrowUp','ArrowDown','ArrowLeft','ArrowRight'].includes(e.code)) e.preventDefault();
});
document.addEventListener('keyup',e=>keys.delete(e.code));
window.addEventListener('blur',()=>keys.clear());
document.addEventListener('mousemove',e=>{
  if(!locked() && (panel.hidden===false || !(e.buttons&1))) return;
  if(Math.abs(e.movementX)>240 || Math.abs(e.movementY)>240) return;
  yaw-=e.movementX*0.0025;
  pitch=THREE.MathUtils.clamp(pitch-e.movementY*0.0025,-1.48,1.48);
});
for(const [i,name] of shortcuts.entries()) {
  const b=document.createElement('button');
  b.textContent=name;b.onclick=()=>{foot.set(...points[i]);yaw=0;pitch=0;falling=0;enter.click();};
  b.disabled=true;
  byId('stops').append(b);
}

let last=0;
function frame(now) {
  const dt=Math.min((now-last)*0.001,0.04);last=now;
  if(panel.hidden){
    const dx=Number(keys.has('KeyD')||keys.has('ArrowRight'))-Number(keys.has('KeyA')||keys.has('ArrowLeft'));
    const dz=Number(keys.has('KeyS')||keys.has('ArrowDown'))-Number(keys.has('KeyW')||keys.has('ArrowUp'));
    const speed=keys.has('ShiftLeft')?6.7:4.1;
    const scale=dt*speed/Math.max(1,Math.hypot(dx,dz));
    moveAxis(foot.x+(dx*Math.cos(yaw)+dz*Math.sin(yaw))*scale,foot.z);
    moveAxis(foot.x,foot.z+(-dx*Math.sin(yaw)+dz*Math.cos(yaw))*scale);
    const floor=Math.max(-60,...touched(foot.x,foot.z,0.05).filter(b=>b.top<=foot.y+0.04).map(b=>b.top));
    falling+=dt*14;
    foot.y=Math.max(floor,foot.y-falling*dt);
    if(foot.y===floor) falling=0;
    if(foot.y< -13){foot.set(...spawn);falling=0;}
  }
  camera.position.set(foot.x,foot.y+eye,foot.z);
  camera.rotation.set(pitch,yaw,0);
  for(const sign of facing) sign.rotation.y=Math.atan2(camera.position.x-sign.position.x,camera.position.z-sign.position.z);
  updateMap();
  renderer.render(scene,camera);
  requestAnimationFrame(frame);
}
try {
  renderer=new THREE.WebGLRenderer({antialias:true});
  renderer.domElement.className='world';document.body.prepend(renderer.domElement);
  renderer.setPixelRatio(Math.min(devicePixelRatio,1.6));
  renderer.shadowMap.enabled=true;
  renderer.shadowMap.autoUpdate=false;
  renderer.shadowMap.needsUpdate=true;
  renderer.toneMapping=THREE.ACESFilmicToneMapping;
  function resize(){renderer.setSize(innerWidth,innerHeight);camera.aspect=innerWidth/innerHeight;camera.updateProjectionMatrix();}
  resize();window.addEventListener('resize',resize);
  const glb=Uint8Array.from(atob(byId('geometry').textContent),c=>c.charCodeAt(0)).buffer;
  const model=await new GLTFLoader().parseAsync(glb,'');
  batch(model.scene);addSigns();
  enter.disabled=false;for(const b of byId('stops').children)b.disabled=false;
  status.textContent='Explore the Head Office from the street to the bullion reserve. Use a floor shortcut to jump straight to a landmark.';
  requestAnimationFrame(frame);
} catch(error) {
  console.error(error);
  status.textContent='The 3D tour could not start. Open the downloaded HTML in a desktop browser with WebGL 2 enabled.';
}
