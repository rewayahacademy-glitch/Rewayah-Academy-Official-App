// Numero de version en bas du Profil (lot FOYER-UX, 06/11/2026).
//
// Decision du directeur du 03/11/2026, vers 03:42 UTC, mot pour mot :
// « Pour la version on utilise ce qui est compréhensible, pas le technique.
// En plus le mettre en anglais et rien d'autre suffit. »
// (`docs/current/08_DECISIONS_ET_FEUILLE_DE_ROUTE_2026-09-23.md`, 2026-11-03.)
//
// Une seule ligne, en petit, « Version 0.2.0 (423) » : EXCEPTION EXPLICITE a
// la regle i18n, le texte est en anglais dans toutes les langues (la cle
// `compte.version` porte la meme valeur en francais et en arabe). Les valeurs
// sont lues dans `version.json`, jamais ecrites en dur, jamais « 0.2.0+423 ».
// Illisible (hors web, hors ligne, fichier absent) : aucune ligne, jamais une
// version inventee.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../fraicheur/lectures_vivantes.dart' show lectureFixe;
import '../i18n/strings.g.dart';
import '../icons/app_icons.dart';
import '../reseau/service_reseau.dart' show horsLigneProvider;
import '../theme/app_palette.dart';
import '../video/garde_fermeture.dart';
import '../widgets/action_principale.dart';
import '../widgets/groupe_reglages.dart';
import 'adresse_version.dart';
import 'bandeau_nouvelle_version.dart';
import 'ecran_mise_a_jour.dart';
import 'garde_saisie.dart';
import 'nouvelle_version.dart';

/// La version lisible d'un `version.json` : `(version, build)`, ou `null` si
/// le corps ne porte pas de `version`. **Pure.**
({String version, String? build})? versionLisible(String corps) {
  try {
    final Object? brut = jsonDecode(corps);
    if (brut is! Map<String, dynamic>) return null;
    final Object? version = brut['version'];
    if (version is! String || version.trim().isEmpty) return null;
    final Object? build = brut['build_number'];
    final String? b = build == null ? null : '$build'.trim();
    return (
      version: version.trim(),
      build: (b == null || b.isEmpty) ? null : b,
    );
  } on FormatException {
    return null;
  }
}

/// La ligne affichee : « Version 0.2.0 (423) », ou « Version 0.2.0 » sans
/// numero de construction. **Pure.**
String libelleVersion(({String version, String? build}) v) => v.build == null
    ? t.compte.versionSeule(version: v.version)
    : t.compte.version(version: v.version, build: v.build!);

/// Lit `version.json` une fois ; `null` hors web ou en cas d'echec.
final FutureProvider<({String version, String? build})?> versionAppliProvider =
    FutureProvider<({String version, String? build})?>((Ref ref) async {
      final Uri? adresse = adresseVersion();
      if (adresse == null) return null;
      try {
        final http.Response r = await http.get(adresse);
        return r.statusCode == 200 ? versionLisible(r.body) : null;
      } on Object {
        return null;
      }
    }, name: lectureFixe);

/// La ligne de version, en petit, en bas du Profil ; rien tant qu'elle n'est
/// pas lue.
class LigneVersion extends ConsumerWidget {
  /// Cree la ligne.
  const LigneVersion({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<({String version, String? build})?> lue = ref.watch(
      versionAppliProvider,
    );
    final ({String version, String? build})? v = lue.hasValue && !lue.hasError
        ? lue.requireValue
        : null;
    if (v == null) return const SizedBox.shrink();
    final AppPalette palette = AppPalette.of(context);
    return Text(
      libelleVersion(v),
      // L'anglais se lit de gauche a droite, meme en arabe.
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      style: palette.inkMuted.applyTo(
        Theme.of(context).textTheme.bodySmall ?? const TextStyle(),
      ),
    );
  }
}

/// Ce que dit la ligne « Version de l'application ».
enum EtatLigneMiseAJour {
  /// La version servie est relue.
  recherche,

  /// La version servie est celle de l'application ouverte.
  aJour,

  /// Une nouvelle version est servie.
  prete,

  /// La version servie n'a pas pu etre lue : jamais « A jour » a tort.
  illisible,

