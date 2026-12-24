#!/usr/bin/env python3
"""La regle des morceaux de versets, et son controle (pilote, 23/12/2026 : « c'est le risque le plus grave de tout ce chantier : un morceau de verset qui dit autre chose que le Coran »).

    python3 versets.py controler                     relit tous les livres de lecture, et ecrit livres/morceaux.json

Un morceau de verset, dans un livre, est une suite exacte de mots du Mushaf de l'application. Il est :
 1. un VERSET entier ; 2. ou une PHRASE coupee a un signe d'arret du Mushaf : du debut du verset, ou d'un signe d'arret, jusqu'a la fin du verset, ou a un signe d'arret ;
 3. ou des MOTS : tout le reste. La page les montre comme des mots, ecartes, a lire un par un ; un verset ou une phrase s'ecrit d'un trait, sur un fond a part.
Des mots ne portent jamais une exception, ni une condition : elles attendent la suite. Ils ne portent une negation qu'avec ce qu'elle nie, relu a la main (PORTE), et jamais ce qu'une negation, une
exception ou une condition ecrite juste avant change. S'il y en a une plus haut dans la meme phrase, ils se relisent a la main aussi (LOIN), avec la raison. Ils ne finissent pas sur un petit mot qui
attend le suivant.
 4. Un verset entier peut, lui aussi, attendre celui d'avant (« sauf… », « ceux qui… », « pour que… »), ou rapporter une parole : celle de qui ? Il n'est la que juste derriere le verset qu'il attend, ou relu a
    la main, avec la raison (ENTIERS). Une phrase entiere aussi.
 5. Une ligne de mots pris a des endroits differents n'est pas un morceau de verset, et ne doit pas en avoir l'air : jamais un verset dont un mot a change, ni un verset dont un mot a saute. Le programme
    refuse les deux ; il ne voit pas une phrase nee par hasard (« ils aiment, notre Seigneur ») : ces lignes se relisent a la main.
 6. Aucun exercice ne fait lire une sourate a rebours (pilote, 24/12/2026, 07 h 06 ; Ibn Baz, reponse 13851) : sur une page, deux versets ou deux phrases d'une meme sourate gardent l'ordre du Mushaf. Des
    « mots », eux, ne sont pas une lecture de la sourate.
 7. Deux lignes voisines, prises a deux endroits, ne se repondent pas mal (pilote, 24/12/2026 : « pour les lignes voisines ou une menace suit ou precede une louange, separe-les par une autre ligne »). Une menace ne
    touche jamais une louange, une adoration, un don ni une demande faite a Allah : « tu verras l'Enfer », puis « nous t'avons donne al-Kawthar ». Et un verset qui parle d'un homme par « il » ou « lui » seul (« il
    sera jete dans un feu ») ne suit jamais une ligne qui parle d'Allah : on lirait qu'il parle de Lui. Un passage, lui, garde la suite du Mushaf.
Le programme note de chaque morceau ou il commence et ou il finit. Tous les « mots » vont sur la page « A relire par le directeur » : lui seul dit si le sens tient.
"""
import glob, json, os, re, sys, unicodedata

