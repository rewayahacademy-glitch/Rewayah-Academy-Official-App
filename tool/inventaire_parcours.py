#!/usr/bin/env python3
"""H19 (18/12/2026) : inventaire mecanique des gestes qui changent d'ecran ou de surface.

Directeur, 18/12/2026 : « Surtout les interactions entre les entites, les ecrans,
ecran et ecran, bouton et ecran, ecran, bouton. Aller-retour, le fait de changer
d'espace […] Je t'avais dit de ratisser large. »

Grille de lecture : `docs/current/PARCOURS-ENSEIGNANT/CONTRAT-NAVIGATION.md` (empiler
ou remplacer, le retour, apres une action) et `docs/current/CONTRAT-COMPORTEMENT-2026-12-13.md`.
Cet outil ne juge pas : il releve. Le diagnostic se fait a la main, dans les rapports
`docs/current/HARMONISATION-2026-12-17/H19-PARCOURS-*.md`.

Lancer depuis la racine du depot :

    python3 tool/inventaire_parcours.py                  # tableau Markdown complet
    python3 tool/inventaire_parcours.py --resume         # totaux par role et par sorte
    python3 tool/inventaire_parcours.py --role tuteur    # un role (tuteur, eleve, enseignant,
                                                         # direction, comptable, controleur,
                                                         # candidat, public, commun, inconnu)
    python3 tool/inventaire_parcours.py --fichier lib/features/accueil_famille
    python3 tool/inventaire_parcours.py --routes         # la table route -> role -> ecran
    python3 tool/inventaire_parcours.py --json           # sortie brute

Ce que l'outil releve, fichier par fichier de `lib/features/` et `lib/core/`
(hors `*.g.dart`, `*.freezed.dart`, `lib/i18n/`) :

- chaque appel de navigation, classe dans une « sorte » :
  `go` (remplace la pile de la branche : CONTRAT-NAVIGATION §5 « remplacer »),
  `push` (empile), `pushReplacement` / `replace` (remplace la page du dessus),
  `pop` (retire), `retourBureau` (le retour commun, `lib/core/router/retour_bureau.dart`),
  `Navigator.*`, `feuille` (`AppBottomSheet.*`, `showModalBottomSheet`, `Feuille*.ouvrir`),
  `boite` (`showDialog`, `showGeneralDialog`), `externe` (`launchUrl*`, `ouvrirDansUnOnglet`) ;
- la cible : l'argument, et, quand il nomme une constante ou une fonction de `Routes`
  (ou `RoutesGestionEleves`, `RoutesNosEnseignants`), le chemin resolu (`/tuteur/foyer/:eleveId`) ;
- le geste qui le declenche : le gestionnaire le plus proche au-dessus (`onPressed:`, `onTap:`,
  `onRetour:`…) et le libelle i18n le plus proche de ce gestionnaire, traduit en francais
  depuis `assets/i18n/fr.i18n.json` ; a defaut, la fonction englobante ;
- le role qui atteint le fichier : par la route qui construit une classe du fichier
  (`lib/core/router/app_router.dart` et les fichiers `routes_*.dart`), lue par sa coquille
  (`_CoquilleNavigation(role: AppRole.x)`, `_CoquilleAdmin`) ou par le prefixe de son chemin ;
  sinon, herite des fichiers de `lib/features/` qui l'importent (marque « par import »).

Limites connues (heuristiques, a relire a la main pour un diagnostic) :
- un chemin construit a l'execution (variable, parametre) reste tel quel dans « cible » ;
- un geste dont le libelle vient d'un parametre du widget n'a pas de libelle ;
- le role « par import » d'un composant commun peut etre trop large.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
from collections import defaultdict
from dataclasses import asdict, dataclass, field

RACINES = (os.path.join("lib", "features"), os.path.join("lib", "core"))
ROUTEUR = os.path.join("lib", "core", "router", "app_router.dart")
FICHIER_ROUTES = os.path.join("lib", "core", "router", "routes.dart")
I18N_FR = os.path.join("assets", "i18n", "fr.i18n.json")

ORDRE_ROLES = [
    "tuteur",
    "eleve",
    "enseignant",
    "direction",
    "comptable",
    "controleur",
    "candidat",
    "commun",
    "public",
    "demo",
    "inconnu",
]

ROLE_DE_APPROLE = {
    "student": "eleve",
    "guardian": "tuteur",
    "teacher": "enseignant",
    "controller": "controleur",
    "accountant": "comptable",
    "admin": "direction",
    "associe": "direction",
}

# Prefixe de chemin -> role, du plus long au plus court.
PREFIXES = [
    ("/admin", "direction"),
    ("/enseignant", "enseignant"),
    ("/comptable", "comptable"),
    ("/controleur", "controleur"),
    ("/tuteur", "tuteur"),
    ("/eleve", "eleve"),
    ("/attente", "candidat"),
    ("/inscription", "candidat"),
    ("/compte", "commun"),
    ("/recherche", "commun"),
    ("/salle", "commun"),
    ("/tc", "commun"),
    ("/ville", "commun"),
    ("/invitation-foyer", "commun"),
    ("/demo", "demo"),
    ("/_galerie", "demo"),
    ("/connexion", "public"),
    ("/commencer", "public"),
    ("/bienvenue", "public"),
    ("/juridique", "public"),
    ("/avis", "public"),
    ("/installer", "public"),
    ("/lire", "public"),
    ("/agent", "public"),
    ("/acces-refuse", "commun"),
    ("/hors-ligne", "commun"),
]


def role_du_chemin(chemin: str | None) -> str | None:
    if not chemin or not chemin.startswith("/"):
        return None
    for prefixe, role in PREFIXES:
        if chemin == prefixe or chemin.startswith(prefixe + "/") or chemin.startswith(prefixe + "?"):
            return role
    if chemin == "/":
        return "commun"
    return None


# --------------------------------------------------------------------------
# Lecture du code
# --------------------------------------------------------------------------


def lire(chemin: str) -> str:
    with open(chemin, encoding="utf-8") as f:
        return f.read()


def sans_commentaires(source: str) -> str:
    """Remplace commentaires et chaines par des blancs de meme longueur pour les
    calculs de profondeur, en gardant les fins de ligne (les numeros de ligne
    restent justes)."""
    sortie = []
    i, n = 0, len(source)
    while i < n:
        c = source[i]
        if source.startswith("//", i):
            j = source.find("\n", i)
            j = n if j == -1 else j
            sortie.append(" " * (j - i))
            i = j
        elif source.startswith("/*", i):
            j = source.find("*/", i + 2)
            j = n if j == -1 else j + 2
            sortie.append(re.sub(r"[^\n]", " ", source[i:j]))
            i = j
        elif c in "'\"":
            triple = source[i : i + 3] in ("'''", '"""')
            fin = source[i : i + 3] if triple else c
            j = i + len(fin)
            while j < n:
                if source[j] == "\\":
                    j += 2
                    continue
                if source.startswith(fin, j):
                    j += len(fin)
                    break
                if not triple and source[j] == "\n":
                    break
                j += 1
            # Les chaines gardent leurs delimiteurs ; leur contenu devient neutre.
            sortie.append(c + re.sub(r"[^\n]", "_", source[i + 1 : j - 1]) + c if j - i >= 2 else source[i:j])
            i = j
        else:
            sortie.append(c)
            i += 1
    return "".join(sortie)


