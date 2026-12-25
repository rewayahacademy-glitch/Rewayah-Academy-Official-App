"""Enregistre un dialogue entier d'un seul souffle : les deux voix se répondent, le ton vient tout seul.

Usage : python dialogue.py <texte.json> <dossier des prises> [prises=4] [graine]      (avec .venv-dialogue)
Lit   : studio/src/pubs/serie2/textes/<video>.json (`dit`, sinon `texte` ; `qui`)
Écrit : <dossier>/pNN.wav et pNN.json (les voix, la graine, l'instant de chaque mot)

Modèle : Kyutai TTS 1.6B, français et anglais (licence CC-BY 4.0), entraîné sur de vraies conversations. Les deux voix de jeu
sont des enregistrements libres (CC0) ; ce sont les voix de nos présentateurs depuis le 22/12/2026.
Quatre prises de 45 s en six minutes, sur quatre cœurs, sans carte graphique. Réglages : CHALEUR (0,6), CFG (2), PAD (0 ; 1
articule davantage et ralentit), NQ (32), FILS (4). Jamais en même temps qu'un rendu.
"""
import os, sys, time, json
os.environ.setdefault("HF_TOKEN","hf_proxyinjectedplaceholder000000000")
import torch, numpy as np, soundfile as sf
torch.set_num_threads(int(os.environ.get("FILS","4")))
from moshi.models.loaders import CheckpointInfo
from moshi.models.tts import TTSModel
E=os.environ.get; texte_f,out=sys.argv[1:3]; N=int(sys.argv[3]) if len(sys.argv)>3 else 4; g=int(sys.argv[4]) if len(sys.argv)>4 else 21
VOIX={"k":E("VOIX_K","unmute-prod-website/developpeuse-3.wav"),"b":E("VOIX_B","unmute-prod-website/fabieng-enhanced-v2.wav")}
lignes=[l for l in json.load(open(texte_f,encoding="utf-8"))["lignes"] if not l.get("muet")]; vk,vb=VOIX["k"],VOIX["b"]
# Ce que la voix doit lire pour bien dire ; les répliques qui se suivent du même côté ne font qu'un tour.
DIRE=(("Rewayah","Riwaya"),("ﷺ","paix et salut sur lui"),("…","..."))
S=[] if lignes[0]["qui"]=="k" else [""]
dernier=None
for l in lignes:
    dit=l.get("dit") or l["texte"]
    for x,y in DIRE: dit=dit.replace(x,y)
    if l["qui"]==dernier: S[-1]+=" "+dit
    else: S.append(dit)
    dernier=l["qui"]
os.makedirs(out,exist_ok=True); t=time.time()
m=TTSModel.from_checkpoint_info(CheckpointInfo.from_hf_repo("kyutai/tts-1.6b-en_fr"),n_q=int(E("NQ","32")),temp=float(E("CHALEUR","0.6")),device="cpu",dtype=torch.bfloat16)
att=m.make_condition_attributes([m.get_voice_path(x) for x in (vk,vb)],cfg_coef=float(E("CFG","2.0")))
ent=lambda: m.prepare_script(S,padding_between=int(E("PAD","0")))
torch.manual_seed(g); n=[0]
def vu(_):
    n[0]+=1
    if n[0]%100==0: print(f"  {n[0]*0.08:.0f} s de voix, {time.time()-t:.0f} s",flush=True)
r=m.generate([ent() for _ in range(N)],[att]*N,on_frame=vu)
with m.mimi.streaming(N), torch.no_grad():
    pcm=np.concatenate([m.mimi.decode(f[:,1:,:]).float().numpy()[:,0] for f in r.frames[m.delay_steps:]],axis=1)
deja=len([f for f in os.listdir(out) if f.startswith("p") and f.endswith(".wav")])
for i in range(N):
    y=np.clip(pcm[i],-1,1); fin=r.end_steps[i]
    if fin is not None: y=y[:int((fin+m.final_padding)*m.mimi.frame_size)]
    nom=f"{out}/p{deja+i+1:02d}"; sf.write(nom+".wav",y,m.mimi.sample_rate)
    json.dump({"voix":[vk,vb],"graine":g,"mots":[[w,round(s/m.mimi.frame_rate,2)] for w,s in r.all_transcripts[i]] if hasattr(r,"all_transcripts") else None,"tours":S},open(nom+".json","w"),ensure_ascii=False)
    print(nom,round(len(y)/m.mimi.sample_rate,1),"s","fini" if fin is not None else "PAS FINI",flush=True)
print("LOT_OK",round(time.time()-t),"s",flush=True)
