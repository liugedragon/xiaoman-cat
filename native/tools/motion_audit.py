"""Build a human-readable motion regression report from archived baseline and a fresh pass."""
from pathlib import Path
import sys, json, hashlib
root=Path(__file__).resolve().parents[1]
checks=root/'checks'
tag=sys.argv[1]
def load(name):
    return json.loads((checks/name).read_text(encoding="utf8"))
a=load('motion_dyn_a_review.json')
z=load('motion_dyn_'+tag+'_review.json')
ne=load('motion_dyn_e.neck.json')
ng=load('motion_dyn_'+tag+'.neck.json')
pa=load('motion_perch_a.review.json')
pd=load('motion_perch_'+tag+'.review.json')
tail=load('motion_tail.json')
rows=[
    '# 小满 0.4 · 动作连续性与形变复核',
    '',
    '每秒 60 帧重放 8,661 帧控制序列，包括加速、急停、连续转向、低姿移动、半途抬头、捞盖和洗脸中断。起点为 0.3 的动作程序。颈部对照从换用连通网格的第一次运行开始。窗台动作单独按每秒 96 帧检查。',
    '',
    '## 脚步与急停',
    '',
    '下表为脚掌关节在水平面上的位移（毫米／帧）。只计算前后两帧同处行走或低姿状态、脚掌相对身体根部低于 0.073 游戏单位的样本。爪离地前后的短暂切换也可能计入。脚掌接近地面是支撑期的近似，不能直接等同于足底真实摩擦。',
    '',
    '| 情况 | 之前均值 | 当前均值 | 当前 95 分位 | 当前 99 分位 | 当前峰值 | 样本数 |',
    '|---|---:|---:|---:|---:|---:|---:|']
for k,label in [('straight','直行与减速'),('turn','连续急转'),('route','日常路线'),('switch','连续改指令')]:
    key='slip_'+k
    v=z[key]
    rows.append(f'| {label} | {a[key][5]:.3f} | {v[5]:.3f} | {v[2]:.3f} | {v[3]:.3f} | {v[4]:.3f} | {v[6]} |')
rows += ['', '单帧最大爪心位移包含空中快速挥爪和近距离动作。日常路线由 %.2f 毫米降至 %.2f 毫米，主动打断理毛和扑抓的段落由 %.2f 毫米降至 %.2f 毫米。' % (a['jump_route'][0][-1],z['jump_route'][0][-1],a['jump_interrupt'][0][-1],z['jump_interrupt'][0][-1]),
    '',
    '## 颈背皮肤的连续性',
    '',
    '每类动作取最多 18 个均匀分布时点。在颈肩区比较变形后的三角面朝向和骨骼混合后的表面法线。下表显示出现反向夹角的区域面积占比，取每组最差时点。它只用于追踪蒙皮挤压和折痕，不能当成穿模帧率。',
    '',
    '| 动作 | 最初连通网格 | 联动修正后 |',
    '|---|---:|---:|']
for k,n in [('idle','回身张望'),('sleep','伏下休息'),('stretch','伸腰'),('remove','取纸'),('sit','坐姿'),('walk','慢步'),('eat','进食')]:
    rows.append(f'| {n} | {ne[k][0]:.2f}% | {ng[k][0]:.2f}% |')
rows += [
    '', '[第一轮颈部近景](neck_shoulder_s0.png) · [第二轮颈部近景](neck_shoulder_s1.png)',
    '', '## 窗台起跳、着地与踩奶',
    '', '对前后足、躯干及尾巴的蒙皮顶点抽样。降落进入台面或地板上方 3 毫米以内视为首次接地。机位、顶点密度和采样时间间隔会影响结果。',
    '', '| 动作 | 前脚先接地 | 后脚接地 | 间隔 | 最初前脚峰速 | 当前前脚峰速 |',
    '|---|---:|---:|---:|---:|---:|']
for k,n in [('jump_up','跳上窗台'),('jump_down','跳回地板')]:
    x,y=pd[k]['fore'],pd[k]['hind']
    rows.append(f'| {n} | {x[6]:.3f} 秒 | {y[6]:.3f} 秒 | {y[6]-x[6]:.3f} 秒 | {pa[k]["fore"][3]:.2f} 米／秒 | {x[3]:.2f} 米／秒 |')
rows += ['', '前后爪采用不同起落时刻。踩奶时前爪依次承重，按软垫轮廓近似模型测得，前爪相对垫面最深约 %.2f 毫米。真实布面还含褶皱。' % max(-pd['knead']['fore'][0],0.),
    '', '[上跳分镜](motion_perch_final_up.png) · [下跳分镜](motion_perch_final_down.png) · [追鸟与踩奶分镜](motion_perch_final_other.png)',
    '', '## 接触检查的范围',
    '', f'尾链回归单独运行 {tail["tested"]} 帧，尾节圆截面与房间道具代理重叠超过 0.25 毫米的帧数为 {tail["risk"]}。该检查以每段的两端和中点代替整条曲面。']
risk={k:v for k,v in z.items() if k.startswith('skull_')}
if risk:
    for k,v in risk.items():
        rows.append(f'- 抬腕与颅面近邻法线检测在 {k[6:]} 捕获 {v[1]} 帧疑似穿插，峰值约 {-v[0]:.2f} 毫米。')
else:
    rows+=['','在已采样的抬腕、急停、洗脸和伸展中，未检出前臂与头面法向交叠大于 1.25 毫米的时点。此处未覆盖每个三角面和任意输入。']
rows += ['','## 重跑当前动作',
    '', '在 native 目录用本机 Godot 和 Python 运行。保留 a、e 两个归档基准，仅覆盖本次测试代号。',
    '', '```powershell',
    '$g = ".\\tools\\godot\\Godot_v4.7.2-stable_win64_console.exe"',
    f'& $g --headless --path game --script ../tools/motion_dynamic.gd -- --qa {tag}',
    f'python .\\tools\\motion_dynamic.py {tag}',
    f'python .\\tools\\motion_neck.py {tag}',
    f'& $g --headless --path game --script ../tools/motion_perch_check.gd -- --qa {tag}',
    f'python .\\tools\\motion_flight.py {tag}',
    '& $g --headless --path game --script ../tools/motion_tail.gd -- --qa',
    f'python .\\tools\\motion_audit.py {tag}',
    '```','','本次检查记录的文件指纹','', '```']
for filename in ('feline.gd','spine_follow.gd','perch_motion.gd','footwork.gd','comfort_motion.gd','tail_contact.gd','cat.res'):
    rows.append(filename+'  '+hashlib.sha256((root/'game/actors'/filename).read_bytes()).hexdigest()[:16])
rows+=['```','']
(checks/'motion_姿态连续性复核.md').write_text('\n'.join(rows),encoding='utf8')
print('Wrote',len(rows),'lines')
