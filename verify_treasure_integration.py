from pathlib import Path
import re
D=Path(__file__).parent
v=(D/'Verilog2.v').read_text(); qsf=(D/'click_bait.qsf').read_text()
checks={}
for name in ['treasure_chest_renderer','third_level_yacht_renderer','you_win_renderer']:
 s=(D/(name+'.v')).read_text()
 checks[f'{name} module exists']=f'module {name} (' in s
 checks[f'{name} instantiated']=f'{name} ' in v
 checks[f'{name} in Quartus project']=f'-name VERILOG_FILE {name}.v' in qsf
checks['win states distinct'] = "GAME_WIN           = 4'd11" in v and "GAME_WIN_RELEASE   = 4'd12" in v
checks['win states implemented'] = 'GAME_WIN: begin' in v and 'GAME_WIN_RELEASE: begin' in v
checks['new KEY1 edge guard'] = 'win_key_armed' in v and 'else if (win_key_armed)' in v
checks['chest requires third unlock'] = "assign treasure_collision = third_unlocked && !treasure_claimed && !treasure_caught" in v
checks['chest added to reel collision'] = 'if (treasure_collision)' in v
checks['bomb removes chest'] = "treasure_caught <= 1'b0;" in v.split('if (bomb_hit) begin',1)[1].split('end else begin',1)[0]
checks['chest delivered to win'] = 'if (treasure_caught && !treasure_claimed) begin' in v and 'game_state <= GAME_WIN;' in v
checks['chest kept claimed for high score'] = v.count("treasure_claimed <= 1'b0;") == 2
checks['no automatic money reset on win'] = 'money <=' not in v.split('GAME_WIN: begin',1)[1].split('GAME_WIN_RELEASE: begin',1)[0]
checks['full-screen overlay wins priority'] = v.index('if (win_screen_pixel) begin')>v.index('if (start_screen_pixel) begin')
checks['3rd boat only after unlock']= 'if (third_unlocked && third_yacht_pixel)' in v
checks['second boat excluded at third unlock']= 'end else if (!third_unlocked) begin' in v
checks['3rd yacht limits match middle corridor']= "FINAL_YACHT_HOOK_LEFT  = 10'd201" in v and "FINAL_YACHT_HOOK_RIGHT = 10'd419" in v
checks['chest stationary position correct']= "TREASURE_X = 10'd296" in v and "TREASURE_Y = 11'd1348" in v
checks['hook bottom world Y unchanged']= "THIRD_HOOK_BOTTOM = 11'd1385" in v
checks['fish controllers remain twelve'] = len(re.findall(r'fish_controller\s*#\s*\(',v)) == 12
checks['deep bombs remain ten'] = len(re.findall(r'deep_water_bomb\s*#\s*\(',v)) == 10
checks['65k score cap unchanged']= "MAX_POINTS = 17'd65000" in v
checks['world pixel width unchanged']= 'wire [10:0] world_pixel_y;' in v
# geometric reachability and matching sprite bounds
chest_x,chest_y,width,height=296,1348,48,34
checks['treasure sits on sand']=chest_y+height==1382
checks['treasure is in world']=chest_y+height <= 1440
checks['treasure reachable at bottom']= (310 < chest_x+width and 310+15>chest_x and 1380<chest_y+height and 1380+15>chest_y)
checks['treasure not caught while lowering']= 'if (treasure_collision)' in v.split('GAME_REELING: begin',1)[1].split('GAME_BOMB_HIT: begin',1)[0]
checks['bottom steering added']= 'On level 3 only, steer at the seafloor' in v
checks['game win returns to top']= 'game_state <= GAME_TOP;' in v.split('GAME_WIN_RELEASE: begin',1)[1].split('GAME_LAST_BLAST:',1)[0]
# Strip comments to do crude delimiter balancing for each Verilog source
for f in D.glob('*.v'):
 s=re.sub(r'//[^\n]*','',f.read_text());s=re.sub(r'/\*.*?\*/','',s,flags=re.S)
 tokens=re.findall(r'\b(begin|end|module|endmodule|case|endcase|function|endfunction)\b',s)
 checks[f'{f.name} delimiters']=all(tokens.count(a)==tokens.count(b) for a,b in [('begin','end'),('module','endmodule'),('case','endcase'),('function','endfunction')])
fail=[n for n,v in checks.items() if not v]
print(f'{len(checks)-len(fail)}/{len(checks)} static feature/integration checks passed')
for x in fail:print('FAIL:',x)
if fail:raise SystemExit(1)