ICI = os.path.dirname(os.path.abspath(__file__))
LIVRES = ("lettres", "voyelles", "lecture", "sourates")  # les quatre parties du livre de lecture
ARRETS = set("\u06da\u06d6\u06d7\u06d8")  # jim, sala, qala, mim : la ou le Mushaf de l'application permet, prefere ou demande l'arret. Les trois points vont par deux : on ne s'en sert pas.
# Les petits mots qui changent le sens de ce qui les suit, compares sans leur signe d'arret, sans madda et sans la chadda d'une liaison (« lla » est « la »). « * » : avec ou sans « et », « alors », « est-ce que » devant.
DEVANT = ["", "وَ", "فَ", "أَ", "أَفَ", "أَوَ"]
NEGATION = "*لَا *لَّا لِكَيۡلَا كَيۡلَا لِئَلَّا *لَمۡ *لَن *لَنۡ *لَّن كَلَّا *مَا بَلۡ بَلِ بَل"  # « ma » veut dire « ne pas », ou « ce que » : dans le doute, il se relit
EXCEPTION = "*إِلَّا *إِنَّمَا أَنَّمَا كَأَنَّمَا فَكَأَنَّمَا"  # « innama », seulement, restreint comme une exception
CONDITION = "*إِنۡ *إِن *إِنِ لَئِنۡ لَئِن وَلَئِنۡ وَلَئِن *إِذَا *إِذۡ *إِذِ *إِذ *لَوۡ *لَوِ *لَوۡلَا لَوۡمَا *لَمَّا *مَنۡ *مَن *مَنِ لَمَن لَمَنِ وَلَمَن وَلَمَنِ أَمَّن أَمَّنۡ *أَمَّا *إِمَّا *كُلَّمَا *أَيۡنَمَا مَهۡمَا أَيَّمَا"
CELUI_QUI = "مَنۡ مَن مَنِ لِمَنۡ لِمَن لِمَنِ وَلِمَنۡ وَلِمَن كَمَنۡ كَمَن"  # « a celui qui a cru… » : ce n'est plus « si quelqu'un » ; juste avant des mots, il se relit seulement
QUESTION = "*هَلۡ *هَلِ *هَل *كَيۡفَ *أَيۡنَ مَتَىٰ أَيَّانَ *أَنَّىٰ *مَاذَا *لِمَ *بِمَ عَمَّ مِمَّ فِيمَ *كَمۡ *كَم *أَيُّ *أَيَّ *أَيِّ أَيُّهُمۡ أَيُّكُمۡ أَيُّهُم"  # « comment y aurait-il pour moi… » : la question fait dire autre chose a ce qui la suit
FAMILLES = {"ليس", "ليست", "ليسوا", "لست", "لستم", "لستن", "لسنا", "غير", "دون"}  # avec toutes leurs terminaisons : « pas », « autre que », « en dehors de »
ATTEND = """فِي وَفِي مِنۡ مِنَ وَمِنۡ وَمِنَ عَنۡ عَنِ عَلَى عَلَىٰ إِلَى إِلَىٰ حَتَّىٰ أَوۡ أَمۡ أَنَّ أَنۡ وَأَنَّ وَأَنۡ إِنَّ وَإِنَّ فَإِنَّ بِأَنَّ كَأَنَّ لَعَلَّ مَعَ كُلَّ كُلِّ كُلُّ وَكُلَّ بِكُلِّ لِكُلِّ بَعۡضَ بَعۡضُ بَعۡضِ ثُمَّ
هَلۡ فَهَلۡ قَدۡ لَقَدۡ وَلَقَدۡ وَقَدۡ فَقَدۡ حِينَ قَبۡلَ بَعۡدَ بَعۡدِ قَبۡلِ بَيۡنَ بَيۡنِ عِندَ يَوۡمَ لِمَا بِمَا مِمَّا عَمَّا كَمَا فِيمَا سَوۡفَ فَسَوۡفَ كَيۡفَ فَكَيۡفَ ٱلَّذِي ٱلَّذِينَ ٱلَّتِي
لَسَوۡفَ لَفِي لِمَنۡ لِمَنِ ذِي ذَا ذُو ذَاتِ ذَاتَ ذَاتُ""".split()  # la derniere ligne : releve de toutes les fins de ligne du Coran, le 24/12/2026 (« dans | la perte », « Pharaon aux | pieux »)
SUJET = "إِنَّهُۥ إِنَّهَا إِنَّهُمۡ إِنَّكَ إِنَّكُمۡ كَأَنَّهُمۡ لَعَلَّهُۥ لَعَلَّهُمۡ لَعَلَّكُمۡ".split()  # « certes, il… », « peut-etre qu'il… » : la suite s'attend aussi, mais moins que derriere « sur » ou « de »
# Les negations gardees dans des « mots », relues une a une le 23/12/2026 : ce qu'elles portent est la.
PORTE = {
    "مَا لَمۡ يَعۡلَمۡ": "« ce qu'il ne savait pas » : la négation et son verbe, jusqu'à la fin du verset",
    "فَلَا تَقۡهَرۡ": "« ne le brusque pas » : la négation et son verbe, jusqu'à la fin du verset",
    "فَلَا تَنۡهَرۡ": "« ne le repousse pas » : la négation et son verbe, jusqu'à la fin du verset",
    "بِغَيۡرِ حِسَابٍ": "« sans compter » : « sans » et son mot, jusqu'à la fin du verset",
    "مَا وَدَّعَكَ رَبُّكَ": "« ton Seigneur ne t'a pas abandonné » : la négation, son verbe et son sujet",
    "كَلَّا لَا تُطِعۡهُ": "« Non ! Ne lui obéis pas » : la négation et son verbe, depuis le début du verset",
    "مَا قَدَّمَتۡ يَدَاهُ": "« ce que ses mains ont préparé » : ici « mâ » veut dire « ce que »",
    "وَلَا هُمۡ يَحۡزَنُونَ": "« et ils ne seront pas affligés » : la négation et son verbe, jusqu'à la fin du verset",
    "مَا غَرَّكَ بِرَبِّكَ": "« qu'est-ce qui t'a trompé sur ton Seigneur ? » : ici « mâ » pose une question",
    "يَفۡعَلُ مَا يُرِيدُ": "« Il fait ce qu'Il veut » : ici « mâ » veut dire « ce que », jusqu'à la fin du verset",
}
# Plus haut dans la meme phrase, une negation, une exception ou une condition : relu un a un le 23/12/2026, avec la raison pour laquelle ces mots n'en changent pas.
LOIN = {
    "ءَامَنَ وَعَمِلَ": "« il a cru et il a agi » : « celui qui », juste avant, n'en change pas le sens",
    "تَابَ وَءَامَنَ": "« il s'est repenti et il a cru » : « celui qui », juste avant, n'en change pas le sens",
    "كَيۡفَ خُلِقَتۡ": "« comment elle a été créée » : la question entière, jusqu'à la fin du verset ; « ne … pas » porte plus haut, sur « regardent-ils »",
    "وَهَبۡ لَنَا": "« et accorde-nous » : une autre demande, après « et » ; « ne … pas » porte sur la demande d'avant",
    "شَيۡءٌ عَجِيبٌ": "« une chose étonnante » : un nom et sa qualité, jusqu'à la fin du verset",
    "شَاكِرٌ عَلِيمٌ": "deux noms d'Allah, vrais en toute situation, jusqu'à la fin du verset",
    "قَوۡمٍ ءَاخَرِينَ": "« un autre peuple » : un nom et sa qualité, jusqu'à la fin du verset",
    "فَوۡزًا عَظِيمًا": "« une immense réussite » : un nom et sa qualité, jusqu'à la fin du verset",
    "سَمِعۡنَا وَأَطَعۡنَا": "« nous avons entendu et nous avons obéi » : la parole entière des croyants ; au verset 2:285, le Mushaf permet l'arrêt juste après",
}
# Le premier mot d'un verset qui attend celui d'avant ; et les mots qui annoncent une parole, sans voyelles, avec ou sans « et » ou « alors ».
SUITE = "إِلَّا إِلَّآ ٱلَّذِي ٱلَّذِينَ ٱلَّتِي وَٱلَّذِي وَٱلَّذِينَ وَٱلَّتِي أَلَّا أَن أَنۡ أَنِ أَوۡ أَمۡ كَيۡ لِكَيۡ حَتَّىٰ حَتَّىٰٓ".split()
PAROLE = "قال قالا قالوا قالت قيل قل يقول يقولون نقول تقول تقولون اقول".split()
ENTIERS = {
    "23:85": "« dis » : ce qu'Allah ordonne à Son Prophète de répondre",
    "6:162": "« dis » : ce qu'Allah ordonne à Son Prophète de dire ; le verset est entier",
    "20:25": "la demande de Moûssâ à son Seigneur",
    "109:1": "« dis » : ce qu'Allah ordonne à Son Prophète de dire ; la suite de la sourate le dit",
    "112:1": "« dis » : ce qu'Allah ordonne à Son Prophète de dire ; le verset est entier",
    "113:1": "« dis » : ce qu'Allah ordonne à Son Prophète de dire ; la suite de la sourate le dit",
    "114:1": "« dis » : ce qu'Allah ordonne à Son Prophète de dire ; la suite de la sourate le dit",
    "23:8": "la suite des croyants de 23:1 à 23:4, lus à la leçon d'avant ; l'enseignant redit d'abord « les croyants ont réussi »",
    "26:78": "la parole d'Ibrâhîm : « Celui qui m'a créé, c'est Lui qui me guide » ; la phrase est entière",
    "26:79": "la parole d'Ibrâhîm : « et c'est Lui qui me nourrit et m'abreuve » ; rien n'y trompe",
}
# La regle 7. Les versets des livres qui menacent, ou montrent un chatiment, relus un a un le 24/12/2026.
MENACE = {
    "111:1": "« que périssent les deux mains d'Abou Lahab »", "111:3": "« il entrera dans un feu »", "111:5": "« à son cou, une corde de fibres »", "105:4": "« elles leur jetaient des pierres »",
    "104:1": "« malheur à tout calomniateur »", "104:4": "« il sera jeté dans la Houtama »", "104:5": "« et qu'est-ce que la Houtama ? »", "101:9": "« son refuge sera l'abîme »", "101:11": "« un feu brûlant »", "104:6": "« le feu d'Allah, allumé »", "102:6": "« vous verrez l'Enfer »", "102:7": "« puis vous le verrez, avec certitude »",
    "102:3": "« non ! vous saurez bientôt »", "102:4": "« puis non ! vous saurez bientôt »", "78:4": "« non ! ils sauront bientôt »", "78:5": "« puis non ! ils sauront bientôt »", "75:11": "« non ! aucun refuge »",
    "7:123": "la parole de Pharaon : « vous saurez bientôt »",
}
# Des mots qu'on ne voit que dans une menace : un verset qui en porte un, et que personne n'a classe, arrete le programme.
FEU = set("نار النار نارا الجحيم الحطمة عذاب العذاب عذابا ويل تبت سجيل هاوية حامية سعيرا سقر سيصلى يصلى مسد لترون لترونها لينبذن سيعلمون".split())
# Ce qui parle d'Allah se voit a ses mots (Son nom, « Seigneur », « le Tout Misericordieux », « c'est Toi ») ; ceux-ci n'en portent aucun : un don, une demande, une qualite.
LOUANGE = set("108:1 97:1 112:3 112:4 1:4 1:6".split())
# Son nom y est, mais ce n'est ni une louange, ni une demande.
RECIT = {"110:1": "une annonce : « quand vient le secours d'Allah »", "110:2": "un récit : « et tu vois les gens entrer dans la religion d'Allah »", "105:1": "une question : « n'as-tu pas vu comment ton Seigneur a agi »", "104:6": "une menace"}
AGIT = set("105:2 105:3".split())  # « Il a envoye », « n'a-t-Il pas » : le verset parle d'Allah sans Son nom
IL = set("111:2 111:3 104:3 104:4 100:8 107:2 101:7".split())  # un homme, dit par « il » ou « lui » seul
rang = lambda m: unicodedata.normalize("NFC", m)  # le Mushaf ecrit la chadda avant sa voyelle ; un clavier, souvent apres
nu = lambda m: "".join(c for c in rang(m) if c not in ARRETS)


