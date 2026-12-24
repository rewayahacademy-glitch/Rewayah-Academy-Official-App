"""La prière, une unité, pour débuter : à chaque position une seule parole (directeur, 22/12/2026 : « tu cherches à simplifier pour les
débutants »). Le déroulé est celui du cheikh Ibn Baz (binbaz.org.sa, livret « La description de la prière du Prophète ﷺ », lue en entier le 22/12/2026) : mains sur la poitrine,
la droite sur la gauche ; dos et tête au même niveau dans l'inclinaison ; sept appuis dans la prosternation (Boukhari 812) ; « le
serviteur est le plus près de son Seigneur quand il se prosterne » (Mouslim 482) ; deux saluts.
Aucune plaisanterie pendant les positions : elles sont avant et après. Les paroles en arabe s'écrivent et attendent le lecteur."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../voix"))
from ecrire import ecrire

SCENES = {
    # ───────────── Enfant ─────────────
    "pe0": [
        ("pe01", "k", "Aujourd'hui, Bilal, c'est notre élève qui te guide. Pose ton doigt, et glisse : il bouge avec toi !", dict(s="enthousiaste", e="surpris")),
        ("pe02", "b", "Je suis prêt. Et je ne dis plus un mot.", dict(s="sourire", e="interroge")),
        ("pe03", "k", "Toi ? Plus un mot ?", dict(s="complice", e="gene", vif=1)),
        ("pe04", "b", "Dans la prière, on ne bavarde pas. Même moi.", dict(s="tendre", e="touche", g="coeur", vif=1)),
    ],
    "pe1": [
        ("pe05", "k", "Debout, tourné vers la Kaaba. On lève les mains, et on dit : Allah est le plus grand.", dict(s="grave", e="grave")),
        ("pe06", "k", "La main droite sur la gauche, sur la poitrine. Et on récite la Fatiha.", dict(s="grave", e="grave")),
        ("pe10", "k", "On s'incline. Le dos bien droit, les mains sur les genoux.", dict(s="grave", e="grave")),
        ("pe11", "k", "On dit trois fois : gloire à mon Seigneur, le Très Grand.", dict(s="grave", e="grave")),
        ("pe13", "k", "On se relève, et on reste bien droit. Sans se presser.", dict(s="grave", e="grave")),
        ("pe14", "k", "On dit : notre Seigneur, à toi la louange.", dict(s="grave", e="grave")),
    ],
    "pe2": [
        ("pe20", "k", "On se prosterne. Sept parties du corps touchent le sol. Tu les trouves ?", dict(s="tendre", e="grave")),
        ("pe21", "k", "Le front, avec le nez. | Les deux mains. | Les deux genoux. | Le bout des deux pieds.", dict(s="tendre", e="grave")),
        ("pe22", "k", "C'est là qu'on est le plus près d'Allah.", dict(s="touche", e="touche")),
        ("pe23", "k", "On dit trois fois : gloire à mon Seigneur, le Très Haut.", dict(s="grave", e="grave")),
        ("pe24", "k", "On s'assoit, bien calme. On dit : Seigneur, pardonne-moi.", dict(s="grave", e="grave")),
        ("pe25", "k", "Et on se prosterne encore une fois, pareil.", dict(s="grave", e="grave")),
        ("pe30", "k", "À la fin, on tourne la tête à droite, puis à gauche. C'est le salut.", dict(s="grave", e="grave")),
    ],
    "pe3": [
        ("pe31", "b", "Alors ? J'ai bien suivi ?", dict(s="invite", e="sourire")),
        ("pe32", "k", "Très bien ! Et tu n'as pas parlé une seule fois. C'est un record.", dict(s="complice", e="gene", vif=1)),
        ("pe33", "b", "C'était le plus difficile.", dict(s="gene", e="rire", vif=1)),
        ("pe34", "k", "À toi, maintenant : remets les gestes dans l'ordre. C'est toi le guide !", dict(s="invite", e="sourire")),
        ("pe35", "b", "Attends… après, je fais quoi ?", dict(s="reflexion", e="tendre")),
        ("pe36", "k", "Presque. Regarde ce qui vient juste avant.", dict(s="tendre", e="tendre")),
        ("pe38", "k", "Ce soir, montre-le à quelqu'un chez toi.", dict(s="enthousiaste", e="sourire")),
        ("pe39", "b", "Et moi, j'ai le droit de reparler ?", dict(s="invite", e="rire", vif=1)),
    ],
    "pe4": [
        ("pe37", "k", "Oui. | C'est ça. | Doucement. | Voilà.", dict(s="tendre", e="grave")),
        ("pe12", "k", "Encore un peu. Son dos doit être tout plat.", dict(s="tendre", e="grave")),
        ("pe15", "k", "Pas encore. On attend qu'il soit bien droit.", dict(s="tendre", e="grave")),
    ],
    # ───────────── Adolescent ─────────────
    "pa1": [
        ("pa01", "k", "Défi : guide Bilal, de la première position à la dernière. Sans te tromper.", dict(s="invite", e="surpris")),
        ("pa02", "b", "Et moi, je me tais. C'est mon défi à moi.", dict(s="complice", e="amuse", vif=1)),
        ("pa03", "k", "Debout. Les mains se lèvent, puis se posent sur la poitrine, la droite sur la gauche.", dict(s="grave", e="grave")),
        ("pa04", "k", "On s'incline : le dos plat, et la tête au même niveau que le dos.", dict(s="grave", e="grave")),
        ("pa05", "k", "On se redresse, et on attend. Chaque os doit retrouver sa place.", dict(s="grave", e="grave")),
        ("pa06", "k", "On se prosterne. Sept appuis. Trouve-les tous.", dict(s="tendre", e="grave")),
        ("pa07", "k", "On s'assoit, un instant de calme. Puis on se prosterne encore.", dict(s="grave", e="grave")),
        ("pa08", "k", "Et le salut : à droite, puis à gauche.", dict(s="grave", e="grave")),
    ],
    "pa2": [
        ("pa10", "b", "Verdict ?", dict(s="invite", e="reflexion")),
        ("pa11", "k", "Propre. Et silencieux, pour une fois.", dict(s="complice", e="gene", vif=1)),
        ("pa12", "b", "J'ai eu envie de parler au moins six fois.", dict(s="gene", e="rire", vif=1)),
        ("pa13", "k", "Maintenant, l'ordre complet. De mémoire.", dict(s="invite", e="sourire")),
        ("pa14", "b", "Presque. Et juste avant ?", dict(s="reflexion", e="tendre")),
        ("pa15", "k", "Sans une faute. Tu peux l'apprendre à quelqu'un.", dict(s="enthousiaste", e="sourire")),
        ("pa16", "k", "Plus bas. | Voilà. | C'est ça. | Doucement.", dict(s="tendre", e="tendre")),
    ],
    # ───────────── Adulte ─────────────
    "pd1": [
        ("pd01", "k", "Voici une unité de prière, geste par geste. Glissez le doigt : Bilal vous suit.", dict(s="invite", e="tendre")),
        ("pd02", "b", "Et je garde le silence. Dans la prière, c'est la règle.", dict(s="tendre", e="sourire")),
        ("pd03", "k", "Debout, face à la Kaaba. Les mains se lèvent, puis la droite se pose sur la gauche, sur la poitrine.", dict(s="grave", e="grave")),
        ("pd04", "k", "On s'incline : le dos plat, les mains sur les genoux, sans se presser.", dict(s="grave", e="grave")),
        ("pd05", "k", "On se redresse, et on attend que chaque os retrouve sa place.", dict(s="grave", e="grave")),
        ("pd06", "k", "On se prosterne, sur sept appuis. Touchez-les.", dict(s="tendre", e="grave")),
        ("pd07", "k", "On s'assoit, on demande pardon, et l'on se prosterne une seconde fois.", dict(s="grave", e="grave")),
        ("pd08", "k", "Et pour finir, le salut : à droite, puis à gauche.", dict(s="grave", e="grave")),
    ],
    "pd2": [
        ("pd10", "b", "On croit souvent qu'il faut tout savoir pour commencer.", dict(s="tendre", e="tendre")),
        ("pd11", "k", "Non. Pour débuter, une seule parole à chaque position. C'est déjà beaucoup.", dict(s="sourire", e="tendre")),
        ("pd12", "b", "Et surtout, ne pas courir.", dict(s="sourire", e="sourire")),
        ("pd13", "k", "C'est tout le secret, Bilal : la tranquillité.", dict(s="tendre", e="touche", vif=1)),
        ("pd14", "k", "Remettez les positions dans l'ordre.", dict(s="invite", e="sourire")),
        ("pd15", "b", "Presque. Que fait-on juste avant ?", dict(s="reflexion", e="tendre")),
        ("pd16", "k", "C'est exact. Vous pouvez suivre la prochaine prière.", dict(s="enthousiaste", e="sourire")),
        ("pd17", "k", "Oui. | Encore un peu. | C'est cela. | Doucement.", dict(s="tendre", e="tendre")),
    ],
}
TONS = {"enfant": ["pe0", "pe1", "pe2", "pe3", "pe4"], "adolescent": ["pa1", "pa2"], "adulte": ["pd1", "pd2"]}
if __name__ == "__main__": ecrire(SCENES, TONS, __file__)
