"""Les voix des jeux de lettres en anglais, en espagnol et en portugais (directeur, 02/01/2027 : « on n'entend pas ce qu'ils disent »).

  python voix/langues.py dire    <travail> <langue> [prises]   les prises (Kyutai Pocket TTS, CC-BY 4.0)
  python voix/langues.py choisir <travail> <langue>            la meilleure prise, relue par un second programme
  python voix/langues.py ranger  <travail>                     web/supports/voix/jeux/<langue>/, lib/…/voix_du_jeu_<langue>.g.dart
  Les leçons animées : les mêmes, avec « lecons » à la fin (dire, choisir) ; puis
  python voix/langues.py lecons  <travail> <langue>            web/supports/voix/<langue>/<leçon>-<âge>.m4a, application/voix-<langue>.json

Les phrases et la règle sont celles de voix/dites.py : rien de sacré ne passe par une voix fabriquée. L'arabe n'a pas de voix fabriquée : une consigne mal
dite apprendrait une faute. `HF_HUB_DISABLE_XET=1` quand le réseau n'ouvre que huggingface.co.

Voix : enregistrements libres (CC0). Espagnol et portugais : « lola » et « giovanni » (Common Voice) ; anglais : « caro_davy » et « peter_yearsley » (LibriVox).
"""
import json, os, re, subprocess, sys, time
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import dites, hashlib
from dites import ICI, RACINE, WEB, CHAINE, SR, SUPPORTS, distance, ecris, jeux, lis, m4a, mesurer, muette
NOMS = {"en": ("english", "anglais", {"k": "caro_davy", "b": "peter_yearsley"}), "es": ("spanish", "espagnol", {"k": "lola", "b": "giovanni"}), "pt": ("portuguese", "portugais", {"k": "lola", "b": "giovanni"})}
# La règle, dans ces langues aussi.
INTERDIT = re.compile(r"all[aá]h|\balá\b|\blord\b|señor|senhor|praise|glory|gloria|glória|forgive|perd[oó]n|perdoa|mercy|miseric|\bam[eé]n\b|peace be|la paz|a paz|bismi|salam|prophet|profeta|[\u0600-\u06ff]", re.I)
nu = lambda t: re.sub(r"[^a-zà-ÿ ]", " ", t.lower().replace("’", "'").replace("'", "")).split()


def pages(l):
    """Ce que chaque leçon animée dit dans cette langue (langues/<langue>.json) : { (leçon, âge): { numéro: (qui, phrase) } }. Une phrase que le français tait se tait aussi."""
    T = lis(f"{ICI}/../langues/{l}.json")["dites"]; R = {}
    for s in SUPPORTS:
        h = open(f"{RACINE}/web/supports/{s}.html", encoding="utf-8").read(); i = h.index("window.__LECON=") + 15; D = json.loads(h[i:h.index(";\n", i)])
        for ton, L in D["repliques"].items(): R[s, ton] = {k: (r["qui"], T[r["texte"]]) for k, r in L.items() if not r.get("ar") and not muette(r["texte"]) and not INTERDIT.search(T[r["texte"]])}
    return R


cle = lambda q, t: "l" + hashlib.sha1(f"{q}|{t}".encode()).hexdigest()[:9]


def phrases(l, quoi="jeux"):
    if quoi == "lecons": return [{"id": i, "qui": q, "texte": t} for i, (q, t) in {cle(q, t): (q, t) for L in pages(l).values() for q, t in L.values()}.items()]
    L = [x for x in jeux(l) if not INTERDIT.search(x["texte"])]; return L