def simple(m):
    """Un petit mot, sans ce que son voisin ou l'arret lui ajoute."""
    m = "".join("ا" if c == "آ" else c for c in nu(m) if c not in "\u0653\u06dc\u06e2\u06e4")
    return m[0] + m[1:3].replace("\u0651", "") + m[3:]


SUITE = set(map(rang, SUITE))
NEGATION, EXCEPTION, CONDITION, QUESTION, CELUI_QUI = ({simple(d + m.lstrip("*")) for m in L.split() for d in (DEVANT if m[0] == "*" else [""])} for L in (NEGATION, EXCEPTION, CONDITION, QUESTION, CELUI_QUI))
SAUF = {simple(d + "إِلَّا") for d in DEVANT}
ATTEND = set(map(rang, ATTEND))
ATTENDENT, SUJETS = ({simple(d + rang(m)).rstrip("\u06e1\u06e2") for m in L for d in ("", "وَ", "فَ")} for L in (ATTEND, SUJET))  # « min », avec son soukoun, sans lui, ou avec son petit mim ; « et vers », « et sur » attendent aussi
PORTE, LOIN = ({tuple(map(rang, k.split(" "))): v for k, v in D.items()} for D in (PORTE, LOIN))


# Une ligne qui commence la dirait, lue seule, le contraire du verset : son « ne… pas » est reste sur la ligne d'avant. Releve a la main le 23/12/2026 : les 164 lignes du Coran aux grands mots et les 17 de « Lire
# dans le Coran » qui suivent une negation de la meme phrase ont ete lues une a une (la premiere trouvee par le lecteur des deux regles, dans Al-Ikhlas). Une seule reste sans bonne coupe a la taille des enfants :
# 80:23, « ma amarah » (« ce qu'Il lui a commande », ou « Il ne lui a pas commande » ?) ; elle est dans les notes de l'enseignant, avec Al-Kafirun.
RENVERSE = {tuple(map(rang, k.split(" "))): v for k, v in {
    "لَّهُۥ كُفُوًا": "« un égal, quelqu'un » (112:4)",
    "يَكُن لَّهُۥ": "« Il a un égal » (112:4)",
    "يُخۡلَقۡ مِثۡلُهَا": "« sa pareille est dans les pays » (89:8)",
    "لَمَّا يَقۡضِ": "« il accomplit ce qu'Il lui a commandé » (80:23)",
    "يَسۡمَعُونَ فِيهَا": "« là, des paroles vaines » (78:35)",
    "نَفۡسࣲ لَّمَّا": "« pas encore : elle a un gardien » ; ici « lammâ » veut dire « sauf que », comme « illâ » (86:4)",
    "أَنَا۠ عَابِدࣱ": "« un adorateur de ce que vous avez adoré » ; son « wa lâ ana » est resté sur la ligne d'avant (109:4)",
    "أَنتُمۡ عَٰبِدُونَ": "« des adorateurs de ce que j'adore » ; leur « wa lâ antoum » est resté sur la ligne d'avant (109:3 et 5)",
    "لِأَحَدٍ عِندَهُۥ": "« chez lui, un bienfait à rendre » ; le verset dit que personne n'en a (92:19)",
    "عَذَابَهُۥٓ أَحَدࣱ": "« quelqu'un » ; et la ligne d'avant dirait « il ne châtie pas de son châtiment » (89:25)",
    "وَثَاقَهُۥٓ أَحَدࣱ": "« quelqu'un » ; et la ligne d'avant dirait « il n'attache pas de ses liens » (89:26)",
    "عَلَيۡهِ أَحَدࣱ": "« quelqu'un » ; et la ligne d'avant dirait « qu'il ne pourra rien contre lui » (90:5)",
    "يَرَهُۥٓ أَحَدٌ": "« quelqu'un » ; et la ligne d'avant dirait « qu'il ne l'a pas vu » (90:7)",
    "أَبِي لَهَبࣲ": "« Lahab, et qu'il périsse » ; et la ligne d'avant dirait « que périssent les deux mains de mon père » (111:1)",
}.items()}


