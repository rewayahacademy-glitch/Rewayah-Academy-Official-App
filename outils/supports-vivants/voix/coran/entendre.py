"""Pour chaque lecture : la vraisemblance de chaque son, cinquante fois par seconde (modèle ouvert facebook/wav2vec2-lv-60-espeak-cv-ft).
python entendre.py <dossier> <sourates…>   ->  <dossier>/em/SSS.npy et vocab.json"""
import sys,subprocess,numpy as np,torch,json,os,time
from transformers import Wav2Vec2ForCTC
from huggingface_hub import snapshot_download
torch.set_num_threads(int(os.environ.get("FILS","2"))); R=snapshot_download("facebook/wav2vec2-lv-60-espeak-cv-ft"); m=Wav2Vec2ForCTC.from_pretrained(R).eval(); d=sys.argv[1]; json.dump(json.load(open(R+"/vocab.json")),open(d+"/vocab.json","w")); os.makedirs(d+"/em",exist_ok=True)
def lire(f): return np.frombuffer(subprocess.run(["ffmpeg","-v","quiet","-i",f,"-ac","1","-ar","16000","-f","f32le","-"],capture_output=True).stdout,np.float32).copy()
for s in sys.argv[2:]:
    o=f"{d}/em/{int(s):03d}.npy"
    if os.path.exists(o): continue
    t0=time.time(); x=lire(f"{d}/menshawi_{int(s):03d}.mp3"); x=(x-x.mean())/(x.std()+1e-7); n=len(x)//320; E=np.zeros((n,392),np.float16); pas=16*50; marge=2*50
    for a in range(0,n,pas):
        i0=max(0,a-marge); i1=min(n,a+pas+marge); y=torch.tensor(x[i0*320:i1*320+80])[None]
        with torch.no_grad(): L=torch.log_softmax(m(y).logits[0],-1).numpy()
        k=min(pas,n-a,len(L)-(a-i0)); E[a:a+k]=L[a-i0:a-i0+k]
    np.save(o,E); print(s,n*.02,"s en",round(time.time()-t0),"s",flush=True)
print("FINI",flush=True)
