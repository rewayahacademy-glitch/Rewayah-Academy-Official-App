"""Le Coran aux grands mots : Al-Fatiha et la partie 'Amma (sourates 78 à 114), quelques lignes par page (directeur, 22/12/2026).
Bilal et Khadija ne lisent jamais un verset : ils invitent, ils encouragent, puis ils se taisent."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../voix"))
from ecrire import ecrire

SCENES = {
    "ce1": [
        ("ce01", "k", "Voici un Coran aux très grands mots, juste pour toi.", dict(s="tendre", e="tendre")),
        ("ce02", "b", "Même moi, je peux lire sans mes lunettes !", dict(s="surpris", e="amuse", vif=1)),
        ("ce03", "k", "Pose ton doigt sur le premier mot, à droite, et lis. Chaque mot que tu lis s'allume.", dict(s="invite", e="tendre")),
        ("ce04", "k", "Et maintenant, les mots se cachent. Récite, puis touche pour vérifier.", dict(s="tendre", e="surpris")),
        ("ce05", "b", "Tout doucement. On a le temps.", dict(s="tendre", e="tendre")),
        ("ce06", "k", "Toute la page ! Qu'Allah la garde dans ton cœur.", dict(s="touche", e="touche")),
        ("ce07", "k", "Encore une fois, et elle sera à toi.", dict(s="invite", e="tendre")),
        ("ce08", "k", "On commence toujours à droite.", dict(s="tendre", e="tendre")),
        ("ce09", "b", "Celui-là se cache encore ? On le relit ensemble.", dict(s="tendre", e="tendre")),
        ("ce10", "k", "Écoute bien le cheikh. Après lui, répète avec les enfants.", dict(s="invite", e="tendre")),
        ("ce11", "b", "Moi aussi, je peux répéter ?", dict(s="complice", e="amuse", vif=1)),
        ("ce12", "k", "Bien sûr. Mais d'abord, on écoute.", dict(s="tendre", e="amuse", vif=1)),
    ],
    "ca1": [
        ("ca01", "k", "De grands mots, et quelques lignes par page. De quoi apprendre vraiment.", dict(s="sourire", e="tendre")),
        ("ca02", "k", "Lis du doigt, de droite à gauche.", dict(s="invite", e="tendre")),
        ("ca03", "b", "Maintenant, de mémoire. Les mots se cachent : touche seulement si tu bloques.", dict(s="invite", e="tendre")),
        ("ca04", "k", "Cette page est sue. On passe à la suivante ?", dict(s="enthousiaste", e="sourire")),
        ("ca05", "b", "Moi, je relis toujours celle d'avant.", dict(s="tendre", e="sourire", vif=1)),
        ("ca06", "k", "Reprends-la une fois. C'est comme ça qu'elle reste.", dict(s="tendre", e="tendre")),
        ("ca07", "b", "Écoute d'abord le cheikh. Puis c'est à toi, au même rythme.", dict(s="invite", e="tendre")),
    ],
}
TONS = {"enfant": ["ce1"], "adolescent": ["ca1"]}
if __name__ == "__main__": ecrire(SCENES, TONS, __file__)