def dieu(k, W):
    """Vrai pour une ligne qui loue Allah, L'adore, Lui demande, ou dit ce qu'Il a donne."""
    return k not in RECIT and (k in LOUANGE or any("لله" in o or o in ("الله", "الرحمن", "الرحيم", "اياك", "واياك") or re.fullmatch("[بلوف]*رب(ك|ي|نا|ه|ها|هم|كم)?", o) for o in (os_de(m) for m in W)))


def voisines(a, b):
    """Ce que deux lignes voisines, [verset, mots], disent mal ensemble ; None si elles se suivent dans le Mushaf, ou si rien ne gene."""
    (k, W), (q, X) = a, b
    if k.split(":")[0] == q.split(":")[0]:
        return None
    for (m, _), (n, Y) in ((a, b), (b, a)):
        if m in MENACE and dieu(n, Y):
            return f"une menace, {m} ({MENACE[m]}), touche {n}, qui parle d'Allah"
    if q in IL and (dieu(k, W) or k in AGIT or k in RECIT and k != "104:6"):
        return f"{q} dit « il », juste apres {k}, qui parle d'Allah"
    return None


def pas(m):
    """Vrai pour « ne… pas » et ses familles, avec ou sans « et », « alors », « est-ce que » devant : « n'est-ce pas Allah… » attend sa suite comme « ce n'est pas »."""
    return simple(m) in NEGATION or any(os_de(m) == d + f for f in FAMILLES for d in ("", "و", "ف", "ا", "او", "اف"))


