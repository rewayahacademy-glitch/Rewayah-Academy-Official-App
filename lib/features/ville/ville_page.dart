// HORLOGE-ET-LIEU, partie B (H5) : la page de la ville (`/ville`).
//
// Le tuteur et l'enseignant y sont menes tant qu'ils n'ont pas choisi leur
// ville (`villeAFournirProvider`, porte du routeur). Tant qu'il reste un
// report, « Plus tard » se montre ; sinon l'etape est dite necessaire, sans
// bouton grise. Le serveur recopie le nom, le pays, le fuseau et les
// coordonnees : le client n'envoie qu'un identifiant.
//
// Un enseignant qui change de fuseau voit ensuite « Relisez vos
// disponibilites » : elles gardent leurs instants (Q4, architecte), seule leur
// lecture change.
//
// H12-BIS (18/12/2026) : c'est la seule facon de changer de ville, donc de
// fuseau (le serveur ecrit les deux ensemble, `enregistrer_ma_ville`). Ouverte
// volontairement (« Changer de ville » des Informations, ligne Fuseau de
// l'Identite professionnelle, disponibilites sans fuseau), elle revient d'ou
// l'on vient, apres l'enregistrement comme par le retour : le retour ne change
// jamais de contexte (FAM-6, arbitrage 5 du pilote du 17/12). Exigee (etape
// forcee par la porte du routeur), elle garde son comportement : l'accueil du
// role apres le choix ou le report, et aucun retour.
//
// H20 (directeur, 18/12/2026) : pour un enseignant (candidat compris), le pays
// qu'il a declare met ses villes en tete ; une ville d'un autre pays se
// confirme dans la liste (« Oui, c'est ma ville ») avant que le bouton
// « Enregistrer ma ville » se montre, et la reponse s'ecrit avec la ville.
// Le candidat l'ouvre depuis son accueil (« Corriger ma ville ») ; H20-BIS
// (18/12/2026) : a sa propre adresse, ouverte par le routeur dans la porte de
// l'attente. Le retour, l'enregistrement et la fleche ramenent a son accueil,
// et le retour du navigateur fait la meme chose.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/domain/enums.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/lieu/choix_ville.dart';
import '../../core/lieu/lieu.dart';
import '../../core/lieu/ville_pays.dart';
import '../../core/profil/service_profil_enseignant.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';

/// La page de la ville.
class VillePage extends ConsumerStatefulWidget {
  /// Cree la page.
  const VillePage({super.key});

  @override
  ConsumerState<VillePage> createState() => _EtatVillePage();
}

class _EtatVillePage extends ConsumerState<VillePage> {
  Ville? _choisie;
  bool _envoi = false;
  bool _echec = false;
  bool _relire = false;

  /// Vrai quand l'etape etait exigee au moment du geste (lu avant l'envoi :
  /// apres le choix, le serveur ne l'exige plus).
  bool _exigee = false;

  AppRole? get _role => ref.read(sessionProvider).role;

  /// Un candidat (compte en attente) : son accueil est `/attente`, la page des
  /// disponibilites lui est fermee, et la page revient toujours d'ou il vient.
  bool get _candidat => ref.read(sessionProvider).porte == PorteAcces.attente;

  String get _racine {
    final AppRole? role = _role;
    return role == null ? Routes.racine : Routes.racinePour(role);
  }

  void _versLaRacine() {
    if (_candidat) {
      retourBureau(context, repli: Routes.attente);
      return;
    }
    GoRouter.of(context).go(_racine);
  }

  /// Apres le choix, le report ou « Continuer » : l'etape exigee mene a
  /// l'accueil du role (comme avant) ; ouverte volontairement, la page revient
  /// d'ou l'on vient (FAM-6), l'accueil seulement s'il n'y a rien derriere
  /// (adresse ouverte directement).
  void _sortir() {
    if (_exigee || _candidat) {
      _versLaRacine();
      return;
    }
    retourBureau(context, repli: _racine);
  }

  Future<void> _rafraichir() async {
    ref
      ..invalidate(monHorlogeProvider)
      ..invalidate(monLieuProvider)
      // H20 : la ligne de l'ecart de l'accueil se relit.
      ..invalidate(monEcartVillePaysProvider)
      // Le serveur recopie aussi le pays de la ville dans le profil de
      // l'enseignant : l'Identite professionnelle relit le sien.
      ..invalidate(profilEnseignantProvider);
    try {
      final EtatLieu? _ = await ref.refresh(etatLieuProvider.future);
    } on Object {
      // Lecture en echec : la porte ne bloque pas, la question se repose.
    }
  }

