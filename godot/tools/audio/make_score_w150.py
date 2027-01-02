"""Wave 150: the full-length score from the CC0 tracks listed in docs/AUDIO_SOURCES.md. Run with the folder of the downloads: python3 tools/audio/make_score_w150.py <folder> [track ...]"""
import subprocess,re,json,sys,os
SRC=sys.argv[1].rstrip('/')+'/'; OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../../assets/audio/score/'); os.makedirs(OUT,exist_ok=True)
T={ # out: (src, start, length)
'score_title':('throughtheuniverse_3.mp3',0,180),
'score_day_0':('Synth_Wave_0.mp3',0,180),
'score_day_1':('signal_pursuit_0.mp3',0,180),
'score_night_0':('002_Synthwave_15k.mp3',0,172),
'score_night_1':('007_Synthwave_421k.mp3',0,178),
'score_night_2':('Ruskerdax_-_Pondering_the_Cosmos_0.mp3',0,178),
'score_market':('the_casino_120bpm.ogg',0,178),
'score_foundry':('new_factory_129bpm_0.ogg',0,178),
'score_slums':('through_the_sewers_1766bpm.ogg',0,178),
'score_towers':('night_club_chill_100bpm.ogg',0,178),
'score_drive_0':('midnight_drive.ogg',0,178),
'score_drive_1':('net_infiltration_0.mp3',0,178),
'score_fly_0':('001_Synthwave_4k_0.mp3',0,158),
'score_fly_1':('space_elevator_0.mp3',0,178),
'score_combat_0':('ai_fight_120bpm.ogg',0,178),
'score_combat_1':('brute_force_0.mp3',0,157),
'score_boss':('hunter-class_lifeform_1.mp3',0,149),
'score_chase':('system_overload_154bpm.ogg',0,178),
'score_sneak':('orbital_graveyard_0.mp3',0,178)}
only=sys.argv[2:]
for o,(f,st,ln) in T.items():
    if only and o not in only: continue
    d=float(subprocess.run(['ffprobe','-v','error','-show_entries','format=duration','-of','csv=p=0',SRC+f],capture_output=True,text=True).stdout)
    L=min(ln,d-st); pre=f"silenceremove=start_periods=1:start_threshold=-50dB,atrim=0:{L},asetpts=N/SR/TB,afade=t=in:d=0.4,afade=t=out:st={L-5}:d=5,highpass=f=28"
    ln1='loudnorm=I=-16:TP=-2:LRA=9'
    e=subprocess.run(['ffmpeg','-hide_banner','-ss',str(st),'-i',SRC+f,'-af',pre+','+ln1+':print_format=json','-f','null','-'],capture_output=True,text=True).stderr
    j=json.loads(e[e.rindex('{'):e.rindex('}')+1])
    af=pre+','+ln1+f":measured_I={j['input_i']}:measured_TP={j['input_tp']}:measured_LRA={j['input_lra']}:measured_thresh={j['input_thresh']}:offset={j['target_offset']}:linear=true"
    subprocess.run(['ffmpeg','-v','error','-y','-ss',str(st),'-i',SRC+f,'-af',af,'-ar','44100','-ac','2','-map_metadata','-1','-c:a','libvorbis','-q:a','3.5',OUT+o+'.ogg'],check=True)
    e=subprocess.run(['ffmpeg','-nostats','-i',OUT+o+'.ogg','-filter_complex','ebur128=peak=true','-f','null','-'],capture_output=True,text=True).stderr
    print(o,f,f'{d:.0f}s->{L:.0f}s','in',j['input_i'],'out',re.findall(r'I:\s+(-?[\d.]+) LUFS',e)[-1],'peak',re.findall(r'Peak:\s+(-?[\d.]+)',e)[-1],os.path.getsize(OUT+o+'.ogg')//1024,'KB',flush=True)
