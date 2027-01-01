"""python voix.py <phrases.json> <dossier> <prises> : chaque phrase seule, dite par Khadija (k) ou Bilal (b). Kyutai TTS 1.6B (CC-BY 4.0), voix CC0."""
import os,sys,time,json
os.environ.setdefault("HF_TOKEN","hf_proxyinjectedplaceholder000000000")
import torch,numpy as np,soundfile as sf
torch.set_num_threads(4)
from moshi.models.loaders import CheckpointInfo
from moshi.models.tts import TTSModel
P=json.load(open(sys.argv[1]));out=sys.argv[2];N=int(sys.argv[3]);os.makedirs(out,exist_ok=True)
V={"k":"unmute-prod-website/developpeuse-3.wav","b":"unmute-prod-website/fabieng-enhanced-v2.wav"}
def dit(t):
    for a,b in (("…","..."),("\u00a0"," "),("«",""),("»",""),("  "," ")): t=t.replace(a,b)
    return t.strip()
A=[(x,i) for x in P for i in range(N) if not os.path.exists(f"{out}/{x['id']}.{i}.wav")]
A.sort(key=lambda z:len(z[0]["texte"]))
m=TTSModel.from_checkpoint_info(CheckpointInfo.from_hf_repo("kyutai/tts-1.6b-en_fr"),n_q=32,temp=0.6,device="cpu",dtype=torch.bfloat16)
att={q:m.make_condition_attributes([m.get_voice_path(V[q]),m.get_voice_path(V["b" if q=="k" else "k"])],cfg_coef=2.0) for q in "kb"}
t0=time.time()
for k in range(0,len(A),8):
    lot=A[k:k+8];torch.manual_seed(100+k);t=time.time()
    r=m.generate([m.prepare_script([dit(x.get("dit") or x["texte"])],padding_between=1) for x,_ in lot],[att[x["qui"]] for x,_ in lot])
    with m.mimi.streaming(len(lot)),torch.no_grad(): pcm=np.concatenate([m.mimi.decode(f[:,1:,:]).float().numpy()[:,0] for f in r.frames[m.delay_steps:]],axis=1)
    for j,(x,i) in enumerate(lot):
        y=np.clip(pcm[j],-1,1);fin=r.end_steps[j]
        if fin is not None: y=y[:int((fin+m.final_padding)*m.mimi.frame_size)]
        sf.write(f"{out}/{x['id']}.{i}.wav",y,m.mimi.sample_rate);json.dump([[w,s/m.mimi.frame_rate] for w,s in r.all_transcripts[j]],open(f"{out}/{x['id']}.{i}.json","w"))
    print(f"{k+len(lot)}/{len(A)} {time.time()-t:.0f}s",flush=True)
print("VOIX_OK",round(time.time()-t0))