def fin_parenthese(neutre: str, ouverture: int) -> int:
    """Index juste apres la parenthese fermante qui correspond a `ouverture`."""
    profondeur = 0
    for k in range(ouverture, len(neutre)):
        ch = neutre[k]
        if ch in "([{":
            profondeur += 1
        elif ch in ")]}":
            profondeur -= 1
            if profondeur == 0:
                return k + 1
    return len(neutre)


def numero_ligne(source: str, index: int) -> int:
    return source.count("\n", 0, index) + 1


# --------------------------------------------------------------------------
# Les chemins nommes (Routes, RoutesGestionEleves, RoutesNosEnseignants)
# --------------------------------------------------------------------------

CONST = re.compile(r"static\s+const\s+String\s+(\w+)\s*=\s*([^;]+);", re.S)
FONCTION = re.compile(r"static\s+String\s+(?:get\s+)?(\w+)\s*(?:\(([^)]*)\))?\s*=>\s*([^;]+);", re.S)


def lire_chemins_nommes() -> dict[str, str]:
    """Nom qualifie (`Routes.tuteurFoyer`) -> chemin, parametres en `:nom`."""
    fichiers = {
        "Routes": FICHIER_ROUTES,
        "RoutesGestionEleves": os.path.join("lib", "core", "router", "routes_gestion_eleves.dart"),
    }
    for racine, _, noms in os.walk(os.path.join("lib", "features")):
        for nom in noms:
            if nom.endswith(".dart"):
                chemin = os.path.join(racine, nom)
                m = re.search(r"abstract\s+final\s+class\s+((?:Routes|Chemins)\w+)", lire(chemin))
                if m:
                    fichiers[m.group(1)] = chemin
    bruts: dict[str, str] = {}
    for classe, chemin in fichiers.items():
        if not os.path.exists(chemin):
            continue
        source = lire(chemin)
        for m in CONST.finditer(source):
            bruts[f"{classe}.{m.group(1)}"] = m.group(2).strip()
            bruts.setdefault(m.group(1) + "@" + classe, m.group(2).strip())
        for m in FONCTION.finditer(source):
            bruts[f"{classe}.{m.group(1)}"] = m.group(3).strip()
            bruts.setdefault(m.group(1) + "@" + classe, m.group(3).strip())

    resolus: dict[str, str] = {}

    def resoudre(cle: str, pile: tuple[str, ...] = ()) -> str:
        if cle in resolus:
            return resolus[cle]
        if cle in pile or cle not in bruts:
            return "?"
        classe = cle.split(".")[0]
        expr = bruts[cle]
        valeur = evaluer(expr, classe, lambda c: resoudre(c, pile + (cle,)))
        resolus[cle] = valeur
        return valeur

    for cle in list(bruts):
        if "@" not in cle:
            resoudre(cle)
    return resolus


