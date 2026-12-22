"""Les répliques de la leçon 2 (ت ث, avec ب qu'on connaît déjà), en trois tons : enfant, adolescent, adulte.

Une ligne : (nom, qui parle, ce qui se dit et s'écrit, réglages). « | » coupe une réplique en morceaux qu'on joue un par un.
Réglages : s, visage de celui qui parle ; e, visage de celui qui écoute (« surpris points:rire » : au début, puis sur le mot
« points ») ; g, ge, leurs mains ; son, le son que `voix/sons.py` doit entendre ; ar, une parole écrite en arabe sous le français, que la voix ne dit pas ; dit, ce que la voix lit quand ce n'est pas ce qui est écrit.
Une scène se dit d'un seul souffle : c'est ce qui rend les voix vivantes. Les réponses aux erreurs ont donc leur propre scène.

Règle qui ne se discute pas : la voix de synthèse ne prononce jamais l'arabe. Elle dit « b », « t », jamais la lettre ث.
« three » ne se dit QUE dans un compte en anglais (« One, two… three ! ») : dans une phrase française, la voix dit « tri », et l'élève
apprendrait le mauvais son. Après chaque prise : `voix/sons.py` vérifie que le son est bien là, sinon on refait. « Louange à Allah » et « Qu'Allah te fasse miséricorde » se disent en français, l'arabe s'écrit (Al-Boukhari 6224).
`python3 repliques.py` écrit `repliques.json`, seul fichier lu par les voix et par la page.
"""
import json, os

