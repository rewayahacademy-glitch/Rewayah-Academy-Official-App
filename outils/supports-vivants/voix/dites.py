"""Les voix de Bilal et de Khadija dans l'application : ce qu'elles disent, ce qu'elles taisent, et les fichiers que l'application sert.

  python voix/dites.py liste   <travail>              écrit ce qui reste à enregistrer (<travail>/neuves.json, <travail>/jeux.json)
  python voix/kyutai.py <travail>/neuves.json <travail>/prises 2      les prises (Kyutai TTS 1.6B)
  python voix/dites.py choisir <travail>              garde la meilleure prise de chaque phrase, relue par un second modèle ; son de studio
  python voix/dites.py ranger  <travail>              écrit web/supports/voix/, application/voix.json, lib/…/voix_du_jeu.g.dart, et la liste des phrases
  python voix/dites.py ajouter <travail> <construit>  ajoute les nouvelles à celles qui sont en ligne, sans toucher aux anciennes (quand `hf/` n'est pas là)

<travail> n'est jamais versionné. Il contient aussi `hf/` : les voix du 22/12/2026 que le directeur a gardées (« les voix sont bien, sont bonnes »), prises dans le
dépôt privé (voix/ranger.sh), et `alphabet2.mp3` (Rima Bitar, CC0).

LA RÈGLE, vérifiée ici à chaque fois (directeur) : une voix fabriquée ne dit jamais le Coran, sa traduction, une invocation, le nom d'Allah, ni une parole de la prière.
Une phrase qui en contient se lit, en silence ; pour l'arabe, seul un vrai récitateur parle.

Une prise à refaire : `python voix/kyutai.py <phrases.json> <travail>/prises-jeux 4`, effacer `choix/<phrase>.*`, puis `choisir`.

Voix : enregistrements libres (CC0) du dépôt kyutai/tts-voices, dossier unmute-prod-website (Khadija : developpeuse-3 ; Bilal : fabieng-enhanced-v2).
Modèle : Kyutai TTS 1.6B, par Kyutai, licence CC-BY 4.0.
"""
import json, os, re, subprocess, sys
import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__)); RACINE = os.path.abspath(f"{ICI}/../../.."); WEB = f"{RACINE}/web/supports/voix"; SR = 44100
INTERDIT = re.compile(r"all[aâ]h|tachahh|seigneur|louange|gloire|pardonne|demande pardon|akbar|mis[ée]ricorde|au nom d|\bamine?\b|âmîn|sal[aâ]m|la paix|bismi|b[ée]ni|subh|hamd|rabb|t[ée]moigne|proph[èe]te|[\u0600-\u06ff]", re.I)
SUPPORTS = {"ablutions": "ablutions", "priere": "priere", "lettres": "e1-l02"}
muette = lambda t: bool(INTERDIT.search(t))
lis = lambda f: json.load(open(f, encoding="utf-8"))
def ecris(f, v, **o): json.dump(v, open(f, "w", encoding="utf-8"), ensure_ascii=False, **o)
jetons = lambda t: re.sub(r" ([?!:;»…])", "\u00a0\\1", t).replace("« ", "«\u00a0").split(" ")


def pages():
    """Ce que chaque page dit, et ce qui a déjà sa voix : { (support, ton): { id: (qui, texte, mesure ou None) } }"""
    R = {}
    for s, dossier in SUPPORTS.items():
        h = open(f"{RACINE}/web/supports/{s}.html", encoding="utf-8").read(); i = h.index("window.__LECON=") + 15; D = json.loads(h[i:h.index(";\n", i)]); M = lis(f"{ICI}/../lecons/{dossier}/mesures.json")["tons"]
        avant = {x["id"]: x["texte"] for f in ("e1-l02", "ablutions", "priere", "commun") for L in lis(f"{ICI}/../lecons/{f}/repliques.json")["scenes"].values() for x in L}
        for ton, L in D["repliques"].items():
            P = M.get(ton, {}).get("piste", {}).get("repliques", {}); R[s, ton] = {k: (r["qui"], r["texte"], P.get(k) if avant.get(k) == r["texte"] else None) for k, r in L.items()}
    return R