def evaluer(expr: str, classe: str, resoudre) -> str:
    """Evalue grossierement une expression Dart qui donne un chemin."""
    expr = expr.strip()
    m = re.match(r"Uri\s*\(\s*path\s*:\s*([^,)]+)", expr)
    if m:
        return evaluer(m.group(1), classe, resoudre)
    m = re.match(r"\(?\s*<String>\s*\[\s*([^,\]]+)", expr)
    if m:
        return evaluer(m.group(1), classe, resoudre)
    m = re.match(r"(\w+)\.(\w+)$", expr)
    if m and m.group(1)[0].isupper():
        return resoudre(f"{m.group(1)}.{m.group(2)}")
    m = re.match(r"^(\w+)$", expr)
    if m:
        return resoudre(f"{classe}.{m.group(1)}")
    m = re.match(r"^(['\"])(.*)\1", expr, re.S)
    if m:
        texte = m.group(2)

        def remplacer(mm: re.Match) -> str:
            nom = mm.group(1) or mm.group(2)
            if "." in nom:
                return resoudre(nom) if nom.split(".")[0][0].isupper() else ":" + nom.split(".")[-1]
            valeur = resoudre(f"{classe}.{nom}")
            return valeur if valeur != "?" else ":" + nom

        texte = re.sub(r"\$\{([\w.]+)[^}]*\}|\$(\w+)", remplacer, texte)
        return texte
    return "?"


# --------------------------------------------------------------------------
# Les routes : chemin, role, classes construites
# --------------------------------------------------------------------------

DEBUT_ROUTE = re.compile(r"\b(GoRouteSure|GoRoute|StatefulShellRoute\.indexedStack|ShellRoute)\s*\(")
APPEL_AIDE = re.compile(r"\.\.\.\s*(routes\w+)\s*\(")
CLASSE_UTILISEE = re.compile(r"(?:\b\w+\.)?(?<!\w)(_?[A-Z]\w+)\s*(?:<[^<>()]*>)?\s*(?:\.\w+)?\s*\(")
NON_ECRANS = {
    "GoRouteSure", "GoRoute", "StatefulShellRoute", "ShellRoute", "StatefulShellBranch",
    "Uri", "BuildContext", "GoRouterState", "String", "Map", "List", "Set", "PageDifferee",
    "SelectionSiVisible", "Future", "DateTime", "Duration", "MaterialPage", "NoTransitionPage",
    "CustomTransitionPage", "GlobalKey", "Builder", "Consumer", "Text",
    "Routes", "RoutesGestionEleves", "RoutesNosEnseignants", "CheminsTcA",
}


@dataclass
class Route:
    chemin: str
    role: str
    fichier: str
    ligne: int
    classes: list[str] = field(default_factory=list)
    fichiers_classes: list[str] = field(default_factory=list)
    ligne_fin: int = 0


