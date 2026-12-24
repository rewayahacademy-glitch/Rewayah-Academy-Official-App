#!/usr/bin/env python3
"""La liste de relecture du directeur pour « Apprendre a lire » : l'arabe et son sens, chapitre par chapitre (pilote, 24/12/2026 : « pour chaque petit texte et chaque exemple nouveau, une liste a part pour
la relecture du directeur (arabe, sens en francais), courte et groupee par chapitre »).

    python3 -I a_relire.py <application> ../../docs/current/SUPPORTS-BIBLIOTHEQUE/A-RELIRE-APPRENDRE-A-LIRE-2026-12-24.md

Rien n'y est retape : l'arabe vient des lignes du livre, les titres des parties de l'application, les pages des fichiers que l'application sert. Le sens vient de `sens.json`, ecrit a la main.
Un mot, une phrase ou un texte nouveau sans son sens arrete le programme ; un sens qui ne sert plus, aussi. `deja` : les mots du Mushaf qui etaient deja dans l'ancien livre.
Un verset entier n'est jamais traduit ici : la liste dit seulement lequel, et ou.
Le directeur a deja valide les neuf noms arabes des regles (noms-des-regles.json). Un seul est ecrit avant que l'eleve sache le lire (progression.py, `TITRE_SEUL`) : la liste le dit, en une ligne.
"""
import glob, json, os, sys, unicodedata

ICI = os.path.dirname(os.path.abspath(__file__))
PARTIES = ("lettres", "voyelles", "lecture")
NOM = "لله", "ٱلرحمن"  # sans leurs signes


def lire(*chemin):
    return json.load(open(os.path.join(*chemin), encoding="utf8"))


def nu(m):
    return unicodedata.normalize("NFD", m)


def os_(m):
    return "".join(c for c in m if not unicodedata.combining(c))


def ou(u):
    c = u["code"]
    return {"L": "Leçon ", "R": "Révision "}[c[0]] + c[1:]


