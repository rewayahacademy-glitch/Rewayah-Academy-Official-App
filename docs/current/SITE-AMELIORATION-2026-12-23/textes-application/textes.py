#!/usr/bin/env python3
"""Les six textes juridiques de l'application, prets a coller, ecrits depuis les pages du site.

    python3 textes.py construire               ecrit fr.json, ar.json et en.json a cote de ce fichier
    python3 textes.py verifier                 n'ecrit rien ; code 1 si l'un des trois n'est plus a jour
    python3 textes.py poser [--racine DEPOT]   pose ces textes dans assets/i18n, le jour du geste

Chaque phrase vient d'un seul endroit : la page du site (« s »), l'application telle qu'elle est (« a »), ou ce fichier
(« e ») quand l'application dit une chose que le site ne dit pas. Les phrases sur l'enregistrement et sur le parent qui
observe sont « a » dans les trois langues : on n'y touche pas.
"""
import argparse
import copy
import json
import re
import sys
from pathlib import Path

ICI = Path(__file__).resolve().parent
# Le depot : le premier dossier au-dessus qui porte les textes de l'application, ou que ce fichier soit range.
RACINE = next(d for d in ICI.parents if (d / "assets/i18n/fr.i18n.json").exists())
LANGUES = ("fr", "ar", "en")
PAGES = {
    "mentions": "/fr/legal/mentions",
    "conditions": "/fr/legal/conditions",
    "annulation": "/fr/legal/annulation-remboursement",
    "confidentialite": "/fr/legal/confidentialite",
    "cookies": "/fr/legal/cookies",
    "enfants": "/fr/protection-des-enfants",
}
# En francais, l'application garde ces deux textes tels qu'ils sont : memes regles, d'autres phrases (fiche 31, partie 4).
FRANCAIS_INCHANGE = ("conditions", "annulation")
# section -> blocs, dans l'ordre. Le nombre est le rang de la phrase la ou elle est prise ; « - » en fait une puce.
PLAN = {
    "mentions": {"s1": "s0", "s2": "s0", "s3": "s0", "s4": "s0"},
    "conditions": {"s1": "s0 s1 a2 e3", "s2": "s0 s1", "s3": "s0 s1 a2 a3", "s4": "e0 e1 s2 e3 e4 s4", "s5": "s0",
                   "s6": "s0", "s7": "e0"},
    "annulation": {"s1": "e0 e1 s2", "s2": "s0 s1 s2", "s3": "s0 s1 s2", "s4": "s0 s1 s2 s3 s4", "s5": "s0",
                   "litige": "s0 s1 s2 s3", "s6": "e0"},
    "confidentialite": {"s1": "s0", "s2": "-s0 -s1 -s2 -s3 -s4 -s5 -s6 -s7 -s8 -s9", "s3": "-s0 -s1 -s2 -s3 -s4 -s5 -e5",
                        "s4": "s0 s1 s2 s3 s4", "s5": "s0 a1 s2", "s6": "s0 s1 s2", "s7": "s0", "s8": "-s0 -s1 -s2 s3 s4",
                        "s9": "s0", "s10": "s0"},
    "cookies": {"s1": "s0", "s2": "-s0 -s1 -s2 -s3 -s4 s5", "s3": "s0 s1 s2 s3", "s4": "s0", "s5": "s0", "s6": "s0"},
    "enfants": {"s1": "s0 s1 s2", "s2": "s0 s1 a2 s3 a4", "s3": "s0", "s4": "s0 s1 s2", "s5": "s0 s1"},
}
# Les mots de l'application la ou le site en a un autre.
MOTS = {
    "fr": (),
    # « رد » sans chadda, partout dans l'application (essai com_rc7_lot_l_arabe_test).
    "ar": (("من 6 سنوات إلى 17 سنة", "من 6 إلى 17 سنة"), ("رد\u0651", "رد")),
    "en": (("the class logbook", "the handover notebook"), ("\u2019", "'")),
}
O, F = "\u2068", "\u2069"
ECRIT = {
    "fr": {
        "confidentialite.s3.5": "Répondre plus vite à vos messages, avec l'aide d'un assistant numérique (voir le point 4).",
    },
    "en": {
        "conditions.s1.3": "For a Class, you choose the days and the time, then pay for the first month. The Class opens once "
        "enough students have enrolled. If it does not open, or if you withdraw your request before the first session, we "
        "refund the first month in full.",
        "conditions.s4.0": "Prices are shown on the Prices page, and in the app when you choose a plan. They are in US dollars. "
        "No tax is currently added, so the price you see is the price you pay. If tax ever has to be added in your country, we "
        "will show it before you pay.",
        "conditions.s4.1": "Each month is a separate purchase: you pay for it yourself in the app. The system works out any "
        "discounts on your family's invoice.",
        "conditions.s4.3": "There is no free trial. During the cancellation period, which runs from your first payment, we "
        "refund what you paid, less the price of the sessions already attended (see Cancellations and refunds).",
        "conditions.s4.4": "Without payment, the student can no longer access sessions or resources. Their account stays open, "
        "so you can see their profile and history, and pay.",
        "conditions.s7.0": "This part says which law applies and which courts have jurisdiction.",
        "annulation.s1.0": "There is no free trial. Instead, you can stop during the cancellation period if the class is not "
        "right for you.",
        "annulation.s1.1": "During that period, we refund what you paid, less the price of the sessions already attended.",
        "annulation.s1.delai(param=jours)": {
            "one": "The cancellation period is {jours} day from your first payment, as set by the pricing policy in force (see "
            "the Prices page).",
            "other": "The cancellation period is {jours} days from your first payment, as set by the pricing policy in force "
            "(see the Prices page)."},
        "annulation.s1.delaiSansDuree": "The cancellation period runs from your first payment. Its length is set by the pricing "
        "policy in force (see the Prices page).",
        "annulation.s6.0": "To stop or to ask for a refund, write to us and give the name on the account. You do not have to "
        "say why.",
        "confidentialite.s3.5": "To answer your messages faster, with the help of an AI assistant (see point 4).",
        "valeurs.lieuxHebergement": "The database is hosted in Ireland, in the European Union. Other providers may process some "
        "information outside the United Kingdom; those transfers follow the protection rules set by law.",
        "valeurs.confirmationConseil(param=jours)": {
            "one": "Right to cancel: you can cancel within {jours} day of your first payment, without giving a reason. If "
            "classes started at your request during that time, you still owe the part already attended.",
            "other": "Right to cancel: you can cancel within {jours} days of your first payment, without giving a reason. If "
            "classes started at your request during that time, you still owe the part already attended."},
        "valeurs.confirmationConseilSansDuree": "Right to cancel: you can cancel during the cancellation period, which runs "
        "from your first payment, without giving a reason. Its length is set by the pricing policy in force (see the Prices "
        "page). If classes started at your request during that time, you still owe the part already attended.",
    },
    "ar": {
        "conditions.s1.3": "وأما الفصل فتختارون أيامه وساعته، ثم تدفعون الشهر الأول. ويُفتتح متى اكتمل فيه عدد كافٍ من المسجَّلين. "
        "فإن لم يُفتتح، أو سحبتم طلبكم قبل الحصة الأولى، رددنا إليكم الشهر الأول كاملًا.",
        "conditions.s4.0": "تجدون الأسعار في صفحة «الأسعار»، وفي التطبيق عند اختيار الباقة، وهي بالدولار الأمريكي. ولا تُضاف إليها "
        "أي ضريبة في الوقت الحاضر، فالمبلغ المعروض هو المبلغ المدفوع. وإذا وجبت ضريبة في بلدكم ظهرت لكم قبل الدفع.",
        "conditions.s4.1": "كلّ شهر عملية شراء قائمة بذاتها، تدفعون ثمنها بأنفسكم في التطبيق. ويحتسب النظام الخصومات على فاتورة "
        "الأسرة.",
        "conditions.s4.3": "لا توجد فترة تجريبية مجانية. وتبدأ مهلة العدول من أول دفعة، وفيها نرد إليكم ما دفعتموه بعد خصم الحصص "
        "التي حضرها الطالب (انظروا صفحة «الإلغاء والاسترداد»).",
        "conditions.s4.4": "إذا لم يتمّ الدفع، توقّف دخول الطالب إلى الحصص وإلى المواد التعليمية، ويبقى حسابه مفتوحًا للاطلاع على "
        "ملفه وسجلّه وللدفع.",
        "conditions.s7.0": "يبيّن هذا الجزء القانون الواجب التطبيق والمحكمة المختصة.",
        "annulation.s1.0": "لا توجد فترة تجريبية مجانية، ولكن لكم أن تتوقفوا في مهلة العدول إن لم تناسبكم الدروس.",
        "annulation.s1.1": "وفي هذه المهلة نرد إليكم ما دفعتموه بعد خصم الحصص التي حضرها الطالب.",
        "annulation.s1.delai(param=jours)": {
            "zero": "لا مهلة للعدول في سياسة الأسعار المعمول بها (صفحة «الأسعار»).",
            "one": "مهلة العدول يوم واحد من أول دفعة، وفق سياسة الأسعار المعمول بها (صفحة «الأسعار»).",
            "two": "مهلة العدول يومان من أول دفعة، وفق سياسة الأسعار المعمول بها (صفحة «الأسعار»).",
            "few": f"مهلة العدول {O}{{jours}}{F} أيام من أول دفعة، وفق سياسة الأسعار المعمول بها (صفحة «الأسعار»).",
            "many": f"مهلة العدول {O}{{jours}}{F} يومًا من أول دفعة، وفق سياسة الأسعار المعمول بها (صفحة «الأسعار»).",
            "other": f"مهلة العدول {O}{{jours}}{F} يوم من أول دفعة، وفق سياسة الأسعار المعمول بها (صفحة «الأسعار»)."},
        "annulation.s1.delaiSansDuree": "تبدأ مهلة العدول من أول دفعة، وتحدّد مدّتها سياسة الأسعار المعمول بها (صفحة «الأسعار»).",
        "annulation.s6.0": "لإيقاف الدروس أو طلب استرداد المبلغ، راسلونا واذكروا اسم الحساب، ولا يلزمكم بيان السبب.",
        "confidentialite.s3.5": "الرد على رسائلكم بسرعة أكبر، بمعونة مساعد رقمي (انظروا البند 4).",
        "valeurs.lieuxHebergement": "تُستضاف قاعدة البيانات في أيرلندا، داخل الاتحاد الأوروبي. وقد يعالج مزوّدون آخرون بعض "
        "المعلومات خارج المملكة المتحدة، وتلتزم عمليات النقل هذه بقواعد الحماية التي ينصّ عليها القانون.",
        "valeurs.confirmationConseil(param=jours)": {
            "zero": "حقّ العدول: لا مهلة للعدول في سياسة الأسعار المعمول بها (صفحة «الأسعار»).",
            "one": "حقّ العدول: لكم أن تلغوا التسجيل خلال يوم واحد من أول دفعة دون ذكر السبب. وإذا بدأت الدروس بطلب منكم في هذه "
            "المهلة، بقي ثمن ما حضره الطالب منها مستحقًّا عليكم.",
            "two": "حقّ العدول: لكم أن تلغوا التسجيل خلال يومين من أول دفعة دون ذكر السبب. وإذا بدأت الدروس بطلب منكم في هذه "
            "المهلة، بقي ثمن ما حضره الطالب منها مستحقًّا عليكم.",
            "few": f"حقّ العدول: لكم أن تلغوا التسجيل خلال {O}{{jours}}{F} أيام من أول دفعة دون ذكر السبب. وإذا بدأت الدروس بطلب "
            "منكم في هذه المهلة، بقي ثمن ما حضره الطالب منها مستحقًّا عليكم.",
            "many": f"حقّ العدول: لكم أن تلغوا التسجيل خلال {O}{{jours}}{F} يومًا من أول دفعة دون ذكر السبب. وإذا بدأت الدروس بطلب "
            "منكم في هذه المهلة، بقي ثمن ما حضره الطالب منها مستحقًّا عليكم.",
            "other": f"حقّ العدول: لكم أن تلغوا التسجيل خلال {O}{{jours}}{F} يوم من أول دفعة دون ذكر السبب. وإذا بدأت الدروس بطلب "
            "منكم في هذه المهلة، بقي ثمن ما حضره الطالب منها مستحقًّا عليكم."},
        "valeurs.confirmationConseilSansDuree": "حقّ العدول: لكم أن تلغوا التسجيل في مهلة العدول، وهي تبدأ من أول دفعة، دون ذكر "
        "السبب. وتحدّد مدّتها سياسة الأسعار المعمول بها (صفحة «الأسعار»). وإذا بدأت الدروس بطلب منكم في هذه المهلة، بقي ثمن ما "
        "حضره الطالب منها مستحقًّا عليكم.",
    },
}
# Les phrases que l'application ajoute elle-meme sous un texte (arabe et anglais) : cle -> texte, section, rang sur le site.
VALEURS = {
    "hebergeur": ("mentions", "s3", 1),
    "lieuxHebergement": None,
    "dureesConservation": ("confidentialite", "s7", 1),
    "droitApplicable": ("conditions", "s7", 0),
    "confirmationConseil(param=jours)": None,
    "confirmationConseilSansDuree": None,
    "remboursementModalites": ("annulation", "s6", 2),
}