def lire_routes(
    chemins_nommes: dict[str, str],
    homonymes: dict[str, list[str]],
    imports: dict[str, set[str]],
) -> list[Route]:
    def fichier_de(nom: str, depuis: str) -> str | None:
        """Le fichier qui definit la classe `nom` vue depuis `depuis` (homonymes : celui importe)."""
        candidats = homonymes.get(nom, [])
        if not candidats:
            return None
        if len(candidats) == 1:
            return candidats[0]
        if depuis in candidats:
            return depuis
        importes = imports.get(depuis, set())
        for c in candidats:
            if c in importes:
                return c
        return candidats[0]

    def classes_du_bloc(bloc: str, fichier: str, source_neutre: str, profondeur: int = 0) -> list[tuple[str, str]]:
        sortie: list[tuple[str, str]] = []
        for mc in CLASSE_UTILISEE.finditer(bloc):
            nom = mc.group(1)
            if nom in NON_ECRANS:
                continue
            f = fichier_de(nom, fichier)
            if f is None:
                continue
            if (nom, f) not in sortie:
                sortie.append((nom, f))
            # Une classe privee du fichier des routes (`_CompteSelonMode`) : on lit son corps.
            if nom.startswith("_") and f == fichier and profondeur < 2:
                md = re.search(rf"^class\s+{re.escape(nom)}\b[^{{]*\{{", source_neutre, re.M)
                if md:
                    corps = source_neutre[md.end() - 1 : fin_parenthese(source_neutre, md.end() - 1)]
                    for x in classes_du_bloc(corps, fichier, source_neutre, profondeur + 1):
                        if x not in sortie:
                            sortie.append(x)
        return sortie

    # Les aides (`List<GoRoute> routesX(...)`) : fichier et etendue de la fonction seule
    # (un fichier peut en porter deux, pour deux coquilles differentes).
    aides: dict[str, tuple[str, int, int]] = {}
    for racine in RACINES:
        for dossier, _, noms in os.walk(racine):
            for nom in noms:
                if nom.endswith(".dart"):
                    chemin = os.path.join(dossier, nom)
                    source = lire(chemin)
                    for m in re.finditer(r"^List<(?:RouteBase|GoRoute)>\s+(routes\w+)\s*\(", source, re.M):
                        suivante = re.search(r"^(?:[A-Za-z_@])", source[m.end():], re.M)
                        fin = m.end() + suivante.start() if suivante else len(source)
                        aides[m.group(1)] = (chemin, m.start(), fin)

    routes: list[Route] = []
    deja: set[tuple[str, str]] = set()

    def arguments_de(neutre_appel: str, source_appel: str, position: int) -> dict[str, str]:
        """Les arguments nommes d'un appel d'aide, resolus en chemins quand ils en nomment un."""
        ouverture = neutre_appel.find("(", position)
        fin_appel = fin_parenthese(neutre_appel, ouverture)
        texte = source_appel[ouverture + 1 : fin_appel - 1]
        sortie = {}
        for ma in re.finditer(r"(\w+)\s*:\s*([\w.]+)", texte):
            valeur = evaluer(ma.group(2), "Routes", lambda c: chemins_nommes.get(c, "?"))
            if valeur != "?":
                sortie[ma.group(1)] = valeur
        return sortie

    def parcourir(
        fichier: str,
        base: str,
        role_force: str | None,
        debut: int = 0,
        fin: int | None = None,
        parametres: dict[str, str] | None = None,
    ):
        parametres = parametres or {}
        source = lire(fichier)
        neutre = sans_commentaires(source)
        fin = len(neutre) if fin is None else fin
        # Les routes du fichier, avec leur etendue.
        etendues = []
        for m in DEBUT_ROUTE.finditer(neutre, debut, fin):
            ouv = m.end() - 1
            etendues.append((m.start(), fin_parenthese(neutre, ouv), m.group(1)))
        # Le chemin de chaque route, compose avec celui de sa route parente.
        infos = []
        for (d, f, sorte) in etendues:
            parents = [i for i, (d2, f2, _) in enumerate(etendues) if d2 < d and f <= f2]
            parent = max(parents, key=lambda i: etendues[i][0]) if parents else None
            role = role_force
            if sorte.startswith("StatefulShellRoute") or sorte == "ShellRoute":
                tete = neutre[d : min(f, d + 600)]
                mr = re.search(r"role\s*:\s*AppRole\.(\w+)", tete)
                if mr:
                    role = ROLE_DE_APPROLE.get(mr.group(1), role)
                elif "_CoquilleAdmin" in tete:
                    role = "direction"
                infos.append({"d": d, "f": f, "chemin": None, "role": role, "parent": parent, "route": False})
                continue
            mp = re.search(r"\bpath\s*:\s*", neutre[d:f])
            chemin = "?"
            if mp:
                i0 = d + mp.end()
                # L'expression du chemin, lue dans la source (les chaines y sont).
                j = i0
                prof = 0
                while j < f:
                    ch = neutre[j]
                    if ch in "([{":
                        prof += 1
                    elif ch in ")]}":
                        if prof == 0:
                            break
                        prof -= 1
                    elif ch == "," and prof == 0:
                        break
                    j += 1
                expression = source[i0:j].strip()
                chemin = parametres.get(expression) or evaluer(
                    expression, "Routes", lambda c: chemins_nommes.get(c, "?")
                )
            infos.append({"d": d, "f": f, "chemin": chemin, "role": role, "parent": parent, "route": True})

        def chemin_complet(i: int) -> str:
            info = infos[i]
            c = info["chemin"]
            p = info["parent"]
            while p is not None and not infos[p]["route"]:
                p = infos[p]["parent"]
            parent = chemin_complet(p) if p is not None else base
            if c is None:
                return parent
            if c.startswith("/") or c == "?":
                return c if c != "?" else (parent + "/?" if parent else "?")
            return (parent.rstrip("/") + "/" + c) if parent else c

        def role_de(i: int) -> str:
            info = infos[i]
            if info["role"]:
                return info["role"]
            p = info["parent"]
            while p is not None:
                if infos[p]["role"]:
                    return infos[p]["role"]
                p = infos[p]["parent"]
            return role_du_chemin(chemin_complet(i)) or role_force

        # Chaque classe construite est rangee dans la route la plus profonde qui la contient.
        for i, info in enumerate(infos):
            if not info["route"]:
                continue
            enfants = [k for k, autre in enumerate(infos) if autre["parent"] == i or (
                autre["d"] > info["d"] and autre["f"] <= info["f"] and k != i)]
            texte = list(neutre[info["d"] : info["f"]])
            for k in enfants:
                a, b = infos[k]["d"] - info["d"], infos[k]["f"] - info["d"]
                for x in range(max(a, 0), min(b, len(texte))):
                    if texte[x] != "\n":
                        texte[x] = " "
            bloc = "".join(texte)
            trouvees = classes_du_bloc(bloc, fichier, neutre)
            chemin = chemin_complet(i)
            role = role_de(i) or "inconnu"
            r = Route(
                chemin,
                role,
                fichier,
                numero_ligne(source, info["d"]),
                [n for n, _ in trouvees],
                [f for _, f in trouvees],
                numero_ligne(source, info["f"]),
            )
            cle = (chemin, fichier + str(r.ligne))
            if cle not in deja:
                deja.add(cle)
                routes.append(r)
            # Les aides appelees dans cette route (`...routesX(...)`) heritent de son role.
            for ma in APPEL_AIDE.finditer(bloc):
                aide = aides.get(ma.group(1))
                if aide and (ma.group(1), role) not in deja:
                    deja.add((ma.group(1), role))
                    debut_appel = info["d"] + ma.start()
                    parcourir(
                        aide[0], chemin, role if role != "inconnu" else None, aide[1], aide[2],
                        arguments_de(neutre, source, debut_appel),
                    )
        # Les aides appelees hors de toute route (au niveau de la liste racine ou d'une coquille).
        for ma in APPEL_AIDE.finditer(neutre, debut, fin):
            dans_route = [i for i, info in enumerate(infos) if info["route"] and info["d"] < ma.start() < info["f"]]
            if dans_route:
                continue
            coquilles = [i for i, info in enumerate(infos) if not info["route"] and info["d"] < ma.start() < info["f"]]
            role = role_force
            if coquilles:
                role = role_de(max(coquilles, key=lambda i: infos[i]["d"]))
            aide = aides.get(ma.group(1))
            if aide and (ma.group(1), role or "") not in deja:
                deja.add((ma.group(1), role or ""))
                parcourir(aide[0], base, role, aide[1], aide[2], arguments_de(neutre, source, ma.start()))

    parcourir(ROUTEUR, "", None)
    return routes