def sujet(m):
    """Vrai pour « certes, il… », « peut-etre qu'il… »."""
    return simple(m).rstrip("\u06e1\u06e2") in SUJETS


def separe(a, b):
    """Ce que coute une ligne qui finit entre ces deux mots d'un verset, et pourquoi ; (0, None) si elle peut finir la. Une fin de ligne n'est pas un arret, mais un eleve y reprend souvent son souffle :
    ce qu'il vient de lire, ou ce qu'il va lire, ne doit pas dire autre chose. Devant un « sauf », c'est le pire : « ils n'ont recu l'ordre… que d'adorer Allah »."""
    arret, a, b = bool(set(a) & ARRETS), nu(a), nu(b)
    if simple(b) in SAUF:
        return 20, f"la ligne finit juste devant « {b} »"
    if (a, b) in RENVERSE:
        return 16, f"la ligne qui commence par « {b} » dirait, lue seule : {RENVERSE[a, b]}"
    if os_de(b) == "الله" and a[-1] == "\u0650":
        return 16, f"la ligne commence par « {b} » : son lam, fin apres « {a} », y deviendrait epais"  # « fi dini | llahi » (110:2)
    if arret or simple(a) == "كَلَّا":
        return 0, None  # un signe d'arret du Mushaf ; « Non ! », qui se tient seul
    if pas(a):
        return 12, f"la ligne finit sur « {a} », loin de ce qu'il porte"
    if simple(a) in CONDITION | QUESTION:
        return 11, f"la ligne finit sur « {a} », loin de ce qu'il porte"
    if simple(a) in SAUF:
        return 5, f"la ligne finit sur « {a} » : la suite s'attend, et l'exception commence la ligne d'apres"  # mieux que « sauf de », « sauf que », coupe apres le petit mot (pilote, 24/12/2026)
    if simple(a) in EXCEPTION:
        return 11, f"la ligne finit sur « {a} », loin de ce qu'il porte"
    if simple(a).rstrip("\u06e1\u06e2") in ATTENDENT:
        return 6, f"la ligne finit sur « {a} », qui attend le mot suivant"
    if sujet(a):
        return 3, f"la ligne finit sur « {a} », qui attend le mot suivant"
    return 0, None


