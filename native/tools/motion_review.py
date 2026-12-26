"""Read pose samples from motion_contact.gd and evaluate geometric clearances."""
from pathlib import Path
import sys
import json
import hashlib
from collections import defaultdict
root = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / 'tools/sculpt_lib'))
import numpy as np
from scipy.spatial import cKDTree

checks = root / 'checks'
actor = root / 'game/actors'
snapshot = np.load(root / 'sources/cat.npz')
from pose_palette import read_poses, reference_skin
tags = json.loads((checks / 'motion_frames.json').read_text(encoding='utf-8'))
frames = read_poses(checks / 'motion_frames.bin',tags)
P, N, B, W = reference_skin(frames,original=snapshot)
sheets = json.loads((actor / 'note_bind.json').read_text(encoding='utf-8'))
assert len(tags)==len(frames)
def bone_skin(f,p,b,w):
    x=np.column_stack([p,np.ones(len(p),'f')])
    return np.einsum('na,ncab,nc->nb',x,f[b],w)
def skin(f,idx):
    return bone_skin(f,P[idx],B[idx],W[idx])
def paper(f,key):
    coords,_,bones,weights=(np.array(i) for i in zip(*sheets[key]))
    return bone_skin(f,coords,bones,weights)
def gaps(x,ref,tree,n):
    d,i=tree.query(x)
    return ((x-ref[i])*n[i]).sum(1)
def quick_stats(values):
    return ' / '.join(f'{x:.3f}' for x in (250*np.percentile(values,[0,50,100])))
def interval(values):
    return f'{np.min(values)*250:.3f} 至 {np.max(values)*250:.3f}'

head = (B[:,0]==4)
h0=P[head]
nh=N[head]
tree=cKDTree(h0)
arms={s:np.flatnonzero((B[:,0]>=lo)&(B[:,0]<=lo+2)) for s,lo in [(-1,8),(1,16)]}
tail=np.flatnonzero((B[:,0]>=23)&(B[:,0]<36))
tip=tail[P[tail,2]<-2.04]
body=np.flatnonzero(B[:,0]<=2)
top=body[(P[body,1]>1.08)&(abs(P[body,0])<.25)]
probe=defaultdict(list)
lick=defaultdict(list)
remove=defaultdict(list)
patch=defaultdict(list)
pelvis=defaultdict(list)
dips=defaultdict(list)
rimcheck=defaultdict(list)
wet_run=0
counts=defaultdict(int)
last=''
for j,(f,row) in enumerate(zip(frames,tags)):
    mode,state,age,side,cycle,mouth,span,tilt,visible,flying,dish,knuckle=row
    counts[mode]+=1
    if mode=='face' or (mode=='body' and state in ('groom','wet','hold_lure','strike_lure')):
        arm=skin(f,arms[side])
        local=(arm-f[4,3])@f[4,:3].T
        nearby=local[np.linalg.norm(local-[0,1.244,.817],axis=1)<.525]
        sd=gaps(nearby,h0,tree,nh)
        probe[state].append([j,age,sd.min(initial=1.),int((sd<-.005).sum()),int((sd<-.012).sum())])
        if state=='lick' and visible:
            # Scale factor 0.5 is the radius of Godot's unit SphereMesh.
            c=np.cos(tilt)
            s=np.sin(tilt)
            q=(local-[0,1.244,.817]-mouth)@np.array([[1.,0,0],[0,c,-s],[0,s,c]])
            radial=np.linalg.norm(q,axis=1)*(1.-1./np.maximum(np.linalg.norm(q/(np.array(span)*.5),axis=1),1.e-9))
            lick[side,cycle].append(radial.min())
        if state=='remove' and not flying:
            d,_=cKDTree(arm).query(paper(f,'face'))
            remove[side].append(d.min())
    if (mode=='face' and j%12==0 and not flying) or (mode=='back' and state=='crawl'):
        surface=np.flatnonzero(head) if mode=='face' else top
        pos=skin(f,surface)
        normal=np.einsum('na,ncab,nc->nb',N[surface],f[B[surface],:3,:],W[surface])
        normal/=np.maximum(np.linalg.norm(normal,axis=1)[:,None],1e-6)
        patch[mode].extend(gaps(paper(f,mode),pos,cKDTree(pos),normal))
    if mode=='water' and state=='scoop':
        if last!='scoop':wet_run+=1
        paw=skin(f,arms[side])
        inside=paw[np.linalg.norm(paw[:,[0,2]]-np.array(dish)[[0,2]],axis=1)<.29]
        if len(inside):dips[wet_run].append((inside[:,1]-dish[1]-.135).min())
        rad=np.linalg.norm(paw[:,[0,2]]-np.array(dish)[[0,2]],axis=1)
        rim=(rad>=.299)&(rad<=.327)
        bowl=(rad<.213)
        rim_d=(paw[rim,1]-dish[1]-.161).min(initial=1.)
        base_d=(paw[bowl,1]-dish[1]-.05).min(initial=1.)
        rimcheck[wet_run].append([age,rim_d,base_d])
    if mode=='body':
        y=skin(f,tail)[:,1]
        h=skin(f,tip)[:,1]
        pelvis[state].append([y.min(),skin(f,body[::8])[:,1].min(),h.min(),h.max()])
    last=state
