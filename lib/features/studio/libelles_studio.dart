import '../../core/i18n/elision.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/studio/modeles_studio.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';

/// La mission en une phrase, du cote ou travaille la personne.
String phraseMission(MonStudio studio) {
  final m = t.studio.mission;
  final bool femmes = studio.femmes ?? false;
  final bool etudier = studio.travaux.contains(TravailStudio.etudier);
  final bool planifier = studio.travaux.contains(TravailStudio.planifier);
  if (etudier && planifier) return femmes ? m.lesDeuxFemmes : m.lesDeuxHommes;
  if (etudier) return femmes ? m.etudierFemmes : m.etudierHommes;
  if (planifier) return femmes ? m.planifierFemmes : m.planifierHommes;
  return m.aucune;
}

/// Ce qu'il y a a faire, en une phrase.
String libelleTache(TacheStudio tache) {
  final t_ = t.studio.taches;
  final String deNom = deDevant(tache.nom);
  return switch (tache.nature) {
    NatureTache.etudier => t_.etudier(deNom: deNom),
    NatureTache.planifier => t_.planifier(deNom: deNom),
    NatureTache.reprendre => t_.reprendre(deNom: deNom),
  };
}

/// Le verbe du bouton d'une tache.
String libelleOuvrir(NatureTache nature) => switch (nature) {
  NatureTache.etudier => t.studio.ouvrir.etudier,
  NatureTache.planifier => t.studio.ouvrir.planifier,
  NatureTache.reprendre => t.studio.ouvrir.reprendre,
};

/// Depuis quand le dossier attend, en jours de l'appareil ; `null` sans date.
String? libelleAttente(DateTime? depuis, DateTime maintenant) {
  if (depuis == null) return null;
  final DateTime a = depuis.toLocal();
  final DateTime b = maintenant.toLocal();
  final int jours = DateTime.utc(
    b.year,
    b.month,
    b.day,
  ).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
  return switch (jours) {
    <= 0 => t.studio.attente.aujourdhui,
    1 => t.studio.attente.hier,
    _ => LibellesGroupe.insecable(t.studio.attente.jours(n: jours)),
  };
}

/// Une decision, comme elle se lit sur le bouton.
String libelleReponse(ReponseStudio reponse) => switch (reponse) {
  ReponseStudio.accepter => t.studio.reponses.accepter,
  ReponseStudio.precision => t.studio.reponses.precision,
  ReponseStudio.planifier => t.studio.reponses.planifier,
  ReponseStudio.laisser => t.studio.reponses.laisser,
};

/// Ce que la decision a produit.
String libelleFait(ReponseStudio reponse, String nom) {
  final f = t.studio.fait;
  return switch (reponse) {
    ReponseStudio.accepter => f.accepter(deNom: deDevant(nom)),
    ReponseStudio.precision => f.precision(nom: nom),
    ReponseStudio.planifier => f.planifier(deNom: deDevant(nom)),
    ReponseStudio.laisser => f.laisser(nom: nom),
  };
}

/// Le nom d'une personne, isole dans une phrase arabe.
String nomIsole(String nom) =>
    LocaleSettings.currentLocale == AppLocale.ar ? isolerSens(nom) : nom;
