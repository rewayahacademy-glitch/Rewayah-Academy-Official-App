// GESTION-CLASSES, CL-E2 : la mise en mots de la page Classes. Fonctions pures :
// l'ecran ne decide rien, il dit ce que le serveur calcule (phase, signaux,
// public). Vocabulaire : `mots-rewayah` (« classe », jamais « groupe »).

import '../../core/classes/nom_classe_distinct.dart';
import '../../core/gestion_eleves/modeles_classes.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/widgets/status_pill.dart' show TonEtat;

/// Le mot d'une phase.
String libellePhaseClasse(PhaseClasse phase) => switch (phase) {
  PhaseClasse.sansEnseignant => t.ge.classes.phase.sansEnseignant,
  PhaseClasse.pasEncoreCommencee => t.ge.classes.phase.pasEncoreCommencee,
  PhaseClasse.active => t.ge.classes.phase.active,
  PhaseClasse.enPause => t.ge.classes.phase.enPause,
  PhaseClasse.fermee => t.ge.classes.phase.fermee,
  PhaseClasse.inconnue => t.ge.classes.phase.active,
};

/// Le ton d'une phase : jamais la couleur seule, le mot est dit a cote.
TonEtat tonPhaseClasse(PhaseClasse phase) => switch (phase) {
  PhaseClasse.active => TonEtat.succes,
  PhaseClasse.pasEncoreCommencee => TonEtat.accent,
  PhaseClasse.sansEnseignant => TonEtat.alerte,
  PhaseClasse.enPause || PhaseClasse.fermee => TonEtat.neutre,
  PhaseClasse.inconnue => TonEtat.neutre,
};

/// Le public d'une classe : « Garcons », « Filles », « Hommes », « Femmes »,
/// « Adultes · mixte ». L'age d'une tranche n'est pas rendu par la lecture
/// (`lister_classes`) : il n'est pas devine.
String libellePublicClasse(LigneClasse c) {
  final bool enfant = c.type == 'enfant';
  if (c.mixte || c.genre == 'mixte') {
    return enfant
        ? t.ge.classes.public.enfantsMixte
        : t.ge.classes.public.adultesMixte;
  }
  return switch (c.genre) {
    'hommes' =>
      enfant ? t.ge.classes.public.garcons : t.ge.classes.public.hommes,
    'femmes' =>
      enfant ? t.ge.classes.public.filles : t.ge.classes.public.femmes,
    _ => enfant ? t.ge.classes.public.enfants : t.ge.classes.public.adultes,
  };
}

/// Le public d'une valeur de filtre (`type`).
String libelleTypeClasse(String type) =>
    type == 'enfant' ? t.admin.groupes.typeEnfant : t.admin.groupes.typeAdulte;

/// Un signal tel que la ligne le dit : le mot court et son ton.
typedef SignalDit = ({String code, String libelle, TonEtat ton});

/// Les signaux **montres** d'une ligne, dans l'ordre du serveur.
///
/// Trois ne sont pas montres dans la liste, pour ne pas la noyer : « places
/// libres » (un nombre, pas un geste), « le premier eleve fixera le genre »
/// (information) et « sans enseignant » quand la phase le dit deja. Le dossier
/// les montre tous (CL-E3).
List<SignalDit> signauxDeClasse(LigneClasse c) {
  final List<SignalDit> out = <SignalDit>[];
  for (final String code in c.signaux) {
    final SignalDit? s = _signal(code, c);
    if (s != null) out.add(s);
  }
  return out;
}

SignalDit? _signal(String code, LigneClasse c) {
  final l = t.ge.classes.signal;
  SignalDit d(String libelle, TonEtat ton) =>
      (code: code, libelle: libelle, ton: ton);
  return switch (code) {
    'pleine' => d(l.pleine, TonEtat.neutre),
    'vide' => d(l.vide, TonEtat.avertissement),
    'sous_minimum' => d(l.sousMinimum, TonEtat.avertissement),
    'sans_enseignant' =>
      c.phase == PhaseClasse.sansEnseignant
          ? null
          : d(l.sansEnseignant, TonEtat.alerte),
    'enseignant_absent_aujourdhui' => d(l.enseignantAbsent, TonEtat.alerte),
    'seances_a_reprogrammer' => d(
      l.aReprogrammer(n: '${c.mesure('seancesAReprogrammer')}'),
      TonEtat.alerte,
    ),
    'genre_a_regler' => d(l.genreARegler, TonEtat.avertissement),
    'mixte_enfants_ferme' => d(l.mixteEnfantsFerme, TonEtat.avertissement),
    'langue_a_poser' => d(l.langueAPoser, TonEtat.avertissement),
    'etape_a_poser' => d(l.etapeAPoser, TonEtat.avertissement),
    'eleves_sans_etape' => d(
      l.elevesSansEtape(n: '${c.mesure('elevesSansEtape')}'),
      TonEtat.avertissement,
    ),
    'choix_familles_attente' => d(
      l.choixFamilles(n: '${c.mesure('choixFamilles')}'),
      TonEtat.avertissement,
    ),
    'horaire_ne_convient_pas' => d(
      l.horaireConteste(n: '${c.mesure('horaireNeConvientPas')}'),
      TonEtat.avertissement,
    ),
    'enseignant_non_recrute' => d(l.enseignantNonRecrute, TonEtat.alerte),
    // `places_libres`, `premier_eleve_fixera_genre` et tout code qu'un serveur
    // plus recent ajouterait : rien n'est invente.
    _ => null,
  };
}

/// Le mot d'une vue.
String libelleVueClasses(VueClasses v) => switch (v) {
  VueClasses.ouvertes => t.ge.classes.vue.ouvertes,
  VueClasses.aSurveiller => t.ge.classes.vue.aSurveiller,
  VueClasses.sansEnseignant => t.ge.classes.vue.sansEnseignant,
  VueClasses.placesLibres => t.ge.classes.vue.placesLibres,
  VueClasses.sousMinimum => t.ge.classes.vue.sousMinimum,
  VueClasses.fermees => t.ge.classes.vue.fermees,
  VueClasses.toutes => t.ge.classes.vue.toutes,
  VueClasses.parHoraire => t.ge.classes.presentation.parHoraire,
};

/// Le nom d'une classe : son libelle, et son numero dans la famille de
/// classes paralleles (R16) quand ce n'est pas la premiere. Le serveur numerote
/// toujours (1, 2, 3...) ; « n° 1 » sur chaque classe seule serait du bruit.
String nomDeClasse(LigneClasse c) {
  final int? n = c.numero;
  return nomClasseDistinct(c.libelle, numero: n != null && n > 1 ? n : null);
}

/// L'enseignant d'une ligne : son nom, ou `null` s'il n'y en a pas (ou si
/// l'identite est masquee).
String? nomEnseignantClasse(LigneClasse c) {
  final EnseignantLigneClasse? e = c.enseignant;
  if (e == null) return null;
  final String nom = e.complet;
  return nom.isEmpty ? null : nom;
}