def coupes(W):
    """Pour chaque mot d'un verset, sauf le dernier : ce que coute une ligne qui finit sur lui, et pourquoi. Entre un « ne… pas » et le « sauf » qui le suit, on ne coupe pas non plus : « nul ne le dement », sans
    « que le transgresseur », dirait le contraire. Si le verset est trop long, la ligne finit sur le « sauf » lui-meme : l'eleve entend que la suite vient."""
    C = [separe(a, b) for a, b in zip(W, W[1:])]
    for e, m in enumerate(W):
        if simple(nu(m)) in SAUF:
            for n in range(e - 1, -1, -1):
                if set(W[n]) & ARRETS:
                    break
                if pas(nu(W[n])):
                    for i in range(n, e):
                        C[i] = max(C[i], (14, f"la ligne finit entre « {W[n]} » et « {m} »"))
                    break
    return C


def mushaf():
    """Les mots du Mushaf de l'application, verset par verset, sans rien retaper. Le signe qui ouvre un quart de hizb n'est pas un mot."""
    V = {}
    for f in sorted(glob.glob(os.path.join(ICI, "../../web/livres/madina15-p*.json"))):
        for page in json.load(open(f, encoding="utf8"))["donnees"]:
            for l in page.split("\n"):
                if l.startswith("T;"):
                    for seg in ";".join(l.split(";")[2:]).split("¦"):
                        s, v, _, *t = seg.split(":")
                        V.setdefault((int(s), int(v)), []).extend(m for m in ":".join(t).split(" ") if m != "\u06de")
    if len(V) != 6236 or not all(V.values()):  # sans le livre, rien n'est controle : ne jamais dire « tout passe » (pilote, 24/12/2026)
        sys.exit(f"ECHEC : le Mushaf de l'application n'est pas la, ou n'est pas entier ({len(V)} versets sur 6236, web/livres/madina15-p*.json)")
    return V