# --------------------------------------------------------------------------
# Fichiers, classes, imports
# --------------------------------------------------------------------------


def fichiers_dart() -> list[str]:
    sortie = []
    for racine in RACINES:
        for dossier, _, noms in os.walk(racine):
            for nom in sorted(noms):
                if not nom.endswith(".dart") or nom.endswith((".g.dart", ".freezed.dart")):
                    continue
                sortie.append(os.path.join(dossier, nom))
    return sorted(sortie)


def lire_classes(fichiers: list[str]) -> dict[str, list[str]]:
    definitions: dict[str, list[str]] = defaultdict(list)
    for chemin in fichiers:
        for m in re.finditer(r"^(?:abstract\s+|final\s+|sealed\s+|base\s+)*class\s+(\w+)", lire(chemin), re.M):
            if chemin not in definitions[m.group(1)]:
                definitions[m.group(1)].append(chemin)
    return definitions


def lire_imports(fichiers: list[str]) -> dict[str, set[str]]:
    """fichier -> fichiers de lib/ qu'il importe (relatifs ou package:)."""
    paquet = "rewayah"
    pubspec = "pubspec.yaml"
    if os.path.exists(pubspec):
        m = re.search(r"^name:\s*(\S+)", lire(pubspec), re.M)
        if m:
            paquet = m.group(1)
    imports: dict[str, set[str]] = defaultdict(set)
    for chemin in fichiers:
        for m in re.finditer(r"^(?:import|export)\s+'([^']+)'", lire(chemin), re.M):
            cible = m.group(1)
            if cible.startswith("package:"):
                if not cible.startswith(f"package:{paquet}/"):
                    continue
                vrai = os.path.normpath(os.path.join("lib", cible[len(f"package:{paquet}/") :]))
            elif cible.startswith("dart:"):
                continue
            else:
                vrai = os.path.normpath(os.path.join(os.path.dirname(chemin), cible))
            imports[chemin].add(vrai)
    return imports


# --------------------------------------------------------------------------
# Les appels de navigation
# --------------------------------------------------------------------------

