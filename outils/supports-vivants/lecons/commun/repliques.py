"""Ce qu'ils disent dans tous les supports : les petits mots de celui qui écoute, le silence de l'élève, le devoir, le cours manqué."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../voix"))
from ecrire import ecrire

SCENES = {
    # Les petits mots de celui qui écoute : dits PENDANT que l'autre parle, plus bas.
    "x1": [
        ("x01", "b", "Ah bon ?", dict(s="surpris", e="sourire")),
        ("x02", "k", "Eh oui !", dict(s="complice", e="amuse")),
        ("x03", "b", "Oh là là…", dict(s="surpris", e="amuse")),
        ("x04", "k", "Chut, Bilal !", dict(s="complice", e="gene")),
        ("x05", "b", "Pardon, pardon.", dict(s="gene", e="amuse", g="haussement")),
    ],
    # L'élève ne fait plus rien : on lui laisse le temps, puis la main montre.
    "x2": [
        ("x10", "b", "On n'entend plus un bruit…", dict(s="interroge", e="tendre")),
        ("x11", "k", "Chut ! On réfléchit.", dict(s="complice", e="gene", vif=1)),
        ("x12", "b", "Prends ton temps. Moi, il me faut toujours trois essais.", dict(s="tendre", e="amuse")),
        ("x13", "k", "Regarde la main : elle te montre.", dict(s="invite", e="tendre", g="index")),
    ],
    "x3": [
        ("x20", "b", "Ah bon ?", dict(s="surpris", e="sourire")),
        ("x21", "k", "Eh oui.", dict(s="complice", e="amuse")),
        ("x22", "b", "Dois-je dire quelque chose ?", dict(s="interroge", e="tendre")),
        ("x23", "k", "Surtout pas. On réfléchit.", dict(s="complice", e="gene", vif=1)),
        ("x24", "k", "Prenez votre temps. La main vous montre le geste.", dict(s="tendre", e="tendre", g="index")),
    ],
    # Le devoir et le cours manqué : ce qui relie l'élève à son enseignant.
    "x4": [
        ("x30", "k", "Ton enseignant t'a laissé un travail à préparer. On le fait ensemble ?", dict(s="invite", e="surpris")),
        ("x31", "b", "Du travail ? Vite, cache-moi ! Non, je plaisante. On y va.", dict(s="surpris plaisante:amuse", e="amuse", vif=1)),
        ("x32", "k", "Tu as manqué ce cours. On le rattrape ensemble, avant le prochain.", dict(s="tendre", e="tendre")),
        ("x33", "b", "J'ai tout noté pour toi ! Enfin… presque tout.", dict(s="enthousiaste presque:gene", e="amuse", vif=1)),
        ("x34", "k", "C'est envoyé ! Ton enseignant le verra.", dict(s="enthousiaste", e="sourire")),
    ],
    "x5": [
        ("x40", "k", "Votre enseignant vous a laissé un travail à préparer. On commence ?", dict(s="invite", e="tendre")),
        ("x41", "k", "Vous avez manqué ce cours. Nous allons le reprendre ensemble.", dict(s="tendre", e="tendre")),
        ("x42", "b", "Et sans nous presser.", dict(s="tendre", e="sourire", vif=1)),
        ("x43", "k", "C'est envoyé. Votre enseignant le verra.", dict(s="sourire", e="sourire")),
    ],
    # Une parole à apprendre (ablutions, prière) : écouter, répéter, puis dire de mémoire. Chaque phrase ne se dit qu'une fois par leçon.
    "x6": [
        ("x50", "k", "Touche la carte, et écoute. Autant de fois que tu veux.", dict(s="invite", e="tendre", g="index")),
        ("x51", "k", "Maintenant, répète après lui.", dict(s="tendre", e="tendre")),
        ("x52", "b", "Les mots se cachent. Essaie de la dire sans regarder.", dict(s="invite", e="tendre")),
        ("x53", "k", "Elle est longue. On l'apprend en deux morceaux.", dict(s="tendre", e="tendre")),
        ("x54", "k", "Voilà. Celle-là, tu la sais.", dict(s="sourire", e="sourire")),
    ],
    "x7": [
        ("x60", "k", "Touchez la carte, et écoutez. Autant de fois que vous le voulez.", dict(s="invite", e="tendre", g="index")),
        ("x61", "k", "Maintenant, répétez après lui.", dict(s="tendre", e="tendre")),
        ("x62", "b", "Les mots se cachent. Essayez de mémoire.", dict(s="invite", e="tendre")),
        ("x63", "k", "Elle est longue. Apprenons-la en deux morceaux.", dict(s="tendre", e="tendre")),
        ("x64", "k", "Voilà. Celle-là, vous la savez.", dict(s="sourire", e="sourire")),
    ],
}
TONS = {"enfant": ["x1", "x2", "x4", "x6"], "adolescent": ["x1", "x2", "x4", "x6"], "adulte": ["x3", "x5", "x7"]}
if __name__ == "__main__": ecrire(SCENES, TONS, __file__)