def jeux(langue="fr"):
    """Les phrases des trois jeux de lettres, avec celui qui les dit (lib/features/livres_classe/histoire_points.dart et jeu_lettres.dart)."""
    P = lis(f"{ICI}/../../supports-classe/i18n/livresClasse.{langue}.json" if langue in ("es", "pt") else f"{RACINE}/assets/i18n/{langue}.i18n.json")["livresClasse"]; p, l = P["jeuPoints"], P["jeuLettres"]; E, A, D, T, V = p["enfant"], p["adolescent"], p["adulte"], l["tu"], l["vous"]; S = []
    def a(q, *t): S.extend((q, x) for x in t)
    a("b", E["voir"], p["atchoum"], E["remettre"], E["exactement"], E["autre"], E["finAucune"], E["finUne"], E["finDeux"], E["fin"] + " " + E["finTout"], E["finTout"]); a("k", *(E[x] for x in ("envoles", "pareilles", "perdues", "encore", "consigne", "bravo", "oeil", "place", "sansPoint")))
    for x in p["poser"].values(): a("k", x); a("b", x)
    a("k", *(A[x] for x in ("voir", "enlever", "remettre", "sansPoint", "autre", "finAucune", "finUne", "finDeux")), A["fin"] + " " + A["finTout"], A["consigne"]); a("b", A["pareilles"], A["perdues"], A["place"])
    a("b", *(D[x] for x in ("voir", "enlever", "sansPoint", "finAucune", "finUne", "finDeux")), D["fin"] + " " + D["finTout"]); a("k", *(D[x] for x in ("pareilles", "perdues", "place", "autre", "consigne")))
    a("k", l["reprise"]); a("b", l["ressemblent"])
    for X in (T, V): a("k", *(X[x] for x in ("ecouter", "laVoila", "mot", "formes", "phrase", "memoire"))); a("b", *(X[x] for x in ("pasElle", "proches", "suivante", "suivant")))
    fins = ("finTout", "finDeux", "finUne", "finAucune"); a("k", *(T[x] for x in fins)); a("b", *(V[x] for x in fins))
    a("b", l["etranger"])  # à la fin : les numéros des phrases déjà enregistrées ne bougent pas
    u = P["uneLettre"]; U, W = u["tu"], u["vous"]  # le jeu d'une lettre (jeu_une_lettre.dart), à la suite
    a("b", u["change"], u["sansSuite"]); a("k", u["combien"], u["ou"], *(u[x] for x in ("auDebut", "auMilieu", "aLaFin", "touteSeule", "estAttachee")), *u["lieux(map)"].values())
    for X in (U, W): a("k", *(X[x] for x in ("regarde", "estCe", "trouve", "trouveMilieu", "trouveAttachee", "voirTrait", "trace", "traceDEncore", "poserPoints", "dansLeMot"))); a("b", X["pasCa"]); a("k", X["fini"])
    for X in (T, V): a("k", *(X[x] for x in ("consigneLire", "consigneEcouter", "consigneMot", "consignePhrase")))  # redites à qui ne touche rien
    a("b", E["sansPoint"])
    a("k", *l["signes(map)"].values())  # le petit signe d'une lecon (jeu_lettres.dart)
    for X in (T, V): a("b", X["pasElleSansSon"])
    L = [{"id": f"j{i:03d}", "qui": q, "texte": t} for i, (q, t) in enumerate(dict.fromkeys(S))]
    for x in L:
        assert not muette(x["texte"]), x
        if langue == "fr" and x["texte"].startswith("Mets "): x["dit"] = "Met" + x["texte"][4:]  # écrite « Mets », la voix disait « mette »
    return L


def liste(W):
    U = {}
    for (s, ton), L in pages().items():
        for k, (q, t, m) in L.items():
            if not m and not muette(t): U[k] = {"id": k, "qui": q, "texte": t}
    ecris(f"{W}/neuves.json", list(U.values()), indent=1); J = jeux(); ecris(f"{W}/jeux.json", J, indent=1); print(len(U), "phrases des leçons,", len(J), "phrases des jeux")