def dire(W, l, n="2", quoi="jeux"):
    import soundfile as sf, torch
    from pocket_tts import TTSModel
    torch.set_num_threads(2); modele, _, voix = NOMS[l]; m = TTSModel.load_model(language=modele); E = {q: m.get_state_for_audio_prompt(v) for q, v in voix.items()}; d = f"{W}/{l}"; os.makedirs(d, exist_ok=True); t = time.time()
    for x in phrases(l, quoi):
        # Une leçon a dix fois plus de phrases : une prise, et d'autres pour celles que la relecture refuse.
        s = f"{d}/choix/{x['id']}.json"; refusee = os.path.exists(s) and lis(s)["faute"] > 0.12
        if os.path.exists(s) and not refusee: continue
        # « … » au milieu d'une phrase : la voix s'arrêtait là, et la suite manquait. Une virgule la fait respirer.
        for i in range(int(n) + (3 if refusee else 0)):
            f = f"{d}/{x['id']}.{i}.wav"
            if not os.path.exists(f): torch.manual_seed(100 + i); sf.write(f, m.generate_audio(E[x["qui"]], re.sub(r" ?\| ?", " ", x["texte"]).replace("… ", ", ").replace("…", "...").replace("\u00a0", " ")).numpy(), m.sample_rate)
    print(l, len(phrases(l, quoi)), "phrases,", round(time.time() - t), "s")