  /// L'appareil est hors ligne : aucune lecture.
  horsLigne,
}

/// MISE-A-JOUR-SILENCIEUSE (directeur, 15/12/2026 : « La mise a jour doit
/// etre recherchee, peut-etre dans les reglages ») : la ligne « Version de
/// l'application » du Compte, pour tous les roles (`PageCompte`).
///
/// Elle dit l'etat lu sur le serveur (`version.json` et le code servi, par
/// [nouvelleVersionProvider]) et porte UNE action, que la personne choisit :
/// « Rechercher une mise a jour » (relit la version servie), ou, quand une
/// nouvelle version est prete, « Mettre a jour maintenant » (l'ecran de mise
/// a jour avec Praxis, puis le rechargement a la meme adresse). Sans geste,
/// la mise a jour se fait seule a la prochaine ouverture. Pendant un appel ou
/// un cahier en cours, « Mettre a jour maintenant » ne se montre pas. Hors
/// web (aucun `version.json`), rien.
class LigneMiseAJour extends ConsumerStatefulWidget {
  /// Cree la ligne.
  const LigneMiseAJour({super.key});

  /// La cle de la ligne.
  static const Key cle = ValueKey<String>('compte-version-application');

  /// La cle de l'action.
  static const Key cleAction = ValueKey<String>(
    'compte-version-application-action',
  );

  @override
  ConsumerState<LigneMiseAJour> createState() => _EtatLigneMiseAJour();
}

class _EtatLigneMiseAJour extends ConsumerState<LigneMiseAJour> {
  /// Le resultat de la derniere lecture ; `null` avant la premiere.
  bool? _nouvelle;

  bool _enCours = false;

  @override
  void initState() {
    super.initState();
    // Ouvrir le Compte relit la version servie (une lecture, rien d'ecrit).
    if (ref.read(surveillanceVersionActiveProvider)) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) => _relire());
    }
  }

  Future<void> _relire() async {
    if (!mounted || _enCours) return;
    setState(() => _enCours = true);
    final bool? lue = await ref
        .read(nouvelleVersionProvider.notifier)
        .verifier();
    if (!mounted) return;
    setState(() {
      _enCours = false;
      _nouvelle = lue;
    });
  }

  EtatLigneMiseAJour _etat(bool horsLigne, bool nouvelle) {
    if (nouvelle) return EtatLigneMiseAJour.prete;
    if (horsLigne) return EtatLigneMiseAJour.horsLigne;
    if (_enCours) return EtatLigneMiseAJour.recherche;
    return switch (_nouvelle) {
      true => EtatLigneMiseAJour.prete,
      false => EtatLigneMiseAJour.aJour,
      null => EtatLigneMiseAJour.illisible,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(surveillanceVersionActiveProvider)) {
      return const SizedBox.shrink();
    }
    // Relue quand un appel ou un cahier commence ou finit.
    return ListenableBuilder(
      listenable: ecouteSeance(null),
      builder: (BuildContext contexte, Widget? _) => _ligne(contexte),
    );
  }

  Widget _ligne(BuildContext context) {
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final bool nouvelle = ref.watch(nouvelleVersionProvider);
    final EtatLigneMiseAJour etat = _etat(horsLigne, nouvelle);
    final textes = t.miseAJour.ligne;
    final String legende = switch (etat) {
      EtatLigneMiseAJour.recherche => textes.recherche,
      EtatLigneMiseAJour.aJour => textes.aJour,
      EtatLigneMiseAJour.prete => textes.prete,
      EtatLigneMiseAJour.illisible => textes.illisible,
      EtatLigneMiseAJour.horsLigne => textes.horsLigne,
    };
    // Jamais pendant un appel ou un cahier : recharger les couperait.
    final bool occupe = GardeFermeture.armee || GardeSaisie.armee;
    final Widget? action = switch (etat) {
      EtatLigneMiseAJour.prete =>
        horsLigne || occupe
            ? null
            : ActionPrincipale(
                key: LigneMiseAJour.cleAction,
                libelle: textes.mettre,
                niveau: NiveauAction.secondaire,
                pleineLargeur: false,
                compacte: true,
                onPress: () =>
                    ref.read(miseAJourEnCoursProvider.notifier).lancer(),
              ),
      EtatLigneMiseAJour.horsLigne => null,
      _ => ActionPrincipale(
        key: LigneMiseAJour.cleAction,
        libelle: textes.rechercher,
        niveau: NiveauAction.tertiaire,
        pleineLargeur: false,
        compacte: true,
        enCours: _enCours,
        onPress: _relire,
      ),
    };
    final Widget ligne = GroupeReglages(
      key: LigneMiseAJour.cle,
      lignes: <LigneRubrique>[
        LigneRubrique(
          icone: AppIcons.info,
          libelle: textes.libelle,
          legende: legende,
          controle: action,
        ),
      ],
    );
    return ligne;
  }
}