def lire_site(langue: str, racine: Path = RACINE) -> dict:
    nom = "pages.json" if langue == "fr" else f"pages.{langue}.json"
    return json.loads((racine / "site-public/content" / nom).read_text(encoding="utf-8"))["pages"]


def lire_application(langue: str, racine: Path = RACINE) -> dict:
    return json.loads((racine / f"assets/i18n/{langue}.i18n.json").read_text(encoding="utf-8"))["juridique"]


def construire(langue: str) -> dict:
    site, appli = lire_site(langue), lire_application(langue)
    sections = {t: {s["id"]: s for s in site[r]["sections"]} for t, r in PAGES.items()}

    # Une phrase deja la, aux espaces insecables pres, garde celles de l'application.
    presentes = [p.removeprefix("- ") for t in PLAN for s in PLAN[t] for p in appli[t][s]["blocs"]]
    deja = {p.replace("\u00a0", " "): p for p in presentes}

    def mots(phrase: str) -> str:
        for avant, apres in MOTS[langue]:
            phrase = phrase.replace(avant, apres)
        return deja.get(phrase.replace("\u00a0", " "), phrase)

    def bloc(texte: str, section: str, code: str) -> str:
        puce, sorte, rang = code.startswith("-"), code.lstrip("-")[0], int(code.lstrip("-")[1:])
        if sorte == "s":
            phrase = mots(sections[texte][section]["paragraphs"][rang])
        elif sorte == "a":
            phrase = appli[texte][section]["blocs"][rang].removeprefix("- ")
        else:
            phrase = ECRIT[langue][f"{texte}.{section}.{rang}"]
        return "- " + phrase if puce else phrase

    sortie: dict = {}
    if langue != "fr":
        sortie["valeurs"] = {cle: ECRIT[langue]["valeurs." + cle] if ou is None else mots(sections[ou[0]][ou[1]]["paragraphs"][ou[2]])
                             for cle, ou in VALEURS.items()}
    for texte, plan in PLAN.items():
        neuf = copy.deepcopy(appli[texte])
        if not (langue == "fr" and texte in FRANCAIS_INCHANGE):
            page = site[PAGES[texte]]
            # La premiere phrase du site porte le numero et la date : l'application les ecrit elle-meme.
            neuf["titre"], neuf["intro"] = mots(page["h1"]), mots(re.sub(r"^[^.]*\d{4}\. ", "", page["intro"]))
            for n, (section, codes) in enumerate(plan.items(), 1):
                neuf[section]["titre"] = f"{n}. " + mots(sections[texte][section]["title"])
                neuf[section]["blocs"] = [bloc(texte, section, c) for c in codes.split()]
                for cle in neuf[section]:
                    if f"{texte}.{section}.{cle}" in ECRIT[langue]:
                        neuf[section][cle] = ECRIT[langue][f"{texte}.{section}.{cle}"]
        sortie[texte] = neuf
    return sortie