def choisir(W, l, quoi="jeux"):
    import soundfile as sf, scipy.signal as ss
    from faster_whisper import WhisperModel
    # Une écoute rapide d'abord ; l'écoute fine seulement quand la première doute.
    E = [WhisperModel(k, device="cpu", compute_type="int8", cpu_threads=2) for k in ("base", "small")]; os.makedirs(f"{W}/{l}/choix", exist_ok=True); mauvaises = []
    for x in phrases(l, quoi):
        s = f"{W}/{l}/choix/{x['id']}"; L = []
        if os.path.exists(s + ".json") and lis(s + ".json")["texte"] == x["texte"] and (quoi == "jeux" or lis(s + ".json")["faute"] <= 0.12 or lis(s + ".json").get("prises") == sum(os.path.exists(f"{W}/{l}/{x['id']}.{n}.wav") for n in range(8))): continue
        for n in range(8):
            f = f"{W}/{l}/{x['id']}.{n}.wav"
            if not os.path.exists(f): continue
            y, sr = sf.read(f, dtype="float32"); h = sr // 100; e = np.sqrt(np.convolve(y ** 2, np.ones(h) / h, "same")); on = np.nonzero(e > max(0.012, e.max() * 0.05))[0]
            if not len(on): continue
            a, b = max(0, on[0] - int(0.06 * sr)), min(len(y), on[-1] + int(0.16 * sr)); z = np.zeros(sr // 3, "float32"); seize = ss.resample_poly(np.concatenate([z, y[a:b], z]), 2, 3).astype("float32"); c = "".join(nu(x["texte"]))
            for M in E:
                S, _ = M.transcribe(seize, language=l, beam_size=3, temperature=0, condition_on_previous_text=False, word_timestamps=quoi == "lecons"); S = list(S); dit = " ".join(q.text for q in S); faute = round(distance(c, "".join(nu(dit))) / max(1, len(c)), 3)
                if faute <= 0.05: break
            L.append((faute, abs((b - a) / sr - 0.062 * len(x["texte"]) - 0.3), n, a, b, dit.strip(), [[float(w.start - 1 / 3), float(w.end - 1 / 3)] for q in S for w in q.words or []]))
            if L[-1][0] <= 0.05: break
        if not L: print("SANS PRISE", x["id"]); continue
        prises = len(L); faute, _, n, a, b, dit, mots = min(L); y, sr = sf.read(f"{W}/{l}/{x['id']}.{n}.wav", dtype="float32"); sf.write(s + ".brut.wav", y[a:b], sr); subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-i", s + ".brut.wav", "-af", CHAINE, "-ac", "1", s + ".wav"], check=True); os.remove(s + ".brut.wav")
        y, sr = sf.read(s + ".wav", dtype="float32"); p = sr // 50; e = np.array([np.mean(y[i:i + p] ** 2) for i in range(0, len(y) - p, p)]) + 1e-12; y = y * 10 ** ((-17 - 10 * np.log10(np.mean(e[e > e.max() * 0.02]))) / 20); q = 0.708; y = np.where(np.abs(y) > q, np.sign(y) * (q + (1 - q) * np.tanh((np.abs(y) - q) / (1 - q))), y); k = int(0.012 * sr); y[:k] *= np.linspace(0, 1, k); y[-k:] *= np.linspace(1, 0, k); sf.write(s + ".wav", y.astype("float32"), sr)
        ecris(s + ".json", {"texte": x["texte"], "qui": x["qui"], "faute": faute, "dit": dit, "mots": mots, "prises": prises})
        if faute > 0.12: mauvaises.append(x["id"]); print(f"{l} {x['id']} {faute:.2f} {x['texte']!r} -> {dit!r}", flush=True)
    print(l, "À REFAIRE :", " ".join(mauvaises) or "aucune")


def ranger(W):
    import soundfile as sf
    for l, (_, nom, _) in NOMS.items():
        d = f"{WEB}/jeux/{l}"; os.makedirs(d, exist_ok=True); G, poids = [], 0
        for f in os.listdir(d): os.remove(f"{d}/{f}")
        for x in phrases(l):
            s = f"{W}/{l}/choix/{x['id']}"; assert lis(s + ".json")["texte"] == x["texte"], x; y, _ = sf.read(s + ".wav", dtype="float32"); n = f"jeux/{l}/{x['qui']}-{x['id']}.m4a"; poids += m4a(y, f"{WEB}/{n}", "40k"); G.append((f"{x['qui']}|{x['texte']}", n))
        open(f"{RACINE}/lib/core/livres_classe/voix_du_jeu_{l}.g.dart", "w", encoding="utf-8").write(f"""// GENERE par outils/supports-vivants/voix/langues.py : ne pas modifier a la main.
// Voix : Kyutai Pocket TTS, par Kyutai (CC-BY 4.0), sur des enregistrements
// libres (CC0). Lu a la demande (`mots_des_livres.dart`).

/// Les phrases que Khadija (`k`) ou Bilal (`b`) dit dans les jeux, en {nom}.
const Map<String, String> phrases = <String, String>{{
""" + "".join(f"  {json.dumps(a, ensure_ascii=False)}: '{b}',\n".replace("$", "\\$") for a, b in G) + "};\n"); print(l, len(G), "phrases,", poids // 1024, "Ko")


def lecons(W, l):
    """Un fichier par leçon et par âge, avec l'instant de chaque mot, les lèvres et la force : la même mesure que les voix françaises."""
    import soundfile as sf
    d = f"{WEB}/{l}"; os.makedirs(d, exist_ok=True); tout = {}
    for (s, ton), L in pages(l).items():
        tete = np.zeros(int(0.4 * SR), "float32"); k = int(0.1 * SR); tete[k:k + 24] = 0.9; suite, n, rep, vide = [tete], len(tete), {}, np.zeros(int(0.16 * SR), "float32")
        for i, (q, t) in L.items():
            f = f"{W}/{l}/choix/{cle(q, t)}"
            if not os.path.exists(f + ".wav"): print("  sans voix :", l, s, ton, i, t); continue
            assert not INTERDIT.search(t); y, _ = sf.read(f + ".wav", dtype="float32"); rep[i] = {"a": round(n / SR, 3), **mesurer(f"{W}/{l}", cle(q, t), t)}; suite += [y, vide]; n += len(y) + len(vide)
        poids = m4a(np.concatenate(suite), f"{d}/{s}-{ton}.m4a", "36k"); tout.setdefault(s, {})[ton] = {"piste": {"fichier": f"voix/{l}/{s}-{ton}.m4a", "repliques": rep}, "poids": poids}; print(f"{l} {s}-{ton} : {len(rep)} phrases, {n / SR:.0f} s, {poids // 1024} Ko")
    ecris(f"{ICI}/../application/voix-{l}.json", tout, separators=(",", ":"))


if __name__ == "__main__": {"lecons": lecons, "dire": dire, "choisir": choisir, "ranger": ranger}[sys.argv[1]](*([os.path.abspath(sys.argv[2])] + sys.argv[3:]))