APPELS = [
    ("retourBureau", re.compile(r"\bretourBureau\s*\(")),
    ("go", re.compile(r"(?:\bcontext|\bcontexte|\bctx|\bc|\brouteur|\brouter|\bnavigation|GoRouter\.of\([^)]*\)|GoRouter\.maybeOf\([^)]*\)!?|\b_routeur|\bgoRouter)\s*\??\.\s*go(?:Named)?\s*\(")),
    ("push", re.compile(r"(?:\bcontext|\bcontexte|\bctx|\bc|\brouteur|\brouter|GoRouter\.of\([^)]*\)|GoRouter\.maybeOf\([^)]*\)!?|\b_routeur|\bgoRouter)\s*\??\.\s*push(?:Named)?\s*(?:<[^>]*>)?\s*\(")),
    ("pushReplacement", re.compile(r"\.\s*pushReplacement(?:Named)?\s*(?:<[^>]*>)?\s*\(")),
    ("replace", re.compile(r"(?:\bcontext|\bcontexte|\bctx|\brouteur|\brouter|GoRouter\.of\([^)]*\))\s*\.\s*replace(?:Named)?\s*(?:<[^>]*>)?\s*\(")),
    ("pop", re.compile(r"(?:\bcontext|\bcontexte|\bctx|\bc|\brouteur|\brouter|GoRouter\.of\([^)]*\)|\b_routeur)\s*\??\.\s*pop\s*(?:<[^>]*>)?\s*\(")),
    ("Navigator", re.compile(r"\bNavigator\s*\.\s*(?:of\s*\([^)]*\)\s*\.\s*|maybeOf\s*\([^)]*\)\s*\??\.\s*)?(push\w*|pop\w*|maybePop|canPop)\s*(?:<[^>]*>)?\s*\(")),
    ("feuille", re.compile(r"\b(?:AppBottomSheet\s*\.\s*ouvrir\w*|showModalBottomSheet|showBottomSheet|Feuille\w+\s*\.\s*ouvrir\w*|\w+Feuille\s*\.\s*ouvrir\w*|EspaceTravailAdaptatif\s*\.\s*ouvrir\w*)\s*(?:<[^>]*>)?\s*\(")),
    ("boite", re.compile(r"\b(?:showDialog|showGeneralDialog|showAdaptiveDialog|showCupertinoDialog|showMenu|showSearch|showDatePicker|showTimePicker)\s*(?:<[^>]*>)?\s*\(")),
    ("externe", re.compile(r"\b(?:launchUrl|launchUrlString|ouvrirDansUnOnglet|ouvrirLienExterne)\s*\(")),
]

GESTIONNAIRE = re.compile(r"\b(on[A-Z]\w*)\s*:")
CLE_I18N = re.compile(r"\b(?:context\.)?t\.((?:[a-zA-Z_]\w*\.)*[a-zA-Z_]\w*)")
FONCTION_ENGLOBANTE = re.compile(
    r"^\s*(?:static\s+)?(?:Future<[^>]*>|void|Widget|bool|String|[A-Z]\w*(?:<[^>]*>)?)\??\s+(_?[a-z]\w*)\s*\(",
    re.M,
)
CLASSE_ENGLOBANTE = re.compile(r"^(?:abstract\s+|final\s+|sealed\s+)*class\s+(\w+)", re.M)


@dataclass
class Appel:
    fichier: str
    ligne: int
    sorte: str
    cible: str
    chemin: str
    gestionnaire: str
    libelle: str
    fonction: str
    classe: str
    roles: list[str]
    attribution: str


def charger_i18n() -> dict:
    if not os.path.exists(I18N_FR):
        return {}
    with open(I18N_FR, encoding="utf-8") as f:
        return json.load(f)


def traduire(i18n: dict, cle: str) -> str | None:
    noeud = i18n
    for morceau in cle.split("."):
        if isinstance(noeud, dict) and morceau in noeud:
            noeud = noeud[morceau]
        elif isinstance(noeud, dict) and f"{morceau}(rich)" in noeud:
            noeud = noeud[f"{morceau}(rich)"]
        else:
            return None
    if isinstance(noeud, str):
        return noeud
    if isinstance(noeud, dict):
        for v in noeud.values():
            if isinstance(v, str):
                return v
    return None


def resoudre_cible(argument: str, chemins_nommes: dict[str, str]) -> str:
    m = re.search(r"\b(Routes\w*)\.(\w+)", argument)
    if m:
        return chemins_nommes.get(f"{m.group(1)}.{m.group(2)}", "")
    m = re.match(r"\s*(['\"])(/[^'\"]*)\1", argument)
    if m:
        return m.group(2)
    return ""