lines=[
    '# 小满 · 姿态与接触自审',
    '',
    f'当前动作采样共 {len(tags)} 帧。额头贴纸通过实际 life.command("head") 启动，分别指定两侧惯用爪，60 帧／秒运行，共 {counts["face"]} 帧、{len(lick)} 次舔爪。另采背贴低走 {counts["back"]} 帧、捞盖和清理湿爪 {counts["water"]} 帧、站坐卧等定点姿态 {counts["body"]} 帧。',
    '',
    '## 贴纸与口爪',
    '',
    f'使用 {frames.shape[1]} 根骨骼和相应的网格权重重建每帧顶点。角膜、舌头、胡须和毛尖不属于本体。前肢检验覆盖抬起一侧的前臂、腕、掌，不含肩关节。距离采用头部网格最近顶点的法向投影估计，负值表示进入表面。这是离散检查，不能替代所有时间点的完整三角形相交测试。下表均为毫米。',
    '',
    '| 动作 | 采样帧数 | 前肢到头部最近间距 | 投影进入超过 1.25 毫米的帧数 | 超过 3 毫米的帧数 |',
    '|---|---:|---:|---:|---:|'
]
for k,n in [('reach','抬爪尝试'),('lick','快速舔爪'),('remove','扫脸取纸'),('groom','日常洗脸'),('wet','舔湿爪')]:
    rows=np.array(probe[k])
    if len(rows):
        dist=rows[:,2].min()
        s='超过检查半径' if dist>=1 else f'{dist*250:.3f}'
        lines.append(f'| {n} | {len(rows)} | {s} | {(rows[:,3]>0).sum()} | {(rows[:,4]>0).sum()} |')
lines+=['',f'- 舌头与爪面按舌头局部椭球的径向间距估算，逐次取最近值，范围为 {interval([min(v) for v in lick.values()])} 毫米。近零表示靠近接触，负值表示压入。']
for side,v in remove.items():
    lines.append(f'- 惯用爪 {side:+d} 从最后一次抬爪至纸片脱离，前臂与爪表面到纸片基底最近点 {min(v)*250:.3f} 毫米。')
for k,n in [('face','额头纸片'),('back','背部纸片')]:
    vals=patch[k]
    lines.append(f'- {n}采用每帧 143 个贴片顶点。与裸皮肤的法向间距最小／中位／最大为 {quick_stats(vals)} 毫米。向内穿透的采样点 {np.sum(np.array(vals)<0)} 个。')
lines.append('- 纸片数值未计入 shader 的轻微翘角和脱落时的揭起动画。毛发有自身厚度，裸皮间距不能直接当作可见悬空。')
for k,v in dips.items():
    lines.append(f'- 第 {k} 次捞盖时，水盘内部最低爪点相对水面的高度 {min(v)*250:.3f} 毫米。水面高度取 0.135 游戏单位，负值表示爪尖已浸水。')
    flags=np.array(rimcheck[k])
    for idx,title in enumerate(['碗沿','碗心内底'],1):
        j=np.argmin(flags[:,idx])
        if flags[j,idx]<.999:
            lines.append(f'  - {title}投影范围内，最低相对高度 {flags[j,idx]*250:.3f} 毫米，见本段 {flags[j,0]:.3f} 秒。')
lines+=['','水盘检查使用半径 0.299–0.327、高度 0.161 的碗沿外包环，和半径小于 0.213、高度 0.050 的内底参考面。负值指出穿插风险，未精算弧面。']
lines+=['','## 地面和尾巴','','每项固定姿态运行约 2 秒。负值表示进入模型本地地面，不含地毯边缘或软垫的局部形变。尾巴使用全部尾部顶点，躯干每隔 8 个顶点取样。步行与伏低姿态展示一个时点；结果不代表每步极值。','',
    '| 动作 | 稳定后躯干最低点（毫米） | 稳定后尾毛基底最低点（毫米） | 尾尖上下缘（毫米） |',
    '|---|---:|---:|---:|'
]
for key in ['sit','sleep','eat','scoop','dig','hiss','crawl','walk','stretch','strike_lure','hold_lure']:
    vals=np.array(pelvis[key])
    lines.append(f'| {key} | {vals[-1,1]*250:.3f} | {vals[-1,0]*250:.3f} | {interval(vals[-1,2:])} |')
if (checks/'motion_tail.json').exists():
    tailcheck=json.loads((checks/'motion_tail.json').read_text(encoding='utf-8'))
    peak=max(tailcheck['gaps'].values())*250
    lines+=['','## 尾链与房间物件','',f"17 段固定输入，共 {tailcheck['tested']} 帧，逐节检查 13 个尾段的起点、中点与末点。按尾根到尾尖半径 19–11.75 毫米，用食碗、水盘、砂盆、床垫、纸箱壁的碰撞代理检查。代理边界重叠超过 0.25 毫米的帧数为 {tailcheck['risk']}。最大修正量为 {peak:.3f} 毫米，最大相邻尾节转角 {tailcheck['angle_deg']:.2f}°，单节长度最大误差 {tailcheck['stretch']*250:.5f} 毫米。", '', '这是对固定路线和碰撞代理的回归，未覆盖每根毛发及任意路线上的全部三角面。']
lines+=['','## 复核方式','','在 native 目录中运行以下指令。命令的 --qa 参数让行为测试使用临时状态，不写入正式存档。','','```powershell',
'& .\\tools\\godot\\Godot_v4.7.2-stable_win64_console.exe --headless --path game --script ../tools/motion_contact.gd -- --qa',
'& .\\tools\\godot\\Godot_v4.7.2-stable_win64_console.exe --headless --path game --script ../tools/motion_tail.gd -- --qa',
'python .\\tools\\motion_review.py',
'```','','[实机高速动作分镜](highspeed.png) · [早期姿态](motionA.png) · [骨架改进后的同机位试镜](motionB.png)','','### 本轮测量的文件指纹','','```']
for file in ['feline.gd','sticker.gd','note_bind.json','cat.res','tail_contact.gd']:
    lines.append(file+'  '+hashlib.sha256((actor/file).read_bytes()).hexdigest()[:16])
lines+=['```','']
text='\n'.join(lines)
(checks/'接触复核.md').write_text(text,encoding='utf-8')
print(text)
