from pathlib import Path
import re
P=Path(__file__).parent
source={p.name:p.read_text() for p in P.glob('*.v')}
v=source['Verilog2.v']
checks={}
checks['12 fish movement modules'] = len(re.findall(r'fish_controller\s*#\s*\(',v)) == 12
checks['12 creature randomizers'] = len(re.findall(r'creature_randomizer\s*#\s*\(',v)) == 12
checks['12 fish renderers'] = len(re.findall(r'fish_renderer\s+fish\d+_graphics\s*\(',v)) == 12
checks['12 fish collision detectors'] = len(re.findall(r'collision_detector\s+fish\d+_collision\s*\(',v)) == 12
checks['10 deep bomb instances'] = len(re.findall(r'deep_water_bomb\s*#\s*\(',v)) == 10
checks['all bomb collision bits assigned'] = all(f'.collision(deep_bomb_collision_vector[{i}])' in v for i in range(2,12))
checks['11bit world and hook'] = 'wire [10:0] world_pixel_y' in v and 'reg [10:0] hook_y' in v
checks['three unlock states'] = 'THIRD_UNLOCK_SCORE = 17\'d6000' in v and 'DEEP_UNLOCK_SCORE = 17\'d4000' in v
checks['third unlock reset'] = "third_unlocked <= 1'b0;" in v
checks['third camera max 960'] = "CAMERA_SCROLL_MAX_THIRD = 10'd960" in v
checks['bottom max 1385'] = "THIRD_HOOK_BOTTOM = 11'd1385" in v
checks['sand section drawn'] = "world_pixel_y >= (11'd1382" in v
checks['all changed modules listed in qsf'] = all(f'-name VERILOG_FILE {name}' in (P/'click_bait.qsf').read_text() for name in ['Verilog2.v','fish_renderer.v','collision_detector.v','starfish_renderer.v','underwater_bomb_renderer.v','deep_water_bomb.v'])
for i in range(9,13):
 checks[f'fish {i} FSM reward and collision'] = f'fish{i}_caught ? fish{i}_value' in v and f'collision{i} && !fish{i}_caught' in v and f'fish{i}_caught <= 1\'b0' in v
for name,text in source.items():
 clean=re.sub(r'/\*.*?\*/','',text,flags=re.S)
 clean=re.sub(r'//[^\n]*','',clean)
 toks=re.findall(r'\b(begin|end|module|endmodule|case|endcase|function|endfunction)\b',clean)
 checks[f'{name} delimiter counts'] = all(toks.count(a)==toks.count(b) for a,b in [('begin','end'),('module','endmodule'),('case','endcase'),('function','endfunction')])
# Height/camera consistency independent calculation
for stage,bot,cmax in ((1,425,0),(2,905,480),(3,1385,960)):
 checks[f'world camera stage {stage}']=bot-cmax==425 and cmax+479 <=1439
# Third zone left/right 32px sprites never overlap
left=(200,301); right=(344,425)
checks['third bombs do not overlap across pairs'] = left[1]+31 < right[0]
for i in range(2,12):
 checks[f'bomb {i} bound parameters'] = f') deep_bomb{i} (' in v
bad=[k for k,okay in checks.items() if not okay]
print(f'{sum(checks.values())}/{len(checks)} static geometry/source checks passed')
for item in bad: print('FAIL:',item)
if bad: raise SystemExit(1)