  Future<void> _enregistrer() async {
    final Ville? v = _choisie;
    if (v == null || _envoi) return;
    _exigee = ref.read(villeAFournirProvider);
    setState(() {
      _envoi = true;
      _echec = false;
    });
    try {
      final String? pays = ref
          .read(monEcartVillePaysProvider)
          .value
          ?.paysDeclare;
      // H20 : une ville hors du pays declare a ete confirmee dans la liste ;
      // la reponse s'ecrit avec elle, sur le lieu.
      final ResultatVille r = await (horsDuPaysDeclare(v, pays)
          ? ref.read(portVillePaysProvider).confirmer(v.id, paysDeclare: pays)
          : ref.read(portLieuProvider).enregistrer(v.id));
      await _rafraichir();
      if (!mounted) return;
      // Au candidat, la page des disponibilites est fermee : ses heures sont
      // dans sa candidature, lues au fuseau de sa ville.
      if (r.disponibilitesARelire && _role == AppRole.teacher && !_candidat) {
        setState(() {
          _envoi = false;
          _relire = true;
        });
        return;
      }
      _sortir();
    } on Object {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        _echec = true;
      });
    }
  }

  Future<void> _plusTard() async {
    if (_envoi) return;
    setState(() {
      _envoi = true;
      _echec = false;
    });
    try {
      await ref.read(portLieuProvider).reporter();
      ref.read(villeReporteeProvider.notifier).reporter();
      await _rafraichir();
      if (!mounted) return;
      _versLaRacine();
    } on Object {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        _echec = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final h = t.lieu;
    if (_relire) {
      return PageShell(
        titre: h.disponibilitesTitre,
        actions: _lisible(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _boutonPlein(
                libelle: h.disponibilitesLien,
                onPress: () =>
                    GoRouter.of(context).go(Routes.enseignantCreneaux),
              ),
              Ecart.vMd,
              LienFleche(
                libelle: t.commun.continuer,
                fleche: false,
                alignerEnDebut: true,
                onPress: _sortir,
              ),
            ],
          ),
        ),
        child: _lisible(Text(h.disponibilitesPhrase, style: textes.bodyMedium)),
      );
    }
    final EtatLieu? etat = ref.watch(etatLieuProvider).value;
    final bool obligatoire = ref.watch(villeAFournirProvider);
    final bool peutReporter = obligatoire && (etat?.peutReporter ?? false);
    final bool enseignant = _role == AppRole.teacher;
    final String? paysDeclare = ref
        .watch(monEcartVillePaysProvider)
        .value
        ?.paysDeclare;
    return PageShell(
      titre: h.titre,
      // Sans obligation (changer de ville), on revient d'ou l'on vient
      // (FAM-6) ; pendant l'etape exigee, la page est la seule porte.
      onRetour: _candidat
          ? () => retourBureau(context, repli: Routes.attente)
          : obligatoire
          ? null
          : () => retourBureau(context, repli: _racine),
      // H12-BIS : la page s'ouvre aussi depuis le Compte, sur ordinateur ;
      // le bouton tient la colonne du texte et des villes, jamais toute la
      // largeur (regle du 21/11/2026).
      actions: _lisible(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (_echec) ...<Widget>[
              Semantics(
                liveRegion: true,
                child: Text(
                  h.echec,
                  textAlign: TextAlign.center,
                  style: palette.inkAlert.applyTo(
                    textes.bodyMedium ?? const TextStyle(),
                  ),
                ),
              ),
              Ecart.vMd,
            ],
            // Un bouton qui ne peut pas aboutir n'est pas rendu.
            if (_choisie != null)
              _boutonPlein(
                libelle: h.enregistrer,
                onPress: () => unawaited(_enregistrer()),
                enCours: _envoi,
              ),
            if (peutReporter) ...<Widget>[
              Ecart.vMd,
              Text(
                h.plusTardPhrase,
                textAlign: TextAlign.center,
                style: textes.bodySmall,
              ),
              LienFleche(
                libelle: h.plusTard,
                fleche: false,
                onPress: () => unawaited(_plusTard()),
              ),
            ] else if (obligatoire) ...<Widget>[
              Ecart.vMd,
              Text(
                h.obligatoire,
                textAlign: TextAlign.center,
                style: textes.bodySmall,
              ),
            ],
          ],
        ),
      ),
      child: _lisible(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              enseignant ? h.consigneEnseignant : h.consigneTuteur,
              style: textes.bodyMedium,
            ),
            Ecart.vXl,
            ChoixVille(
              initiale: _choisie,
              paysDeclare: paysDeclare,
              onChoisie: (Ville v) => setState(() {
                _choisie = v;
                _echec = false;
              }),
              // H20 : une ville a confirmer n'est pas encore retenue ; le
              // bouton d'enregistrement attend la reponse.
              onRetiree: () => setState(() => _choisie = null),
            ),
          ],
        ),
      ),
    );
  }

  // Un seul bouton plein dans ce fichier (K-56) : les deux branches de la page
  // s'excluent, elles passent par ici.
  Widget _boutonPlein({
    required String libelle,
    required VoidCallback onPress,
    bool enCours = false,
  }) => ActionPrincipale(libelle: libelle, onPress: onPress, enCours: enCours);

  // Un texte suivi ne depasse pas la largeur d'un formulaire sur ordinateur.
  Widget _lisible(Widget contenu) => Align(
    alignment: AlignmentDirectional.topStart,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppPage.largeurFormulaire),
      child: contenu,
    ),
  );
}