SCENES = {
    # ───────────── Enfant : les points se sont envolés ─────────────
    "e1": [
        ("e01", "k", "Te revoilà ! On t'attendait.", dict(s="enthousiaste", e="sourire")),
        ("e02", "b", "La dernière fois, une lettre faisait b. Tu la retrouves ?", dict(s="invite")),
        ("e03", "k", "Oui ! C'est elle : un bateau, avec un point dessous.", dict(s="enthousiaste", e="sourire")),
        ("e04", "b", "Aujourd'hui, je t'amène ses deux sœurs. Regarde comme elles sont belles !", dict(s="enthousiaste", g="ouvertes")),
        ("e05", "b", "Elles sont… ah… ah… atchoum !", dict(s="surpris atchoum:gene", e="tendre atchoum:surpris")),
        ("e06", "b", "Louange à Allah.", dict(s="tendre", e="tendre", g="coeur", ar="الْحَمْدُ لِلَّهِ")),
        ("e07", "k", "Qu'Allah te fasse miséricorde ! Mais, Bilal… les points ! Ils se sont envolés !", dict(s="tendre points:surpris", e="tendre points:gene", ar="يَرْحَمُكَ اللَّهُ")),
        ("e08", "b", "Oups. Et maintenant, laquelle est laquelle ?", dict(s="gene", e="reflexion", g="haussement")),
        ("e09", "k", "Sans leurs points, elles sont toutes pareilles !", dict(s="surpris", e="surpris")),
        ("e10", "b", "Il faut les remettre. Tu nous aides ?", dict(s="invite", e="sourire")),
    ],
    "e2": [
        ("e11", "k", "Pour la première, un seul point. Il sait nager : mets-le dessous !", dict(s="sourire")),
        ("e12", "b", "Un point dessous, c'est un b. B, comme bateau !", dict(s="enthousiaste", e="sourire")),
        ("e13", "k", "À la deuxième ! Deux points, bien au sec : mets-les dessus.", dict(s="sourire")),
        ("e14", "b", "Un… | et deux ! | On dirait deux têtes qui dépassent !", dict(s="amuse", e="sourire")),
        ("e15", "k", "C'est un t ! T, comme tête !", dict(s="rire", e="amuse")),
        ("e16", "b", "Et la dernière : trois points dessus. On les compte en anglais, d'accord ?", dict(s="invite")),
        ("e17", "b", "One… | two… | three !", dict(son="θ", s="enthousiaste", e="sourire")),
        ("e18", "k", "Écoute bien ce mot : il commence par le son de cette lettre !", dict(s="enthousiaste", g="index")),
    ],
    "e3": [
        ("e20", "b", "Dessous ? Attention, il va couler !", dict(s="surpris", e="amuse")),
        ("e21", "k", "Dessus ? Mais non, celui-là adore nager. Mets-le dessous !", dict(s="amuse", e="amuse")),
        ("e22", "b", "Il y en a un de trop. Enlève-le !", dict(s="invite")),
        ("e23", "k", "Presque ! On compte encore, tous les deux ?", dict(s="tendre")),
        ("e24", "b", "Pas celle-là. Cherche le bateau, avec un point dessous.", dict(s="tendre")),
        ("e25", "k", "Regarde bien ses points : dessus, ou dessous ?", dict(s="invite")),
        ("e26", "b", "Compte-les : un, deux, ou trois ?", dict(s="invite", g="index")),
    ],
    "e4": [
        ("e30", "k", "Et maintenant, on les fabrique avec la bouche !", dict(s="enthousiaste", e="sourire")),
        ("e31", "b", "Pour b, ferme tes deux lèvres, comme un poisson.", dict(s="amuse", e="sourire")),
        ("e32", "k", "Pour t, colle ta langue derrière tes dents du haut.", dict(s="sourire")),
        ("e33", "b", "Et pour la dernière… sors un petit bout de langue !", dict(s="amuse", e="tendre langue:surpris")),
        ("e34", "k", "Bilal ! On ne tire pas la langue !", dict(s="surpris", e="amuse")),
        ("e35", "b", "Pour cette lettre, on a le droit !", dict(s="rire", e="amuse", g="haussement")),
        ("e36", "k", "C'est vrai. La langue entre les dents, et tu souffles doucement. À toi !", dict(s="amuse toi:invite")),
        ("e37", "b", "Moi, je ne te la dis pas : je suis un dessin !", dict(s="amuse", e="sourire", g="coeur")),
        ("e38", "k", "Le vrai son, c'est une vraie voix qui te l'apprendra.", dict(s="tendre", e="tendre")),
    ],
    "e5": [
        ("e40", "b", "À moi ! Je fais un t. Un point, deux points… et voilà !", dict(s="enthousiaste", e="tendre voila:reflexion")),
        ("e41", "k", "Et toi, qu'est-ce que tu en penses ?", dict(s="invite", e="sourire")),
        ("e42", "b", "Ah, dessus ! Les têtes au sec. Merci !", dict(s="surpris tetes:rire", e="sourire")),
        ("e43", "k", "À mon tour. Trois points dessus : c'est la troisième sœur !", dict(s="sourire")),
        ("e44", "b", "Alors ? Elle s'est trompée ?", dict(s="invite", e="reflexion")),
        ("e45", "k", "C'est juste ! Merci de me faire confiance.", dict(s="sourire", e="amuse", g="coeur")),
        ("e47", "b", "Encore moi ! Un b : un point dessus, et voilà.", dict(s="enthousiaste", e="tendre voila:gene")),
        ("e48", "k", "Bilal… tu le fais exprès ?", dict(s="amuse", e="gene")),
        ("e49", "b", "Un petit peu. Merci, chef !", dict(s="rire", e="amuse")),
        ("e50", "k", "Bien vu ! Alors montre-lui : déplace ses points.", dict(s="enthousiaste", e="gene")),
        ("e51", "b", "Tu vois ? … Euh, attends. Ils sont où, mes points ?", dict(s="sourire attends:reflexion", e="amuse")),
        ("e46", "k", "Recompte : un, deux, trois. Eh oui, c'est juste !", dict(s="tendre oui:sourire", g="index")),
    ],
    "e6": [
        ("e60", "k", "Le soir tombe, les bateaux rentrent au port. Range chacun chez lui !", dict(s="tendre", e="sourire")),
        ("e61", "b", "Oui, bien vu ! | C'est ça ! | Encore un ! | Et hop, au port !", dict(s="enthousiaste", e="sourire")),
        ("e62", "k", "Bravo ! | Exactement ! | Tu as l'œil !", dict(s="enthousiaste", e="sourire")),
        ("e63", "b", "Tout le monde est rentré, et personne n'a coulé !", dict(s="rire", e="rire")),
        ("e70", "k", "À toi d'en dessiner une. Pose ton doigt à droite, et glisse !", dict(s="invite")),
        ("e71", "b", "Oh, le beau bateau ! Et maintenant, ses points. C'est toi qui choisis !", dict(s="surpris bateau:enthousiaste", e="sourire")),
        ("e72", "k", "Un b ! | Un t ! | La troisième sœur !", dict(s="enthousiaste", e="sourire")),
        ("e73", "b", "On part de la droite, et on suit le bateau.", dict(s="tendre")),
    ],
    "e8": [
        ("e80", "k", "Et maintenant, un vrai mot du Coran. Nos trois sœurs y sont !", dict(s="tendre", e="tendre")),
        ("e81", "b", "Elles se donnent la main. Trouve d'abord celle qui a trois points.", dict(s="tendre", e="tendre")),
        ("e82", "k", "Oui ! Et celle qui a un point dessous ?", dict(s="sourire", e="tendre")),
        ("e83", "b", "Il en reste une. Deux points dessus !", dict(s="sourire", e="tendre")),
        ("e84", "k", "Toutes les trois, dans un seul mot ! Ce mot veut dire : rendre solide.", dict(s="sourire mot:touche", e="touche")),
        ("e85", "b", "Celle-là a deux points… dessous ! On la rencontrera plus tard.", dict(s="invite", e="tendre")),
        ("e86", "k", "Avant, tu voyais des dessins. Maintenant, tu lis trois lettres.", dict(s="touche lis:sourire", e="sourire", g="ouvertes")),
        ("e87", "b", "La prochaine fois, une lettre… qui a avalé son point !", dict(s="invite avale:surpris", e="tendre avale:surpris")),
        ("e88", "k", "Comment ça, avalé ?", dict(s="surpris", e="amuse")),
        ("e89", "b", "Avalé ! Tu verras bien.", dict(s="rire", e="amuse")),
    ],
    # ───────────── Adolescent : le défi ─────────────
    "a1": [
        ("a01", "k", "Échauffement. Une seule de ces lettres fait b. Laquelle ?", dict(s="invite", e="sourire")),
        ("a02", "b", "Facile. On passe aux choses sérieuses.", dict(s="amuse", e="sourire")),
        ("a03", "k", "Voici ses deux sœurs. Tu as cinq secondes pour les retenir.", dict(s="invite")),
        ("a04", "b", "Cinq secondes ? Moi, il m'a fallu une semaine.", dict(s="surpris semaine:gene", e="amuse")),
        ("a05", "k", "Stop. J'enlève les points.", dict(s="amuse", e="surpris")),
        ("a06", "b", "Hé ! Mais… c'est trois fois le même dessin !", dict(s="surpris", e="sourire")),
        ("a07", "k", "Exactement. Remets-les, de mémoire.", dict(s="invite", e="tendre")),
        ("a08", "b", "Un dessous : b, comme bateau.", dict(s="sourire", e="sourire")),
        ("a09", "k", "Deux dessus : t, comme deux têtes.", dict(s="sourire", e="amuse")),
        ("a10", "b", "Trois dessus. One, two… three !", dict(son="θ", s="sourire three:enthousiaste", e="tendre three:sourire")),
        ("a11", "k", "Ce mot commence par le son de la lettre. Voilà, c'est dans ta tête.", dict(s="sourire", e="sourire", g="index")),
    ],
    "a2": [
        ("a12", "b", "Le bon nombre, mais pas la bonne place.", dict(s="tendre")),
        ("a13", "k", "La bonne place, mais pas le bon nombre.", dict(s="tendre")),
        ("a14", "b", "Pas celle-là. Un seul point, en dessous.", dict(s="tendre")),
        ("a15", "k", "Le piège, c'est la troisième. Beaucoup disent s à la place.", dict(s="invite", e="tendre")),
        ("a16", "b", "Ou t. Ou un mélange des deux, les jours de fatigue.", dict(s="gene", e="amuse")),
        ("a17", "k", "Prends la langue avec ton doigt. Derrière les dents, c'est t.", dict(s="sourire")),
        ("a18", "b", "Pousse encore. Entre les dents… et la voilà !", dict(s="sourire voila:enthousiaste", e="sourire")),
        ("a19", "k", "Et en vrai, ça donne quoi ? Montre-nous, Bilal.", dict(s="invite", e="surpris")),
        ("a20", "b", "Comme ça. La langue entre les dents, et je souffle.", dict(s="sourire", e="amuse")),
        ("a21", "k", "C'est ton meilleur profil.", dict(s="amuse", e="gene")),
        ("a22", "b", "À toi. Mets ta main devant ta bouche : tu dois sentir l'air.", dict(s="amuse toi:invite", e="sourire")),
        ("a23", "k", "Et pour le vrai son, il faut une vraie voix. Nous, on est des dessins.", dict(s="tendre", e="sourire")),
    ],
    "a3": [
        ("a30", "b", "J'ai recopié six lettres. Zéro faute. Vérifie, si tu veux.", dict(s="amuse", e="tendre faute:reflexion")),
        ("a31", "k", "Moi, j'en vois deux. Et toi ?", dict(s="invite", e="surpris")),
        ("a32", "b", "Celle-là ? Mais non… Ah, si.", dict(s="surpris si:gene", e="amuse")),
        ("a33", "k", "Et de deux. Belle confiance, Bilal.", dict(s="amuse", e="gene")),
        ("a34", "b", "Bon. Revanche ! Dix lettres, toi contre moi.", dict(s="reflexion revanche:enthousiaste", e="amuse")),
        ("a35", "k", "Le premier qui finit. Attention… partez !", dict(s="sourire partez:enthousiaste", e="sourire")),
        ("a36", "b", "Aïe, mon doigt a glissé !", dict(s="gene", e="amuse")),
        ("a37", "k", "Non, celle-là est juste. Recompte ses points.", dict(s="tendre")),
        ("a38", "b", "Quoi ? Déjà fini ?", dict(s="surpris", e="rire")),
        ("a39", "k", "Et il s'entraînait depuis hier.", dict(s="amuse", e="gene")),
        ("a40", "b", "Gagné ! De justesse, mais gagné. On recommence ?", dict(s="rire recommence:invite", e="sourire")),
    ],
    "a4": [
        ("a50", "k", "Maintenant, écris-la. Un seul trait, de droite à gauche.", dict(s="sourire")),
        ("a51", "b", "Propre. Pose les points : c'est toi qui choisis la lettre.", dict(s="enthousiaste", e="sourire")),
        ("a52", "k", "Et maintenant, une enquête. Voici la Fatiha.", dict(s="tendre", e="tendre")),
        ("a53", "k", "Une de nos trois lettres n'y est jamais. Laquelle ?", dict(s="tendre", e="reflexion")),
        ("a54", "b", "Je la récite tous les jours, et je n'ai jamais fait attention !", dict(s="touche", e="tendre")),
        ("a55", "k", "Exact. Pas une seule fois, dans toute la Fatiha.", dict(s="tendre", e="touche")),
        ("a56", "b", "Cherche bien : celle-là y est.", dict(s="tendre", e="tendre")),
        ("a57", "k", "Mais ici, elles y sont toutes les trois. Un seul mot du Coran. Trouve-les.", dict(s="tendre", e="tendre")),
        ("a58", "b", "Les trois d'un coup ! Et ce mot, il veut dire quoi ?", dict(s="sourire mot:tendre", e="tendre")),
        ("a59", "k", "Rendre solide. Affermir.", dict(s="touche", e="touche")),
        ("a60", "b", "Prochaine leçon : une lettre qui a avalé son point.", dict(s="invite", e="amuse")),
        ("a61", "k", "Et sa jumelle, qui n'en a aucun. Repose tes yeux.", dict(s="amuse", e="sourire")),
    ],
    # ───────────── Adulte : droit au but ─────────────
    "d1": [
        ("d01", "b", "Bon retour parmi nous. Une question, pour commencer : laquelle se lit b ?", dict(s="sourire question:invite", e="sourire")),
        ("d02", "k", "C'est bien elle. Un point, en dessous.", dict(s="sourire", e="sourire")),
        ("d03", "b", "Voici ses deux sœurs. Touchez ce qui ne change pas.", dict(s="invite")),
        ("d04", "k", "La forme ! C'est trois fois la même.", dict(s="enthousiaste", e="sourire")),
        ("d05", "b", "Tout se joue donc dans les points. Je les enlève… à vous de les remettre.", dict(s="tendre vous:invite", e="tendre")),
        ("d06", "k", "Un dessous : b, comme bateau.", dict(s="sourire", e="sourire")),
        ("d07", "b", "Deux dessus : t, comme deux têtes.", dict(s="sourire", e="amuse")),
        ("d08", "k", "Trois dessus. Et là, une astuce : comptez-les en anglais.", dict(s="invite", e="tendre")),
        ("d09", "b", "One, two… three ! Ce dernier mot commence justement par le son de cette lettre.", dict(son="θ", s="sourire", e="surpris")),
        ("d10", "k", "Vingt ans que je cherchais un moyen de m'en souvenir !", dict(s="rire", e="amuse")),
    ],
    "d2": [
        ("d11", "b", "Les points, eux, changent. Regardez plutôt la forme.", dict(s="tendre")),
        ("d12", "k", "Le nombre est bon. Vérifiez la place.", dict(s="tendre")),
        ("d13", "b", "La place est bonne. Vérifiez le nombre.", dict(s="tendre")),
        ("d14", "k", "Pas celle-ci. Cherchez un point, en dessous.", dict(s="tendre")),
        ("d15", "b", "Passons à la bouche. Ce troisième son n'existe pas en français.", dict(s="tendre", e="tendre")),
        ("d16", "k", "Alors, souvent, on dit s à la place. Et ce n'est plus la même lettre.", dict(s="gene lettre:touche", e="tendre")),
        ("d17", "b", "Posez le doigt sur la langue. Derrière les dents, c'est t.", dict(s="invite")),
        ("d18", "k", "Avancez-la encore un peu… entre les dents. Voilà.", dict(s="sourire", e="sourire")),
        ("d19", "b", "Le bout dépasse à peine, et l'air passe doucement.", dict(s="tendre", e="tendre")),
        ("d20", "k", "On se sent un peu ridicule, au début…", dict(s="gene", e="amuse")),
        ("d21", "b", "C'est bon signe : la langue est au bon endroit !", dict(s="rire", e="rire")),
        ("d22", "k", "Essayez, la main devant la bouche. Vous devez sentir l'air.", dict(s="invite", e="sourire")),
        ("d23", "b", "Nous, nous sommes des dessins. Le vrai son, c'est une vraie voix qui vous l'apprendra.", dict(s="tendre", e="tendre", g="coeur")),
    ],
    "d3": [
        ("d30", "b", "J'ai préparé six lettres pour vous. Un peu vite, je l'avoue.", dict(s="sourire vite:gene", e="tendre vite:amuse")),
        ("d31", "k", "Deux d'entre elles portent le mauvais nom. Lesquelles ?", dict(s="invite", e="gene")),
        ("d32", "b", "En effet. Je vous l'avais dit : un peu vite.", dict(s="gene", e="amuse")),
        ("d33", "k", "Et la deuxième ! Rien ne vous échappe.", dict(s="enthousiaste", e="amuse")),
        ("d34", "b", "Celle-ci est juste. Comptez encore.", dict(s="tendre")),
        ("d35", "k", "À vous, maintenant. Neuf lettres, à votre rythme.", dict(s="invite", e="sourire")),
        ("d36", "b", "Oui, exact. | C'est cela. | Très bien. | Parfait.", dict(s="sourire", e="sourire")),
        ("d37", "k", "Regardez la place, puis le nombre.", dict(s="tendre")),
        ("d38", "b", "Vous voyez ? L'œil s'habitue vite.", dict(s="sourire", e="sourire")),
        ("d39", "k", "Écrivez-la du doigt. En arabe, on part de la droite.", dict(s="invite")),
        ("d40", "b", "C'est une belle ligne. Posez les points que vous voulez.", dict(s="sourire", e="sourire")),
    ],
    "d4": [
        ("d50", "k", "Voici la Fatiha, que vous récitez à chaque prière.", dict(s="tendre", e="tendre")),
        ("d51", "b", "Deux de nos trois lettres s'y trouvent. L'une n'y est jamais. Laquelle ?", dict(s="tendre", e="tendre")),
        ("d52", "k", "C'est cela. Trois points : pas une seule fois.", dict(s="sourire", e="touche")),
        ("d53", "b", "Celle-là, vous la récitez. Regardez ici.", dict(s="tendre", e="tendre")),
        ("d54", "k", "Mais dans ce mot du Coran, elles sont réunies toutes les trois.", dict(s="tendre", e="tendre")),
        ("d55", "b", "Retrouvez-les. Elles se donnent la main, et gardent leurs points.", dict(s="tendre", e="tendre")),
        ("d56", "k", "Ce mot veut dire : affermir, rendre solide.", dict(s="touche", e="touche")),
        ("d57", "b", "Une forme, trois lettres. Vous les reconnaîtrez à chaque page, maintenant.", dict(s="sourire", e="sourire")),
        ("d58", "k", "La prochaine fois : une lettre qui a avalé son point.", dict(s="invite", e="amuse")),
        ("d59", "b", "Cela arrive à des lettres très bien.", dict(s="amuse", e="rire")),
    ],
}
TONS = {"enfant": ["e1", "e2", "e3", "e4", "e5", "e6", "e8"], "adolescent": ["a1", "a2", "a3", "a4"], "adulte": ["d1", "d2", "d3", "d4"]}


def dit(t):
    """Ce que la voix lit : sans les barres de coupe."""
    return " ".join(t.replace("|", " ").split())


if __name__ == "__main__":
    out = {"tons": TONS, "scenes": {}}
    vus = set()
    for s, L in SCENES.items():
        out["scenes"][s] = []
        for nom, qui, texte, r in L:
            assert nom not in vus, nom; vus.add(nom)
            o = {"id": nom, "qui": qui, "texte": " ".join(texte.split())}
            if "|" in texte: o["dit"] = dit(texte)
            o.update(r); out["scenes"][s].append(o)
    p = os.path.join(os.path.dirname(os.path.abspath(__file__)), "repliques.json")
    json.dump(out, open(p, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    n = {t: sum(len(out["scenes"][s]) for s in S) for t, S in TONS.items()}
    m = {t: sum(len(dit(l["texte"]).split()) for s in S for l in out["scenes"][s]) for t, S in TONS.items()}
    print("REPLIQUES", n, "mots", m)