def ecrire(application, sortie):
    S = lire(ICI, "sens.json")
    sens, deja = {nu(a): f for a, f in S["sens"].items()}, {nu(m) for m in S["deja"]}
    servis, sans = set(), []
    versets = {(x["livre"], x["code"], x["ligne"]): x for x in lire(ICI, "livres", "morceaux.json")["morceaux"]}
    noms = lire(application, "assets", "i18n", "ar.i18n.json")["livresClasse"]["parties"], lire(application, "assets", "i18n", "fr.i18n.json")["livresClasse"]["parties"]

    def dire(arabe, u, i):
        if nu(arabe) not in sens:
            sans.append((u["code"], i, arabe))
            return "?"
        servis.add(nu(arabe))
        return sens[nu(arabe)]

    T = ["# « Apprendre à lire » : ce qui est nouveau, à relire", "",
         "24 décembre 2026. Page écrite pour le directeur. Voici tout ce que le nouveau livre ajoute, chapitre par chapitre, avec le sens en français.", "",
         "**Ce qu'il faut regarder.** L'arabe est-il juste et naturel ? Le sens est-il le bon ? Une phrase peut-elle être prise pour du Coran ?", "",
         "**Comment lire la liste.** Les mots du Coran sont copiés du Mushaf, au signe près ; ils sont montrés seuls, et leur sens est donné hors de leur verset. « (de…) » : le mot attend sa suite. "
         "Les phrases et les textes sont écrits par nous. Les pages sont celles du livre des enfants. Ce qui était déjà dans l'ancien livre n'est pas repris.", "",
         "## 1. Les quatre titres arabes", "",
         "Ils sont écrits en arabe, pas traduits. Ils attendent votre oreille.", "", "| Partie | En arabe | En français |", "| :---: | :---: | :--- |"]
    T += [f"| {n} | {noms[0][p]} | {noms[1][p]} |" for n, p in enumerate((*PARTIES, "sourates"), 1)]
    T += ["", "## 2. Chapitre par chapitre"]

    premier, entiers, nombre, phrases, textes, avec_le_nom = 0, [], 0, 0, 0, []
    seul = next(x for x in lire(ICI, "noms-des-regles.json")["noms"] if x["ici"][0][0] == "lettres")  # le seul nom de regle du premier chapitre
    for part in PARTIES:
        pages = lire(glob.glob(os.path.join(application, "web", "livres", f"classe-{part}-enfants-*.json"))[0])["versions"][""]["pages"]
        unites = sorted(lire(ICI, part + ".json")["unites"], key=lambda u: u["seance"])
        mots, nos, ecrits = [], [], []
        for rang, u in enumerate(unites, 1):
            page = lambda i: premier + next(n for n, p in enumerate(pages, 1) if p["l"][0] == rang and p["l"][1] <= i <= p["l"][2])
            if u["code"][0] == "C":
                mots, nos, ecrits, versets_ici = [], [], [], []
                T += ["", f"### Chapitre {u['code'][1:]} : {u['titre']} (page {page(1)})"]
                continue
            if u["code"][0] == "F":  # le chapitre finit : on l'ecrit
                if mots:
                    T += ["", "**Des mots du Coran**", "", "| Où | Arabe | Sens |", "| :--- | :---: | :--- |", *mots]
                if versets_ici:
                    T += ["", "**Des versets entiers, nouveaux dans le livre** : " + " ; ".join(versets_ici) + "."]
                if nos:
                    T += ["", "**Nos mots et nos phrases**", "", "| Où | Arabe | Sens |", "| :--- | :---: | :--- |", *nos]
                for e in ecrits:
                    T += ["", *e]
                continue
            if u["code"][0] in "OA":
                continue
            if [part, u["code"]] == seul["ici"][0][:2]:
                seul["page"] = page(seul["ici"][0][2])
            if u["code"][0] == "T":
                textes += 1
                titre = u["page"]["arabe"][1:].replace("_", " ")
                ecrits.append([f"**Texte à lire : {titre}, « {u['titre']} »** (page {page(1)})", "", "| Arabe | Sens |", "| :---: | :--- |",
                               *(f"| {l[1:].replace('_', ' ')} | {dire(l[1:].replace('_', ' '), u, i)} |" for i, l in enumerate(u["lignes"], 1))])
                continue
            v = []
            for i, l in enumerate(u["lignes"], 1):
                if any(n in os_(l) for n in NOM):
                    avec_le_nom.append((ou(u), i, page(i), (part, u["code"], i) in versets and versets[part, u["code"], i]["verset"]))
                if (part, u["code"], i) in versets:
                    ref = versets[part, u["code"], i]["verset"]
                    if ref in S["versets"]:
                        v.append((ref, i))
                    continue
                m, n = [], []
                for x in l.split():
                    if x[0] == "=" and nu(x[1:]) not in deja:
                        m.append(x[1:])
                    elif x[0] == "~":
                        n.append(x[1:].replace("_", " "))
                    elif x[0] not in "=~۝" and len(os_(x)) > 2 and nu(x) in sens:
                        n.append(x)  # nos mots ecrits avec les lettres du livre
                for liste, W in ((mots, m), (nos, n)):
                    if W:
                        f = list(dict.fromkeys(dire(w, u, i) for w in W))
                        liste.append(f"| {ou(u)}, ligne {i} | {' · '.join(W)} | {' · '.join(f)} |")
                nombre += len(m)
                phrases += len(n)
            if v:
                versets_ici.append(ou(u).lower() + ", " + ", ".join(f"ligne {i} ({r.replace(':', ' : ')})" for r, i in v))
                entiers += v
        premier += len(pages)
    if sans:
        sys.exit("SANS SENS : " + " | ".join(f"{c} ligne {i} : {m}" for c, i, m in sans))
    inutiles = set(sens) - servis
    if inutiles:
        sys.exit("SENS QUI NE SERVENT PLUS : " + " | ".join(sorted(inutiles)))

    T += ["", "## 3. À regarder de près", "",
          "**Les lignes où paraît le Nom d'Allah.** Il ne paraît pas avant la leçon 43, qui apprend à le lire. Rien n'est ajouté par nous : ce sont ces mots ou ces versets, copiés du Mushaf.", "",
          *(f"- {a}, ligne {i} (page {p}) : " + (f"verset {r.replace(':', ' : ')}, entier." if r else "le Nom, seul ou avec une petite lettre devant.") for a, i, p, r in avec_le_nom), "",
          f"**Un nom de règle, avant que l'élève sache le lire.** Leçon {seul['ici'][0][1][1:]}, au-dessus de la ligne {seul['ici'][0][2]} (page {seul['page']}) : {seul['nom']}, « {seul['francais']} ». Ce nom porte trois signes "
          "que l'élève n'a pas encore appris ; c'est un titre pour l'enseignant, pas une lecture. Les huit autres noms arabes des règles viennent quand l'élève sait les lire (leçons 37, 38, 39, 41 et 43). "
          "Tous les neuf sont ceux que vous avez validés le 23 décembre, sans un signe changé.", "",
          *S["regarder"], "", "## 4. Laissé hors du livre", "", *S["dehors"], ""]
    open(sortie, "w", encoding="utf8").write("\n".join(T))
    print(f"PASS : {nombre} mots du Coran, {phrases} mots et phrases à nous, {textes} textes, {len(entiers)} versets entiers nouveaux ; {len(avec_le_nom)} lignes où paraît le Nom")


if __name__ == "__main__":
    ecrire(sys.argv[1], sys.argv[2])