def releve_appels(
    fichiers: list[str],
    chemins_nommes: dict[str, str],
    roles_fichier: dict[str, tuple[list[str], str]],
    i18n: dict,
    routes: list[Route],
) -> list[Appel]:
    etendues_par_fichier: dict[str, list[Route]] = defaultdict(list)
    for r in routes:
        etendues_par_fichier[r.fichier].append(r)
    appels: list[Appel] = []
    for chemin in fichiers:
        source = lire(chemin)
        neutre = sans_commentaires(source)
        lignes_source = source.split("\n")
        vus: set[int] = set()
        for sorte, motif in APPELS:
            for m in motif.finditer(neutre):
                if m.start() in vus:
                    continue
                # Ne pas compter deux fois un appel (pushReplacement contient push).
                if any(abs(m.start() - v) < 3 for v in vus):
                    continue
                vus.add(m.start())
                ouverture = m.end() - 1
                fin = fin_parenthese(neutre, ouverture)
                argument = " ".join(source[ouverture + 1 : fin - 1].split())
                if sorte == "Navigator":
                    if m.group(1) == "canPop":
                        continue
                    sorte_effective = f"Navigator.{m.group(1)}"
                else:
                    sorte_effective = sorte
                ligne = numero_ligne(source, m.start())
                # Le gestionnaire le plus proche au-dessus (25 lignes au plus).
                debut_fenetre = max(0, ligne - 26)
                gestionnaire, ligne_g = "", None
                for k in range(ligne - 1, debut_fenetre - 1, -1):
                    mg = list(GESTIONNAIRE.finditer(lignes_source[k]))
                    if mg:
                        gestionnaire, ligne_g = mg[-1].group(1), k
                        break
                # Le libelle i18n le plus proche du gestionnaire (sinon de l'appel).
                centre = ligne_g if ligne_g is not None else ligne - 1
                libelle = ""
                meilleur = None
                for k in range(max(0, centre - 12), min(len(lignes_source), centre + 6)):
                    for mk in CLE_I18N.finditer(lignes_source[k]):
                        texte = traduire(i18n, mk.group(1))
                        if texte is None:
                            continue
                        distance = abs(k - centre)
                        if meilleur is None or distance < meilleur[0]:
                            meilleur = (distance, mk.group(1), texte)
                if meilleur:
                    libelle = f"« {' '.join(meilleur[2].split())[:70]} » ({meilleur[1]})"
                # La fonction et la classe englobantes.
                avant = neutre[: m.start()]
                fonctions = list(FONCTION_ENGLOBANTE.finditer(avant))
                fonction = fonctions[-1].group(1) if fonctions else ""
                classes = list(CLASSE_ENGLOBANTE.finditer(avant))
                classe = classes[-1].group(1) if classes else ""
                roles, attribution = roles_fichier.get(chemin, (["inconnu"], "aucune route"))
                # Dans un fichier de routes : le role de la route la plus profonde qui contient l'appel.
                contenant = [r for r in etendues_par_fichier.get(chemin, []) if r.ligne <= ligne <= r.ligne_fin]
                if contenant:
                    plus_proche = max(contenant, key=lambda r: r.ligne)
                    roles, attribution = [plus_proche.role], f"route `{plus_proche.chemin}`"
                elif chemin == ROUTEUR:
                    roles, attribution = ["commun"], "coquille du routeur"
                appels.append(
                    Appel(
                        fichier=chemin,
                        ligne=ligne,
                        sorte=sorte_effective,
                        cible=argument[:110],
                        chemin=resoudre_cible(argument, chemins_nommes) if sorte in ("go", "push", "pushReplacement", "replace", "retourBureau") else "",
                        gestionnaire=gestionnaire,
                        libelle=libelle,
                        fonction=fonction,
                        classe=classe,
                        roles=roles,
                        attribution=attribution,
                    )
                )
    appels.sort(key=lambda a: (a.fichier, a.ligne))
    return appels


def attribuer_roles(
    fichiers: list[str],
    routes: list[Route],
    imports: dict[str, set[str]],
) -> tuple[dict[str, tuple[list[str], str]], dict[str, list[str]]]:
    directs: dict[str, set[str]] = defaultdict(set)
    chemins_par_fichier: dict[str, list[str]] = defaultdict(list)
    for r in routes:
        for f in r.fichiers_classes:
            if f and f != r.fichier:
                directs[f].add(r.role)
                if r.chemin not in chemins_par_fichier[f]:
                    chemins_par_fichier[f].append(r.chemin)
    importeurs: dict[str, set[str]] = defaultdict(set)
    for f, cibles in imports.items():
        for c in cibles:
            importeurs[c].add(f)
    resultat: dict[str, tuple[list[str], str]] = {}
    for f in fichiers:
        if f.startswith(os.path.join("lib", "features", "demo")):
            resultat[f] = (["demo"], "dossier de demonstration")
            continue
        if f in directs:
            resultat[f] = (sorted(directs[f], key=ORDRE_ROLES.index), "route")
            continue
        # Parcours en largeur des importeurs, jusqu'a trouver des fichiers relies a une route.
        vus = {f}
        front = [f]
        trouves: set[str] = set()
        for _ in range(6):
            suivant = []
            for x in front:
                for imp in importeurs.get(x, ()):
                    if imp in vus:
                        continue
                    vus.add(imp)
                    if imp in directs:
                        trouves |= directs[imp]
                    else:
                        suivant.append(imp)
            if trouves:
                break
            front = suivant
        if trouves:
            resultat[f] = (sorted(trouves, key=ORDRE_ROLES.index), "par import")
        else:
            resultat[f] = (["inconnu"], "aucune route")
    return resultat, chemins_par_fichier


# --------------------------------------------------------------------------
# Sorties
# --------------------------------------------------------------------------


def echapper(texte: str) -> str:
    return texte.replace("|", "\\|").replace("\n", " ")