CHAINE = "highpass=f=65,equalizer=f=180:t=q:w=1:g=1.5,equalizer=f=3200:t=q:w=1.4:g=1.2,equalizer=f=8500:t=q:w=1.2:g=1,acompressor=threshold=-20dB:ratio=1.8:attack=12:release=160:makeup=1,aresample=44100"
nu = lambda t: re.sub(r"[^a-zà-ÿœ ]", " ", t.lower().replace("’", " ").replace("'", " ")).split()


def distance(a, b):
    D = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        P, D = D, [i] + [0] * len(b)
        for j, y in enumerate(b, 1): D[j] = min(P[j] + 1, D[j - 1] + 1, P[j - 1] + (x != y))
    return D[-1]


def choisir(W):
    import soundfile as sf
    from faster_whisper import WhisperModel
    M = WhisperModel("small", device="cpu", compute_type="int8", cpu_threads=4); os.makedirs(f"{W}/choix", exist_ok=True); mauvaises = []
    for lot, dossier in (("neuves.json", "prises"), ("jeux.json", "prises-jeux")):
        for x in lis(f"{W}/{lot}"):
            if os.path.exists(f"{W}/choix/{x['id']}.json"): continue
            L = []
            for n in range(12):
                f = f"{W}/{dossier}/{x['id']}.{n}.wav"
                if not os.path.exists(f): continue
                y, sr = sf.read(f, dtype="float32"); h = sr // 100; e = np.sqrt(np.convolve(y ** 2, np.ones(h) / h, "same")); on = np.nonzero(e > max(0.012, e.max() * 0.05))[0]
                if not len(on): continue
                a, b = max(0, on[0] - int(0.06 * sr)), min(len(y), on[-1] + int(0.16 * sr)); z = np.zeros(sr // 3, "float32")
                import scipy.signal as ss
                seize = ss.resample_poly(np.concatenate([z, y[a:b], z]), 2, 3).astype("float32")
                S, _ = M.transcribe(seize, language="fr", beam_size=3, temperature=0, word_timestamps=True, condition_on_previous_text=False); S = list(S); dit = " ".join(q.text for q in S)
                c, d = "".join(nu(x["texte"])), "".join(nu(dit)); faute = distance(c, d) / max(1, len(c)); mots = [(w.start - 1 / 3, w.end - 1 / 3) for q in S for w in q.words]
                L.append((round(faute, 3), abs((b - a) / sr - 0.062 * len(x["texte"]) - 0.3), f, a, b, dit.strip(), mots))
                if L[-1][0] == 0: break
            if not L: print("SANS PRISE", x["id"]); continue
            faute, _, f, a, b, dit, mots = min(L, key=lambda q: (q[0], q[1])); ecris(f"{W}/choix/{x['id']}.json", {"prise": os.path.basename(f), "faute": faute, "dit": dit, "a": int(a), "b": int(b), "mots": [[float(u), float(v)] for u, v in mots], "texte": x["texte"], "qui": x["qui"]})
            y, sr = sf.read(f, dtype="float32"); brut = f"{W}/choix/{x['id']}.brut.wav"; sf.write(brut, y[a:b], sr); subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-i", brut, "-af", CHAINE, "-ac", "1", f"{W}/choix/{x['id']}.wav"], check=True); os.remove(brut)
            y, sr = sf.read(f"{W}/choix/{x['id']}.wav", dtype="float32"); p = sr // 50; e = np.array([np.mean(y[i:i + p] ** 2) for i in range(0, len(y) - p, p)]) + 1e-12; g = 10 ** ((-17 - 10 * np.log10(np.mean(e[e > e.max() * 0.02]))) / 20); y = y * g; s = 0.708; y = np.where(np.abs(y) > s, np.sign(y) * (s + (1 - s) * np.tanh((np.abs(y) - s) / (1 - s))), y); k = int(0.012 * sr); y[:k] *= np.linspace(0, 1, k); y[-k:] *= np.linspace(1, 0, k); sf.write(f"{W}/choix/{x['id']}.wav", y.astype("float32"), sr)
            if faute > 0.12: mauvaises.append(x["id"])
            print(f"{x['id']} {faute:.2f} {x['texte']!r}" + (f" -> {dit!r}" if faute > 0.05 else ""), flush=True)
    print("À REFAIRE :", " ".join(mauvaises) or "aucune")


def mesurer(W, i, texte):
    """La même mesure que les anciennes voix : l'instant de chaque mot, les lèvres et la force à 30 images par seconde."""
    import soundfile as sf
    y, sr = sf.read(f"{W}/choix/{i}.wav", dtype="float32"); d = len(y) / sr; J = jetons(texte); C = lis(f"{W}/choix/{i}.json"); mots = C["mots"]
    if len(mots) != len(J):  # le compte n'y est pas : chaque mot prend la part de ses lettres
        p = np.cumsum([0] + [len(x) + 1.5 for x in J]); a0, b0 = 0.06, d - 0.16; mots = [(a0 + (b0 - a0) * p[k] / p[-1], a0 + (b0 - a0) * p[k + 1] / p[-1]) for k in range(len(J))]
    m = [[round(max(0.0, float(a)), 3), round(min(d, float(b)), 3)] for a, b in mots]; n = int(d * 30) + 1; pas = sr // 30; f = np.array([np.sqrt(np.mean(y[k * pas:(k + 1) * pas] ** 2)) if k * pas < len(y) else 0 for k in range(n)]); f = np.clip(np.round(9 * (f / max(1e-6, np.percentile(f, 92))) ** 0.6), 0, 9).astype(int)
    SON = [("ou", "U"), ("oi", "O"), ("eau", "O"), ("au", "O"), ("ai", "E"), ("ei", "E"), ("on", "O"), ("an", "A"), ("en", "A"), ("a", "A"), ("à", "A"), ("â", "A"), ("o", "O"), ("ô", "O"), ("u", "U"), ("û", "U"), ("i", "I"), ("î", "I"), ("y", "I"), ("e", "E"), ("é", "E"), ("è", "E"), ("ê", "E"), ("m", "M"), ("b", "M"), ("p", "M"), ("f", "F"), ("v", "F")]; l = ["X"] * n
    for (a, b), mot in zip(m, J):
        S, k, bas = [], 0, mot.lower()
        while k < len(bas):
            for c, v in SON:
                if bas.startswith(c, k): S.append(v); k += len(c); break
            else: S += ["S"] if bas[k].isalpha() else []; k += 1
        for q in range(int(a * 30), min(n, int(b * 30) + 1)):
            if S and f[q] > 1: l[q] = S[min(len(S) - 1, int((q / 30 - a) / max(0.05, b - a) * len(S)))]
    return {"d": round(d, 3), "m": m, "l": "".join(l), "f": "".join(map(str, f))}


def m4a(y, sortie, debit):
    import soundfile as sf
    brut = sortie + ".wav"; sf.write(brut, y, SR, subtype="PCM_16"); subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-i", brut, "-ac", "1", "-ar", "32000" if debit == "40k" else "44100", "-c:a", "aac", "-b:a", debit, "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-movflags", "+faststart", "-f", "mp4", sortie], check=True); os.remove(brut); return os.path.getsize(sortie)


def ranger(W):
    import soundfile as sf
    os.makedirs(f"{WEB}/jeux", exist_ok=True); tout, phrases, silence = {}, [], []
    for (s, ton), L in pages().items():
        wav = f"{W}/hf/{s}-{ton}.wav"
        if not os.path.exists(wav): subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-i", f"{W}/hf/{s}-{ton}.mp4", "-ac", "1", "-ar", str(SR), wav], check=True)
        V, _ = sf.read(wav, dtype="float32"); dec = np.nonzero(np.abs(V[: int(0.3 * SR)]) > 0.3)[0]; dec = dec[0] / SR - 0.1 if len(dec) else 0.0
        # Le même repère que voix/rassembler.py : la page retrouve le clic et recale tout.
        tete = np.zeros(int(0.4 * SR), "float32"); k = int(0.1 * SR); tete[k:k + 24] = 0.9; suite, n, rep = [tete], len(tete), {}; vide = np.zeros(int(0.16 * SR), "float32")
        for i, (q, t, m) in L.items():
            if muette(t): silence.append([s, ton, i, t]); continue
            if m: a = int((m["a"] + dec) * SR); y = V[a:a + int(m["d"] * SR)]; M = {x: m[x] for x in ("d", "m", "l", "f")}
            elif os.path.exists(f"{W}/choix/{i}.wav"): y, _ = sf.read(f"{W}/choix/{i}.wav", dtype="float32"); M = mesurer(W, i, t)
            else: print("  sans voix :", s, ton, i, t); silence.append([s, ton, i, t]); continue
            assert not muette(t); rep[i] = {"a": round(n / SR, 3), **M}; suite += [y, vide]; n += len(y) + len(vide); phrases.append([f"{s}, {ton}", i, "Khadija" if q == "k" else "Bilal", t])
        poids = m4a(np.concatenate(suite), f"{WEB}/{s}-{ton}.m4a", "40k"); tout.setdefault(s, {})[ton] = {"piste": {"fichier": f"voix/{s}-{ton}.m4a", "repliques": rep}, "poids": poids}; print(f"{s}-{ton} : {len(rep)} phrases, {n / SR:.0f} s, {poids // 1024} Ko")
    ecris(f"{ICI}/../application/voix.json", tout, separators=(",", ":")); G, L, total = {}, {}, 0
    for f in os.listdir(f"{WEB}/jeux"): os.remove(f"{WEB}/jeux/{f}")
    for x in jeux():
        f = f"{W}/choix/{x['id']}.wav"
        if not os.path.exists(f): print("  sans voix :", x); continue
        y, _ = sf.read(f, dtype="float32"); nom = f"jeux/{x['qui']}-{x['id']}.m4a"; total += m4a(y, f"{WEB}/{nom}", "40k"); G[f"{x['qui']}|{x['texte']}"] = nom; phrases.append(["jeux des lettres", x["id"], "Khadija" if x["qui"] == "k" else "Bilal", x["texte"]])
    A = subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-i", f"{W}/alphabet2.mp3", "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout; A = np.frombuffer(A, "float32")
    for k, (l, (a, b)) in enumerate(lis(f"{ICI}/../lecons/noms-des-lettres.json")["lettres"].items(), 1):
        y = A[int((a - 0.02) * SR):int((b + 0.06) * SR)].copy(); y *= 0.6 / max(1e-3, np.abs(y).max()); h = int(0.02 * SR); y[:h] *= np.linspace(0, 1, h); y[-h:] *= np.linspace(1, 0, h); z = np.zeros(int(0.08 * SR), "float32"); nom = f"jeux/lettre-{k:02d}.m4a"; total += m4a(np.concatenate([z, y, z]), f"{WEB}/{nom}", "64k"); L[l] = nom
    print(f"jeux : {len(G)} phrases et {len(L)} lettres, {total // 1024} Ko")
    d = lambda M: "".join(f"  {json.dumps(k, ensure_ascii=False)}: '{v}',\n".replace("$", "\\$") for k, v in M.items())
    open(f"{RACINE}/lib/core/livres_classe/voix_du_jeu.g.dart", "w", encoding="utf-8").write(f"""// GENERE par outils/supports-vivants/voix/dites.py : ne pas modifier a la main.
// Voix de Bilal et de Khadija : Kyutai TTS 1.6B, par Kyutai (CC-BY 4.0), sur des
// enregistrements libres (CC0). Lettres : Rima Bitar, « The Arabic Alphabet »
// (archive.org, CC0).

/// Les phrases que Khadija (`k`) ou Bilal (`b`) dit dans les jeux, vers leur
/// fichier sous `web/supports/voix/`. Une phrase absente se lit.
const Map<String, String> phrasesDuJeu = <String, String>{{
{d(G)}}};

/// Le nom de chaque lettre, dit par une vraie voix humaine.
const Map<String, String> lettresDites = <String, String>{{
{d(L)}}};
""")
    with open(f"{RACINE}/docs/current/SUPPORTS-BIBLIOTHEQUE/PHRASES-DITES.md", "w", encoding="utf-8") as F:
        F.write("""# Ce que disent les voix de Bilal et de Khadija

Écrit par `outils/supports-vivants/voix/dites.py` : ne pas corriger à la main. **Une voix fabriquée ne dit jamais le Coran, sa traduction, une invocation, le nom d'Allah, ni une parole de la prière** : le programme refuse ces phrases, un essai de l'application les cherche encore. Elles sont à la fin de cette page : elles se lisent, en silence.

Voix : Kyutai TTS 1.6B, par Kyutai (https://kyutai.org), licence CC-BY 4.0, sur deux enregistrements libres (CC0) du dépôt https://huggingface.co/kyutai/tts-voices. Le nom des lettres : Rima Bitar, professeure d'arabe, « The Arabic Alphabet », https://archive.org/details/TheArabicAlphabet2 (CC0).
""")
        ici = None
        for o, i, q, t in phrases:
            if o != ici: F.write(f"\n## {o[0].upper() + o[1:]}\n\n"); ici = o
            F.write(f"- {q} : {t}\n")
        F.write("\n## Écrites, jamais dites par une voix fabriquée\n\n"); F.writelines(f"- {s}, {ton} : {t}\n" for s, ton, i, t in silence)
    print(len(phrases), "phrases dites,", len(silence), "phrases tues ;", sum(os.path.getsize(os.path.join(a, f)) for a, _, L2 in os.walk(WEB) for f in L2) // 1024, "Ko en tout")


def ajouter(W, neuf):
    """Ajoute les voix choisies à celles qui sont en ligne, sans toucher à une seule d'entre elles : ni les enregistrements d'origine ni le premier alphabet ne sont nécessaires. `neuf` : les leçons construites (application/construire.mjs)."""
    import soundfile as sf
    tout = lis(f"{ICI}/../application/voix.json"); ajoutees = []
    for s in SUPPORTS:
        h = open(f"{neuf}/web/supports/{s}.html", encoding="utf-8").read(); i = h.index("window.__LECON=") + 15; D = json.loads(h[i:h.index(";\n", i)])
        for ton, L in D["repliques"].items():
            X = tout[s][ton]; P = X["piste"]; f = f"{WEB}/{s}-{ton}.m4a"; N = {k: r for k, r in L.items() if k not in P["repliques"] and not r.get("ar") and not muette(r["texte"]) and os.path.exists(f"{W}/choix/{k}.wav") and lis(f"{W}/choix/{k}.json")["texte"] == r["texte"]}
            if not N: continue
            # La suite se colle au bout du fichier, image par image : ce qui est déjà dit ne change ni de son, ni de place.
            duree = lambda x: float(subprocess.run(["ffprobe", "-v", "error", "-select_streams", "a", "-show_entries", "packet=pts_time,duration_time", "-of", "csv=p=0", x], capture_output=True, text=True, check=True).stdout.strip().split("\n")[-1].split(",")[0])
            suite, n, vide, M = [np.zeros(int(0.2 * SR), "float32")], int(0.2 * SR), np.zeros(int(0.16 * SR), "float32"), {}
            for k, r in N.items(): y, _ = sf.read(f"{W}/choix/{k}.wav", dtype="float32"); M[k] = (n / SR, mesurer(W, k, r["texte"])); suite += [y, vide]; n += len(y) + len(vide); ajoutees.append([f"{s}, {ton}", k, r["qui"], r["texte"]])
            bout = f"{W}/{s}-{ton}-suite.m4a"; m4a(np.concatenate(suite), bout, "40k"); debut = duree(f) + 1024 / 32000; liste = f"{W}/colle.txt"; open(liste, "w").write(f"file '{f}'\nfile '{bout}'\n"); colle = f"{W}/{s}-{ton}.m4a"
            subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-f", "concat", "-safe", "0", "-i", liste, "-c", "copy", "-movflags", "+faststart", "-map_metadata", "-1", colle], check=True)
            son = lambda x: np.frombuffer(subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-i", x, "-ac", "1", "-ar", "16000", "-f", "f32le", "-"], capture_output=True, check=True).stdout, "float32")
            A, B, C = son(f), son(colle), son(bout); q = 16000 * 3; import scipy.signal as ss
            # Certains outils gardent, au début, une image de silence de l'encodeur (32 ms) : tout glisse d'autant, et les places aussi.
            glisse = int(np.argmax(ss.fftconvolve(B[q:q + 48000 + 1600], A[q:q + 48000][::-1], "valid"))); ecart = float(np.abs(A[3200:len(A) - 4000] - B[3200 + glisse:len(A) - 4000 + glisse]).max()); assert ecart < 0.02, (s, ton, "l'ancien son a bougé", ecart)
            # Où commence vraiment la suite : on la cherche dans le fichier collé.
            import scipy.signal as ss
            m = C[:16000 * 6]; z = max(0, int(debut * 16000) - 8000); q = B[z:z + len(m) + 16000]; debut = (z + int(np.argmax(ss.fftconvolve(q, m[::-1], "valid")))) / 16000
            for r in P["repliques"].values(): r["a"] = round(r["a"] + glisse / 16000, 3)
            for k, (a, x) in M.items(): P["repliques"][k] = {"a": round(debut + a, 3), **x}
            os.replace(colle, f); X["poids"] = os.path.getsize(f); print(f"{s}-{ton} : {len(N)} phrases de plus, {X['poids'] // 1024} Ko, écart de l'ancien {ecart:.4f}, suite à {debut:.3f} s")
    ecris(f"{ICI}/../application/voix.json", tout, separators=(",", ":")); g = f"{RACINE}/lib/core/livres_classe/voix_du_jeu.g.dart"; t = open(g, encoding="utf-8").read(); G = []
    for x in jeux():
        nom = f"jeux/{x['qui']}-{x['id']}.m4a"; f = f"{W}/choix/{x['id']}.wav"
        if os.path.exists(f"{WEB}/{nom}") or not os.path.exists(f): continue
        y, _ = sf.read(f, dtype="float32"); m4a(y, f"{WEB}/{nom}", "40k"); G.append((f"{x['qui']}|{x['texte']}", nom)); ajoutees.append(["jeux des lettres", x["id"], x["qui"], x["texte"]])
    k = t.index("};", t.index("phrasesDuJeu")); t = t[:k] + "".join(f"  {json.dumps(a, ensure_ascii=False)}: '{b}',\n" for a, b in G).replace("$", "\\$") + t[k:]; open(g, "w", encoding="utf-8").write(t)
    d = f"{RACINE}/docs/current/SUPPORTS-BIBLIOTHEQUE/PHRASES-DITES.md"; t = open(d, encoding="utf-8").read(); fin = "\n## Écrites, jamais dites"
    for o in dict.fromkeys(x[0] for x in ajoutees):
        titre = f"\n## {o[0].upper() + o[1:]}\n\n"; lignes = "".join(f"- {'Khadija' if q == 'k' else 'Bilal'} : {x}\n" for e, _, q, x in ajoutees if e == o); i = t.find(titre); j = t.index(fin) + 1 if i < 0 else t.index("\n## ", i + 5) + 0
        t = t[:j] + (titre.lstrip("\n") + lignes + "\n" if i < 0 else lignes) + t[j:]
    open(d, "w", encoding="utf-8").write(t); print(len(ajoutees), "phrases ajoutées ;", sum(os.path.getsize(os.path.join(a, f)) for a, _, L2 in os.walk(WEB) for f in L2) // 1024, "Ko en tout")


if __name__ == "__main__": {"liste": liste, "choisir": choisir, "ranger": ranger, "ajouter": ajouter}[sys.argv[1]](*map(os.path.abspath, sys.argv[2:]))
