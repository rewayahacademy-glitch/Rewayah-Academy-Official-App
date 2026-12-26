"""Les ablutions, en trois tons. Le déroulé est celui du cheikh Ibn Baz (Majmû' Fatâwâ, t. 11, p. 22, lu le 22/12/2026) : au nom d'Allah,
les mains trois fois, la bouche et le nez trois fois, le visage trois fois, les bras coude compris (droit puis gauche) trois fois, la tête
et les oreilles une fois, les pieds chevilles comprises (droit puis gauche) trois fois. Une fois suffit si l'eau est passée partout.
Les paroles en arabe s'écrivent et attendent le lecteur."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../voix"))
from ecrire import ecrire

SCENES = {
    # ───────────── Enfant ─────────────
    "we0": [
        ("we01", "b", "C'est bientôt l'heure de la prière. Je vais faire mes ablutions. Tu viens m'aider ?", dict(s="invite", e="sourire")),
        ("we02", "k", "Quatre missions : le bon ordre, le bon nombre, aucun endroit sec… et les paroles.", dict(s="enthousiaste", e="interroge", g="index")),
        ("we03", "b", "Aucun endroit sec ? Facile ! Je saute dans la rivière !", dict(s="enthousiaste", e="surpris", g="ouvertes", vif=1)),
        ("we04", "k", "Non, Bilal. Doucement, et dans l'ordre.", dict(s="complice", e="gene", vif=1)),
        ("we05", "k", "D'abord, l'intention. Elle est où, l'intention ? Touche !", dict(s="invite", e="tendre")),
        ("we06", "b", "Dans mon cœur ! C'est lui qui décide, sans faire de bruit.", dict(s="tendre", e="tendre", g="coeur")),
        ("we08", "k", "Ensuite, on dit : au nom d'Allah. En arabe, comme le lecteur.", dict(s="tendre", e="tendre")),
    ],
    "we1": [
        ("we10", "b", "Les mains, d'abord. Frotte-les avec ton doigt !", dict(s="enthousiaste", e="sourire", g="ouvertes")),
        ("we11", "b", "Brrr, elle est froide !", dict(s="surpris", e="amuse", vif=1)),
        ("we12", "k", "Jusqu'aux poignets. Et on recommence : trois fois.", dict(s="sourire", e="tendre")),
        ("we13", "b", "Une ! | Deux ! | Et trois !", dict(s="enthousiaste", e="sourire")),
        ("we14", "k", "Une fois. | Deux fois. | Trois fois : c'est complet !", dict(s="sourire", e="sourire")),
        ("we15", "k", "Bilal, ferme un peu le robinet. On ne gaspille pas l'eau, même pour les ablutions.", dict(s="complice", e="gene")),
        ("we16", "b", "Oups. Voilà : un petit filet, ça suffit.", dict(s="gene voila:sourire", e="sourire", vif=1)),
        ("we17", "b", "Il y a de l'eau partout… Surtout, ne dis rien à Khadija.", dict(s="gene", e="complice")),
        ("we18", "k", "J'ai tout entendu, Bilal.", dict(s="complice", e="gene", vif=1)),
    ],
    "we2": [
        ("we20", "k", "Un peu d'eau dans la bouche. Fais-la tourner avec ton doigt !", dict(s="invite", e="sourire")),
        ("we21", "b", "Et hop, je la recrache… pas sur toi, promis !", dict(s="amuse", e="surpris")),
        ("we22", "k", "Puis le nez. On aspire un peu d'eau, et on souffle.", dict(s="sourire", e="tendre")),
        ("we23", "b", "Ah… ah… Non. C'est bon. J'ai failli éternuer.", dict(s="surpris bon:gene", e="surpris bon:amuse")),
        ("we24", "k", "Ouf ! La dernière fois, tous les points se sont envolés.", dict(s="amuse", e="gene", vif=1)),
    ],
    "we3": [
        ("we30", "k", "Le visage ! Mais d'abord, Bilal… tes lunettes.", dict(s="complice", e="surpris")),
        ("we31", "b", "Oh ! Je me disais bien que l'eau était floue.", dict(s="gene", e="rire", vif=1)),
        ("we32", "k", "Du haut du front jusqu'au menton, et d'une oreille à l'autre.", dict(s="sourire", e="tendre")),
        ("we33", "b", "Et là, sur le côté ? C'est encore tout sec !", dict(s="interroge", e="sourire")),
        ("we34", "b", "Khadija ? Tu es où ? Sans mes lunettes, je ne vois plus rien.", dict(s="gene", e="amuse")),
        ("we35", "k", "Juste à côté de toi, Bilal.", dict(s="rire", e="surpris", vif=1)),
    ],
    "we4": [
        ("we40", "k", "Le bras droit d'abord. De la main… jusqu'au coude.", dict(s="sourire", e="tendre")),
        ("we41", "b", "Hé, ne t'arrête pas ! Et mon coude ?", dict(s="surpris", e="amuse")),
        ("we42", "k", "Le coude aussi ! Il fait partie du bras.", dict(s="sourire", e="sourire", g="index", vif=1)),
        ("we43", "k", "Puis le bras gauche, pareil.", dict(s="sourire", e="tendre")),
        ("we44", "b", "Toujours la droite en premier. Même quand je mets mes chaussures !", dict(s="enthousiaste", e="sourire")),
    ],
    "we5": [
        ("we50", "k", "La tête, maintenant : une seule fois ! On part du front, on va jusqu'à la nuque… et on revient.", dict(s="sourire", e="tendre", g="index")),
        ("we51", "b", "J'ai dit une seule fois ! Tu vas me décoiffer.", dict(s="surpris", e="amuse", vif=1)),
        ("we52", "k", "Avec quels cheveux, Bilal ?", dict(s="complice", e="gene", vif=1)),
        ("we53", "k", "Et les oreilles, avec les doigts mouillés : dedans, et derrière.", dict(s="sourire", e="tendre")),
    ],
    "we6": [
        ("we60", "k", "Et pour finir, les pieds. Le droit, puis le gauche, jusqu'à la cheville.", dict(s="sourire", e="tendre")),
        ("we61", "b", "Hi hi hi ! Arrête, ça chatouille !", dict(s="rire", e="rire")),
        ("we62", "k", "Attention, il reste un endroit sec. Tu le trouves ?", dict(s="invite", e="surpris")),
        ("we63", "b", "Mon talon ! C'est toujours lui qu'on oublie.", dict(s="surpris", e="sourire", vif=1)),
    ],
    "we7": [
        ("we70", "k", "C'est fini ! On dit l'attestation, comme le lecteur.", dict(s="tendre", e="tendre")),
        ("we71", "b", "Maintenant, remets mes ablutions dans l'ordre. Moi, j'ai tout mélangé.", dict(s="gene", e="amuse", g="haussement")),
        ("we72", "b", "Les pieds en premier ? Non : les pieds attendent la fin !", dict(s="surpris", e="amuse")),
        ("we73", "k", "Presque. Qu'est-ce qui vient juste avant ?", dict(s="tendre", e="tendre")),
        ("we74", "b", "Et voilà, tout est dans l'ordre. Merci, chef !", dict(s="enthousiaste", e="sourire")),
        ("we76", "k", "Tu sais faire les ablutions. Montre-les à quelqu'un chez toi !", dict(s="enthousiaste", e="sourire", g="ouvertes")),
    ],
    # Une comptine parlée, sans musique : elle suit le doigt, geste après geste.
    "we8": [
        ("we80", "b", "Les mains, la bouche, le nez !", dict(s="enthousiaste", e="sourire")),
        ("we81", "k", "Le visage et les deux bras !", dict(s="enthousiaste", e="sourire")),
        ("we82", "b", "La tête, une fois, et les oreilles !", dict(s="enthousiaste", e="sourire")),
        ("we83", "k", "Et les pieds, jusqu'à la cheville !", dict(s="enthousiaste", e="rire")),
    ],
    "we9": [
        ("we90", "k", "Oui ! | Exactement ! | Encore un peu ! | C'est ça !", dict(s="enthousiaste", e="sourire")),
        ("we91", "b", "Ah, ça rafraîchit ! | Continue ! | Là aussi ! | Merci !", dict(s="sourire", e="sourire")),
        ("we92", "k", "Il reste un petit endroit sec. Cherche bien !", dict(s="invite", e="tendre")),
        ("we93", "b", "Dans ma bouche ? Non : l'intention, ça ne se dit pas. Cherche encore.", dict(s="tendre", e="tendre")),
    ],
    # ───────────── Adolescent : trouve ses erreurs ─────────────
    "wa1": [
        ("wa01", "b", "Les ablutions ? Je les fais cinq fois par jour. Je n'oublie jamais rien.", dict(s="complice", e="interroge")),
        ("wa02", "k", "Jamais rien ? Très bien. On te regarde. Et toi, cherche ses erreurs.", dict(s="complice", e="surpris", vif=1)),
        ("wa03", "k", "Première question. Avant l'eau, il faut l'intention. Elle est où ?", dict(s="invite", e="tendre")),
        ("wa04", "b", "Dans le cœur. Ça ne se dit pas, ça se décide.", dict(s="tendre", e="tendre", g="coeur", vif=1)),
        ("wa05", "k", "Et on commence au nom d'Allah. En arabe, avec le lecteur.", dict(s="tendre", e="tendre")),
    ],
    "wa2": [
        ("wa10", "k", "Les mains. C'est toi qui comptes : trois fois. Pas quatre.", dict(s="invite", e="sourire", g="index")),
        ("wa11", "b", "Stop ! Trois, ça suffit. Tu vas vider le robinet.", dict(s="surpris", e="amuse", vif=1)),
        ("wa12", "k", "La bouche, puis le nez. Trois fois aussi.", dict(s="sourire", e="tendre")),
        ("wa13", "b", "Attention, ça éclabousse !", dict(s="amuse", e="surpris")),
        ("wa14", "k", "Le visage : du front au menton, d'une oreille à l'autre. Et sans les lunettes, Bilal.", dict(s="complice", e="gene")),
        ("wa15", "b", "C'est pour ça que tout était flou…", dict(s="gene", e="rire", vif=1)),
    ],
    "wa3": [
        ("wa20", "b", "Les bras. Le droit, le gauche. Fini !", dict(s="complice", e="reflexion")),
        ("wa21", "k", "Fini ? Regarde bien. Il manque un endroit.", dict(s="invite", e="surpris", vif=1)),
        ("wa22", "b", "Le coude… D'accord. Une erreur. Une seule.", dict(s="gene", e="amuse", vif=1)),
        ("wa23", "b", "La tête. Une fois, deux fois…", dict(s="sourire", e="surpris")),
        ("wa24", "k", "Stop ! La tête, c'est combien de fois ?", dict(s="surpris", e="gene")),
        ("wa25", "b", "Une seule. Bon… ça fait deux erreurs. Arrêtez de compter.", dict(s="gene", e="rire", vif=1)),
        ("wa26", "k", "Et les pieds ? Cherche encore. Il y en a une troisième.", dict(s="complice", e="surpris")),
        ("wa27", "b", "Mon talon ! Toujours lui.", dict(s="surpris", e="amuse", vif=1)),
        ("wa28", "k", "Jamais rien, disait-il.", dict(s="complice", e="gene", vif=1)),
    ],
    "wa4": [
        ("wa30", "k", "On finit par l'attestation, avec le lecteur.", dict(s="tendre", e="tendre")),
        ("wa31", "k", "Maintenant, tout dans l'ordre. Sans aide.", dict(s="invite", e="sourire")),
        ("wa32", "b", "Presque. Qu'est-ce qui vient avant ?", dict(s="reflexion", e="tendre")),
        ("wa33", "k", "Parfait. Tu pourrais lui donner des cours.", dict(s="complice", e="surpris")),
        ("wa34", "b", "Je prends ! Demain, même heure ?", dict(s="enthousiaste", e="amuse", vif=1)),
        ("wa35", "k", "Refais-les pour de vrai, avant ta prochaine prière.", dict(s="tendre", e="tendre")),
        ("wa36", "b", "C'est ça. | Exact. | Encore un peu. | Et de trois.", dict(s="sourire", e="sourire")),
        ("wa37", "k", "Oui. | Voilà. | Pas encore partout. | C'est complet.", dict(s="sourire", e="sourire")),
    ],
    # ───────────── Adulte ─────────────
    "wd1": [
        ("wd01", "k", "Les ablutions, on les refait des centaines de fois par an. Autant bien les apprendre, une bonne fois.", dict(s="sourire", e="tendre")),
        ("wd02", "b", "Quatre gestes sont dans un seul verset du Coran. Les autres viennent de la sunna.", dict(s="tendre", e="tendre", g="presente")),
        ("wd03", "k", "Tout commence par l'intention. Où se trouve-t-elle ?", dict(s="invite", e="tendre")),
        ("wd04", "b", "Dans le cœur, oui. Elle ne se prononce pas.", dict(s="tendre", e="tendre", g="coeur")),
        ("wd05", "k", "Puis : au nom d'Allah. En arabe, avec le lecteur.", dict(s="tendre", e="tendre")),
    ],
    "wd2": [
        ("wd10", "k", "Les mains, trois fois. Lavez-les du doigt.", dict(s="invite", e="tendre")),
        ("wd11", "b", "La bouche et le nez, trois fois.", dict(s="sourire", e="tendre")),
        ("wd12", "k", "Le visage : du front au menton, d'une oreille à l'autre.", dict(s="sourire", e="tendre")),
        ("wd13", "b", "Un instant, j'enlève mes lunettes. On les oublie souvent.", dict(s="gene", e="complice")),
        ("wd14", "k", "Bilal, surtout.", dict(s="complice", e="gene", vif=1)),
        ("wd15", "b", "Le bras droit, puis le gauche. Et le coude, toujours compris.", dict(s="sourire", e="tendre", g="index")),
        ("wd16", "k", "La tête : un seul passage, du front à la nuque, et retour. Puis les oreilles.", dict(s="sourire", e="tendre")),
        ("wd17", "b", "Enfin les pieds, chevilles comprises.", dict(s="sourire", e="tendre")),
        ("wd18", "k", "Il reste un endroit sec. Le voyez-vous ?", dict(s="invite", e="surpris")),
        ("wd19", "b", "Le talon ! On l'oublie si facilement.", dict(s="surpris", e="sourire", vif=1)),
    ],
    "wd3": [
        ("wd30", "k", "Une fois suffit, trois fois, c'est complet. Mais jamais un endroit oublié.", dict(s="sourire", e="tendre", g="index")),
        ("wd31", "b", "On termine par l'attestation de foi, avec le lecteur.", dict(s="tendre", e="tendre")),
        ("wd32", "k", "Remettez les gestes dans l'ordre.", dict(s="invite", e="sourire")),
        ("wd33", "b", "Presque. Quel geste vient juste avant ?", dict(s="reflexion", e="tendre")),
        ("wd34", "k", "C'est exact. Et c'est à vous, pour toujours.", dict(s="enthousiaste", e="sourire")),
        ("wd35", "b", "Refaites-les avant votre prochaine prière. L'eau, cette fois, sera vraie.", dict(s="amuse", e="sourire")),
        ("wd36", "k", "Oui. | C'est cela. | Encore un endroit. | C'est complet.", dict(s="sourire", e="sourire")),
        ("wd37", "b", "Un peu plus haut. | Voilà. | Très bien. | Et de trois.", dict(s="sourire", e="sourire")),
    ],
}
TONS = {"enfant": ["we0", "we1", "we2", "we3", "we4", "we5", "we6", "we7", "we8", "we9"], "adolescent": ["wa1", "wa2", "wa3", "wa4"], "adulte": ["wd1", "wd2", "wd3"]}
if __name__ == "__main__": ecrire(SCENES, TONS, __file__)