def ecrire_markdown(appels: list[Appel], chemins_par_fichier: dict[str, list[str]], role_filtre: str | None) -> str:
    lignes = [
        "# Inventaire des gestes qui changent d'ecran ou de surface (outil `tool/inventaire_parcours.py`)",
        "",
        "Releve mecanique, a relire a la main. Sorte : `go` remplace la pile de la branche, `push` empile, "
        "`pop` retire, `retourBureau` est le retour commun, `feuille` et `boite` ouvrent une surface, "
        "`externe` sort de l'application.",
        "",
    ]
    par_role: dict[str, list[Appel]] = defaultdict(list)
    for a in appels:
        for r in a.roles:
            par_role[r].append(a)
    for role in ORDRE_ROLES:
        if role_filtre and role != role_filtre:
            continue
        liste = par_role.get(role, [])
        if not liste:
            continue
        lignes += [f"## {role} ({len(liste)} gestes)", ""]
        par_fichier: dict[str, list[Appel]] = defaultdict(list)
        for a in liste:
            par_fichier[a.fichier].append(a)
        for fichier in sorted(par_fichier):
            routes = ", ".join(f"`{c}`" for c in chemins_par_fichier.get(fichier, [])[:4]) or "-"
            attribution = par_fichier[fichier][0].attribution
            lignes += [
                f"### `{fichier}`",
                "",
                f"Route(s) : {routes} ; role lu {attribution}.",
                "",
                "| Ligne | Sorte | Mene a | Geste (gestionnaire, libelle) | Fonction | Argument |",
                "| ---: | :--- | :--- | :--- | :--- | :--- |",
            ]
            for a in par_fichier[fichier]:
                geste = " ".join(x for x in (f"`{a.gestionnaire}`" if a.gestionnaire else "", a.libelle) if x) or "-"
                lignes.append(
                    f"| {a.ligne} | {a.sorte} | {('`' + a.chemin + '`') if a.chemin else '-'} | {echapper(geste)} | "
                    f"`{a.classe}.{a.fonction}` | `{echapper(a.cible)}` |"
                )
            lignes.append("")
    return "\n".join(lignes)


def ecrire_resume(appels: list[Appel]) -> str:
    compte: dict[str, dict[str, int]] = defaultdict(lambda: defaultdict(int))
    for a in appels:
        sorte = a.sorte.split(".")[0] if a.sorte.startswith("Navigator") else a.sorte
        for r in a.roles:
            compte[r][sorte] += 1
            compte[r]["total"] += 1
    sortes = ["go", "push", "pushReplacement", "replace", "pop", "retourBureau", "Navigator", "feuille", "boite", "externe", "total"]
    lignes = ["| Role | " + " | ".join(sortes) + " |", "| :--- | " + " | ".join("---:" for _ in sortes) + " |"]
    for role in ORDRE_ROLES:
        if role in compte:
            lignes.append(f"| {role} | " + " | ".join(str(compte[role].get(s, 0)) for s in sortes) + " |")
    lignes.append("")
    lignes.append(f"{len(appels)} appels releves dans {len({a.fichier for a in appels})} fichiers.")
    return "\n".join(lignes)


def ecrire_routes(routes: list[Route]) -> str:
    lignes = ["| Role | Chemin | Ecran(s) | Defini a |", "| :--- | :--- | :--- | :--- |"]
    for r in sorted(routes, key=lambda r: (ORDRE_ROLES.index(r.role) if r.role in ORDRE_ROLES else 99, r.chemin)):
        paires = [(c, f) for c, f in zip(r.classes, r.fichiers_classes) if f != r.fichier or c.startswith("_")]
        ecrans = ", ".join(f"`{c}` ({f})" for c, f in paires[:3]) or "-"
        lignes.append(f"| {r.role} | `{r.chemin}` | {ecrans} | {r.fichier}:{r.ligne} |")
    return "\n".join(lignes)


def main() -> int:
    parseur = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parseur.add_argument("--resume", action="store_true")
    parseur.add_argument("--role")
    parseur.add_argument("--fichier", help="prefixe de chemin de fichier")
    parseur.add_argument("--routes", action="store_true")
    parseur.add_argument("--json", action="store_true")
    args = parseur.parse_args()

    if not os.path.exists(ROUTEUR):
        print("A lancer depuis la racine du depot.", file=sys.stderr)
        return 2
    fichiers = fichiers_dart()
    definitions = lire_classes(fichiers)
    chemins_nommes = lire_chemins_nommes()
    imports = lire_imports(fichiers)
    routes = lire_routes(chemins_nommes, definitions, imports)
    if args.routes:
        print(ecrire_routes(routes))
        return 0
    roles_fichier, chemins_par_fichier = attribuer_roles(fichiers, routes, imports)
    i18n = charger_i18n()
    appels = releve_appels(fichiers, chemins_nommes, roles_fichier, i18n, routes)
    if args.fichier:
        appels = [a for a in appels if a.fichier.startswith(args.fichier)]
    if args.role:
        appels = [a for a in appels if args.role in a.roles]
    if args.json:
        print(json.dumps([asdict(a) for a in appels], ensure_ascii=False, indent=1))
    elif args.resume:
        print(ecrire_resume(appels))
    else:
        print(ecrire_markdown(appels, chemins_par_fichier, args.role))
    return 0


if __name__ == "__main__":
    sys.exit(main())