class Versets:
    def __init__(self):
        self.V, self.ou, self.proches = mushaf(), {}, {}
        for k, X in self.V.items():
            for i, m in enumerate(X):
                self.ou.setdefault(m, []).append((k, i))

    def places(self, W):
        """Tous les endroits du Mushaf ou ces mots se suivent, au signe pres."""
        n = len(W)
        return [(k, i) for k, i in self.ou.get(W[0], []) if tuple(self.V[k][i:i + n]) == tuple(W)]

    def situer(self, W, voisins=()):
        """L'endroit qui convient le mieux : [sorte, verset, premier mot, dernier mot], en comptant les mots depuis 1. None si ces mots ne se suivent nulle part. `voisins` : les versets a preferer, pour une phrase entiere."""
        P = []
        for k, i in self.places(W):
            X, j = self.V[k], i + len(W) - 1
            debut, fin = i == 0, j == len(X) - 1
            depuis, jusque = debut or bool(set(X[i - 1]) & ARRETS), fin or bool(set(X[j]) & ARRETS)
            sorte = "verset" if debut and fin else "phrase" if depuis and jusque else "mots"
            # A sorte egale : un endroit ou rien, juste avant, puis plus haut dans la phrase, ne change le sens ; une fin de verset ; une sourate que la classe apprendra ; la premiere fois.
            P.append((("verset", "phrase", "mots").index(sorte), sorte != "mots" and k not in voisins, i > 0 and self.pese(X[i - 1]) and not depuis, max((1 if simple(m) in CELUI_QUI else 2 for m in self.plus_haut(k, i)), default=0), not jusque, not (k[0] == 1 or k[0] >= 78), k, i + 1, j + 1, sorte))
        if not P:
            return None
        *_, k, i, j, sorte = min(P)
        return sorte, k, i, j

    def lieux(self, lignes):
        """Le lieu de chaque ligne d'une seance ; None : des mots pris a des endroits differents, ou nos syllabes. Une phrase que le Coran dit a plusieurs endroits prend celui qui suit la ligne d'avant, ou qui precede celle d'apres."""
        W = [[x[1:] for x in X] if all(x[0] == "=" for x in X) else None for X in (l.split(" ") for l in lignes)]
        L = [self.situer(w) if w else None for w in W]
        for i, w in enumerate(W):
            V = {(s, v + d) for j, d in ((i - 1, 1), (i + 1, -1)) if 0 <= j < len(L) and L[j] for s, v in [L[j][1]]}
            if L[i] and V:
                L[i] = self.situer(w, V)
        return L

    def phrase(self, X):
        """Le texte d'une ligne (ses morceaux, « =mot ») si elle est un verset entier ou une phrase entiere ; None sinon."""
        lieu = self.situer([x[1:] for x in X]) if all(x[0] == "=" for x in X) else None
        return " ".join(x[1:] for x in X) if lieu and (lieu[0] == "verset" or lieu[0] == "phrase" and len(X) > 1) else None

    @staticmethod
    def pese(m):
        """Ce petit mot change-t-il le sens de ce qui le suit ?"""
        o = os_de(m)
        return simple(m) in NEGATION | EXCEPTION | CONDITION | QUESTION | CELUI_QUI or any(o in (d + f, d + f + s) for f in FAMILLES for d in ("", "و", "ف", "ا", "او", "ب", "ل") for s in ("ه", "ها", "هم", "هما", "ك", "كم", "نا", "ي", "الله"))

    def plus_haut(self, k, i):
        """Les negations, exceptions, conditions et questions de la phrase, avant le mot i (compte depuis 0) : depuis le debut du verset, ou le dernier signe d'arret."""
        X, a = self.V[k], i
        while a and not set(X[a - 1]) & ARRETS:
            a -= 1
        return [m for m in X[a:i] if self.pese(m)]

    def fautes(self, W, lieu, avant=None):
        """Ce que la regle refuse dans un verset entier, une phrase entiere, ou des « mots » qui se suivent dans le Mushaf. `avant` : le verset de la ligne d'avant."""
        sorte, k, i, j = lieu
        if sorte != "mots":
            if f"{k[0]}:{k[1]}" in ENTIERS or avant == (k[0], k[1] - 1):
                return []
            return ["le verset attend celui d'avant (ENTIERS)"] * (rang(W[0]) in SUITE) + ["une parole rapportee : celle de qui ? (ENTIERS)"] * any(os_de(m).lstrip("وف") in PAROLE for m in W)
        N, X, F = [nu(m) for m in W], self.V[k], []
        F += [f"une exception separee de ce qu'elle porte ({m})" for m in N if simple(m) in EXCEPTION]
        F += [f"une condition separee de ce qu'elle porte ({m})" for m in N if simple(m) in CONDITION]
        if any(self.pese(m) and simple(m) not in QUESTION for m in N) and tuple(N) not in PORTE:
            F.append("une negation a relire a la main (PORTE)")
        haut = self.plus_haut(k, i - 1)
        if haut and self.pese(X[i - 2]) and simple(X[i - 2]) not in CELUI_QUI:
            F.append(f"le mot d'avant change le sens ({X[i - 2]})")
        elif haut and tuple(N) not in PORTE | LOIN:
            F.append(f"plus haut dans la phrase, a relire a la main ({' '.join(haut)})")
        if N[-1] in ATTEND:
            F.append(f"le dernier mot attend la suite ({W[-1]})")
        return F


    def fautes_liste(self, W):
        """Des mots qui ne se suivent pas dans le Mushaf : ont-ils l'air d'un verset, avec un mot change, ou un mot saute ? Les mots de trois lettres ou moins ne trompent personne."""
        if not self.proches:
            for k, X in self.V.items():
                for x, y in zip(X, X[1:]):
                    self.proches.setdefault((os_de(x), os_de(y)), (k, f"{x} {y}"))
        F = []
        for a, b in zip(W, W[1:]):
            A, B = os_de(a), os_de(b)
            if min(len(A), len(B)) < 4:
                continue
            F += [f"ressemble a « {t} » ({k[0]}:{k[1]}), avec un mot change" for (x, y), (k, t) in self.proches.items() if ecart(A, x) + ecart(B, y) <= 1]
            for (s, v), i in self.ou.get(a, []):
                suite = [(m, v) for m in self.V[(s, v)][i + 1:]] + [(m, v + 1) for m in self.V.get((s, v + 1), [])]
                F += [f"reprend {s}:{v} en sautant {g} mot{'s' * (g > 1)}" for g, (m, _) in enumerate(suite[:4]) if g and nu(m) == nu(b)]
        return F


def os_de(m):
    """Les lettres d'un mot, sans voyelles ni signes ; toutes les formes de l'alif sont une."""
    return "".join("ا" if c in "أإٱآ" else c for c in m if unicodedata.category(c) == "Lo")


def ecart(a, b):
    """0 si ce sont les memes lettres, 1 si une seule change, manque ou s'ajoute ; 9 sinon."""
    if a == b:
        return 0
    if len(a) == len(b):
        return 1 if sum(x != y for x, y in zip(a, b)) == 1 else 9
    a, b = sorted((a, b), key=len)
    return 1 if len(b) - len(a) == 1 and any(b[:i] + b[i + 1:] == a for i in range(len(b))) else 9