def en_json(valeur: object, retrait: int = 0) -> str:
    """La mise en forme des fichiers de l'application ; les signes invisibles y sont ecrits en toutes lettres."""
    texte = json.dumps(valeur, ensure_ascii=False, indent=2).replace("\n", "\n" + " " * retrait)
    return re.sub("[\u00a0\u202f\u2066-\u2069]", lambda m: f"\\u{ord(m.group()):04x}", texte)


def place(texte: str, debut: int, cle: str) -> tuple[int, int]:
    """Ou commence et ou finit la valeur de `cle` dans l'objet qui s'ouvre a `debut`."""
    lecteur, blancs = json.JSONDecoder(), re.compile(r"[\s,]*")
    pos = blancs.match(texte, debut + 1).end()
    while texte[pos] == '"':
        nom, fin = lecteur.raw_decode(texte, pos)
        valeur = re.compile(r"\s*:\s*").match(texte, fin).end()
        fin = lecteur.raw_decode(texte, valeur)[1]
        if nom == cle:
            return valeur, fin
        pos = blancs.match(texte, fin).end()
    raise KeyError(cle)


def poser(langue: str, racine: Path) -> int:
    fichier = racine / f"assets/i18n/{langue}.i18n.json"
    texte, poses = fichier.read_text(encoding="utf-8"), 0
    neufs = json.loads((ICI / f"{langue}.json").read_text(encoding="utf-8"))
    chemins = [("valeurs", c, v) for c, v in neufs.pop("valeurs", {}).items()] + [(t, None, v) for t, v in neufs.items()]
    for tete, cle, valeur in chemins:
        debut, fin = place(texte, place(texte, texte.index("{"), "juridique")[0], tete)
        if cle is not None:
            debut, fin = place(texte, debut, cle)
        if json.loads(texte[debut:fin]) != valeur:
            texte, poses = texte[:debut] + en_json(valeur, 4 if cle is None else 6) + texte[fin:], poses + 1
    fichier.write_text(texte, encoding="utf-8")
    return poses


def main() -> int:
    lecture = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    lecture.add_argument("geste", choices=("construire", "verifier", "poser"))
    lecture.add_argument("--racine", type=Path, default=RACINE, help="le depot ou poser les textes")
    choix = lecture.parse_args()
    retard = []
    for langue in LANGUES:
        fichier = ICI / f"{langue}.json"
        if choix.geste == "poser":
            print(langue, ":", poser(langue, choix.racine), "textes ou phrases poses")
            continue
        neuf = en_json(construire(langue)) + "\n"
        if choix.geste == "construire":
            fichier.write_text(neuf, encoding="utf-8")
        elif not fichier.exists() or fichier.read_text(encoding="utf-8") != neuf:
            retard.append(fichier.name)
    if retard:
        print("Plus a jour :", ", ".join(retard), "; relancer « construire ».")
    return 1 if retard else 0


if __name__ == "__main__":
    sys.exit(main())
