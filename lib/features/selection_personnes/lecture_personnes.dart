// Les lignes des personnes cochees, relues par les listes existantes : une page
// qui ne tient que des identifiants (une famille, une inscription, un compte)
// exporte ainsi les memes fiches et la meme liste que la page Eleves ou la page
// Enseignants. Aucune lecture nouvelle au serveur.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/enseignants/modeles_enseignants.dart';
import '../../core/enseignants/port_enseignants.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/gestion_eleves/port_eleves.dart';
import '../../core/i18n/strings.g.dart';

/// Les eleves [ids], dans leur ordre ; ceux qu'aucune liste ne rend manquent.
Future<List<LigneEleve>> lireEleves(WidgetRef ref, List<String> ids) async {
  final PortEleves port = ref.read(portElevesProvider);
  final Map<String, LigneEleve> lus = <String, LigneEleve>{};
  final Set<String> voulus = ids.toSet();
  // « Tous » ne rend pas les eleves partis : ils ont leur vue.
  for (final VueEleves vue in const <VueEleves>[
    VueEleves.tous,
    VueEleves.partis,
  ]) {
    String? curseur;
    do {
      if (lus.length == voulus.length) break;
      final PageCurseur<LigneEleve> p = await port.lister(
        vue,
        curseur: curseur,
        taille: 100,
      );
      for (final LigneEleve e in p.lignes) {
        if (voulus.contains(e.id)) lus[e.id] = e;
      }
      curseur = p.lignes.isEmpty ? null : p.suivant;
    } while (curseur != null);
  }
  return <LigneEleve>[for (final String id in voulus) ?lus[id]];
}

/// Les enseignants dont la candidature est dans [ids] ou dont la reference est
/// dans [references].
Future<List<LigneEnseignant>> lireEnseignants(
  WidgetRef ref, {
  Set<String> ids = const <String>{},
  Set<String> references = const <String>{},
}) async {
  final PortEnseignants? port = ref.read(portEnseignantsProvider);
  if (port == null) return const <LigneEnseignant>[];
  final int voulus = ids.length + references.length;
  final List<LigneEnseignant> lus = <LigneEnseignant>[];
  int vues = 0;
  for (int page = 1; lus.length < voulus; page++) {
    final PageEnseignants p = await port.lister(
      filtre: const FiltreEnseignants(partis: true),
      tri: TriEnseignants.nom,
      page: page,
    );
    lus.addAll(
      p.lignes.where(
        (LigneEnseignant l) =>
            ids.contains(l.id) || references.contains(l.dossier.reference),
      ),
    );
    vues += p.lignes.length;
    if (p.lignes.isEmpty || vues >= p.total) break;
  }
  return lus;
}

/// La lecture des personnes cochees, avant une action qui a besoin d'elles :
/// la barre dit qu'elle lit, un second toucher ne relance rien, un echec se dit.
mixin LectureDesChoisis<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  /// Vrai pendant la lecture.
  bool lectureEnCours = false;

  /// Lit, ou rend `null` apres avoir dit l'echec.
  Future<T?> lireLesChoisis<T extends Object>(Future<T> Function() lire) async {
    if (lectureEnCours) return null;
    final AvisEphemereControleur avis = ref.read(avisEphemereProvider.notifier);
    setState(() => lectureEnCours = true);
    try {
      return await lire();
    } on Object {
      avis.echec(t.choisir.lectureEchec);
      return null;
    } finally {
      if (mounted) setState(() => lectureEnCours = false);
    }
  }
}