def morceaux(livre, M):
    """[(l'unite, le numero de la ligne, les mots, le lieu, le verset de la ligne d'avant)] : toutes les lignes faites de mots du Mushaf."""
    R, avant = [], None
    for u in json.load(open(os.path.join(ICI, f"{livre}.json"), encoding="utf8"))["unites"]:
        for n, (l, lieu) in enumerate(zip(u["lignes"], M.lieux(u["lignes"])), 1):
            X = l.split(" ")
            W = [x[1:] for x in X]
            if all(x[0] == "=" for x in X) and (len(X) > 1 or lieu and lieu[0] == "verset"):
                R.append((u, n, W, lieu, avant if n > 1 else None))
            avant = lieu[1] if lieu and lieu[0] != "mots" else None
    return R


def controler():
    M, F, sortie, compte = Versets(), [], [], {}
    for livre in LIVRES:
        C, plus_bas, avant_elle = {"verset": 0, "phrase": 0, "mots": 0, "liste": 0}, {}, {}
        compte[livre] = C
        for u, n, W, lieu, avant in morceaux(livre, M):
            if lieu is None:
                C["liste"] += 1  # des mots qui ne se suivent nulle part dans le Mushaf : ce n'est pas un morceau de verset
                F += [f"{livre}, {u['code']} ligne {n}, « {' '.join(W)} » : {f}" for f in M.fautes_liste(W)]
                continue
            sorte, k, i, j = lieu
            C[sorte] += 1
            F += [f"{livre}, {u['code']} ligne {n}, « {' '.join(W)} » ({k[0]}:{k[1]}) : {f}" for f in M.fautes(W, lieu, avant)]
            if sorte != "mots":
                (v, _), m = plus_bas.setdefault((u["seance"], k[0]), ((k[1], i), n))
                if (k[1], i) < plus_bas[u["seance"], k[0]][0]:
                    F.append(f"{livre}, {u['code']} ligne {n} : {k[0]}:{k[1]} se lit apres {k[0]}:{v} (ligne {m}) ; une sourate ne se lit jamais a rebours")
                plus_bas[u["seance"], k[0]] = max(plus_bas[u["seance"], k[0]], ((k[1], i), n))
            k_, voisine = f"{k[0]}:{k[1]}", avant_elle.get((u["seance"], n - 1))
            avant_elle[u["seance"], n] = (k_, W)
            if voisine and (f := voisines(voisine, (k_, W))):
                F.append(f"{livre}, {u['code']} lignes {n - 1} et {n} : {f}")
            if sorte != "mots" and k_ not in MENACE and (mal := FEU & {os_de(m) for m in W}):
                F.append(f"{livre}, {u['code']} ligne {n} : {k_} porte « {' '.join(mal)} » ; une menace ? la classer (MENACE)")
            X = M.V[k]
            sortie.append({"livre": livre, "seance": u["seance"], "code": u["code"], "ligne": n, "mots": " ".join(W), "sorte": sorte, "verset": f"{k[0]}:{k[1]}", "de": i, "a": j, "sur": len(X),
                           "avant": " ".join(X[max(0, i - 4):i - 1]), "apres": " ".join(X[j:j + 3]), **({"porte": (PORTE | LOIN)[tuple(map(nu, W))]} if sorte == "mots" and tuple(map(nu, W)) in PORTE | LOIN else {"porte": ENTIERS[f"{k[0]}:{k[1]}"]} if sorte != "mots" and f"{k[0]}:{k[1]}" in ENTIERS else {})})
    json.dump({"quoi": "Chaque morceau de verset des livres de lecture, ecrit par versets.py : sa sorte, le verset, son premier et son dernier mot (comptes depuis 1), sur combien, et les mots d'avant et d'apres.", "morceaux": sortie},
              open(os.path.join(ICI, "livres/morceaux.json"), "w", encoding="utf8"), ensure_ascii=False, indent=0)
    print("\n".join(F) or "TOUT PASSE")
    for livre, C in compte.items():
        if livre != "lettres" and not sum(C.values()):
            F.append(f"{livre} : aucune ligne relue")
            print(F[-1])
        print(f"{livre} : {C['verset']} versets entiers, {C['phrase']} phrases coupees a un signe d'arret, {C['mots']} groupes de mots pris dans un verset, {C['liste']} lignes de mots qui ne se suivent pas dans le Mushaf")
    return not F


if __name__ == "__main__":
    sys.exit(0 if controler() else 1)
