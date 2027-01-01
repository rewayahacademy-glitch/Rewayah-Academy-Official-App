// D6 et R8 : l'enfant rejoint la salle depuis l'appareil de son tuteur, depuis
// la carte de la Classe et depuis l'Accueil, avec la meme condition et le meme
// billet. La porte est celle du serveur (`join_opens_at`), jamais une constante
// plus courte.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/domain/enums.dart';
import '../../core/foyer/selection_eleve.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/billet_salle.dart';
import '../../core/router/chemin_retour.dart';
import '../../core/router/routes.dart';
import '../../core/seance_famille/seance_famille.dart';
import '../../core/tc_groupe/concierge_seance.dart';
import '../../core/tc_groupe/rejoindre_classe.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/tc_horloge/session_clock_vm.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/video/pre_vol.dart'
    show seuilEntreeSalle, seuilOuvertureSalle, seuleAvantSalleOuverte;
import '../../core/widgets/action_principale.dart';
import '../acces_finance/bandeau_paiement_attendu.dart';

/// Vrai quand la salle est ouverte ou la seance en direct : l'enfant peut la
/// rejoindre depuis l'appareil de son tuteur. Le serveur seul decide (foyer,
/// inscription a la seance, role eleve).
bool salleRejoignable(EtatSeanceFamille etat) => switch (etat) {
  EtatSeanceFamille.salleOuverte ||
  EtatSeanceFamille.enDirect ||
  EtatSeanceFamille.prolongee => true,
  _ => false,
};

/// L'heure d'ouverture de la salle, telle que le serveur la rend
/// (`join_opens_at`) ; a defaut, le debut moins la fenetre par defaut du
/// serveur.
DateTime ouvertureSalle(SeanceFamille seance) => seance.debutUtc.subtract(
  seance.fenetre?.fenetreAcces ?? seuilOuvertureSalle,
);

/// L'heure d'ouverture de la salle dans le fuseau de l'heure du debut
/// affichee sur la meme carte (directeur, 30/10/2026 : jamais deux fuseaux sur
/// une carte). Avec l'heure du foyer rendue par le serveur (`HH24:MI`),
/// l'ouverture est cette heure moins la fenetre d'acces ; sans elle, la carte
/// dit « Heure de cet appareil » et l'ouverture est a l'heure de l'appareil.
/// `null` si l'heure du foyer ne se lit pas : la ligne se tait plutot que de
/// changer de fuseau. Un changement d'heure dans la fenetre (vers 2 h du
/// matin) decalerait d'une heure : aucun cours n'est place a cette heure.
String? heureOuvertureSalle(SeanceFamille seance) =>
    _heureAvantDebut(seance, ouvertureSalle(seance));

/// L'heure ou la classe elle-meme ouvre (le debut moins [seuilEntreeSalle]),
/// dans le meme fuseau que [heureOuvertureSalle], qui dit desormais l'ouverture
/// de l'avant-salle.
String? heureOuvertureClasse(SeanceFamille seance) =>
    _heureAvantDebut(seance, seance.debutUtc.subtract(seuilEntreeSalle));

String? _heureAvantDebut(SeanceFamille seance, DateTime instant) {
  final HorlogeAffichee? foyer = seance.heureFoyer;
  if (foyer == null) {
    return heureChezMoi(instant);
  }
  final RegExpMatch? lue = RegExp(r'^(\d{2}):(\d{2})$')
      .firstMatch(foyer.heureLocaleRendue);
  if (lue == null) return null;
  const int jour = 24 * 60;
  final int debut = int.parse(lue.group(1)!) * 60 + int.parse(lue.group(2)!);
  final int avance = seance.debutUtc.difference(instant).inMinutes;
  final int ouverture = ((debut - avance) % jour + jour) % jour;
  return '${(ouverture ~/ 60).toString().padLeft(2, '0')}:'
      '${(ouverture % 60).toString().padLeft(2, '0')}';
}

/// « Rejoindre la salle avec {prenom} », qui demande le jeton de l'eleve.
class BoutonRejoindreAvecEleve extends StatelessWidget {
  /// Cree le bouton.
  const BoutonRejoindreAvecEleve({
    required this.seance,
    required this.eleve,
    this.essai = false,
    super.key,
  });

  /// La seance a rejoindre.
  final SeanceFamille seance;

  /// L'eleve qui la rejoint.
  final ProfilEleveFoyer eleve;

  /// Vrai de T-20 a T-5 (avant-salle seule) ; le bouton dit alors « Essayer la
  /// camera et le micro avec {prenom} ».
  final bool essai;

  /// La cle du bouton (tests).
  static const Key cle = ValueKey<String>('rejoindre-avec-eleve');

  @override
  Widget build(BuildContext context) => _boutonRejoindre(
    context,
    cle: cle,
    eleve: eleve,
    essai: essai,
    onPress: () => entrerAvecEleve(context, seance, eleve),
  );
}

/// Le geste de « Rejoindre la salle avec {prenom} » par la seance [seance] : le
/// meme pour le bouton de l'Accueil et la feuille « En ce moment » du halo
/// vert.
void entrerAvecEleve(
  BuildContext context,
  SeanceFamille seance,
  ProfilEleveFoyer eleve,
) => _entrer(context, seance.seanceId, seance.groupeId, eleve);

/// Le geste de « Rejoindre la salle avec {prenom} » par l'horloge de la
/// Classe [groupeId] (concierge (a)) : le meme pour le bouton et la feuille
/// du halo vert. Un refus se range dans `refusEntreeProvider`.
Future<void> rejoindreClasseAvecEleve(
  BuildContext context, {
  required String groupeId,
  required String? sessionId,
  required ProfilEleveFoyer eleve,
}) => rejoindreClasse(
  context,
  groupeId: groupeId,
  sessionId: sessionId,
  entrer: (String id) => _entrer(context, id, groupeId, eleve),
);

/// Le seul bouton « Rejoindre la salle avec {prenom} » (un bouton plein). De
/// T-20 a T-5 ([essai]), il dit ce qu'il fait, « Essayer la camera et le micro
/// avec {prenom} » ; a T-5, il redevient « Rejoindre la salle avec {prenom} ».
Widget _boutonRejoindre(
  BuildContext context, {
  required Key cle,
  required ProfilEleveFoyer eleve,
  required VoidCallback onPress,
  bool essai = false,
}) => ActionPrincipale(
  key: cle,
  libelle: essai
      ? t.avantSalle.essayerAvec(prenom: eleve.prenom)
      : t.classe.seance.rejoindreAvec(prenom: eleve.prenom),
  // L'essai laisse passer un paiement dû ; entrer à l'heure du cours, non.
  niveau: essai ? PaiementDabord.niveau(context) : NiveauAction.principale,
  onPress: onPress,
);

/// Vrai quand l'horloge de la Classe dit l'avant-salle seule (salle ouverte
/// cote serveur, plus de 5 minutes avant le debut).
bool essaiSeulementSelonHorloge(SessionClockVM? horloge) =>
    horloge != null &&
    horloge.phase == PhaseSeance.salleOuverte &&
    horloge.restant != null &&
    seuleAvantSalleOuverte(horloge.restant!);

/// Ouvre la salle [sessionId] avec le billet de l'eleve.
void _entrer(
  BuildContext context,
  String sessionId,
  String? groupeId,
  ProfilEleveFoyer eleve,
) => unawaited(
  GoRouter.of(context).push(
    Routes.salle,
    extra: BilletSalle(
      sessionId: sessionId,
      emisA: DateTime.now(),
      groupeId: groupeId,
      eleveId: eleve.eleveId,
      interfaceGuidee: eleve.mode == InterfaceMode.enfant,
      retour: cheminCourant(GoRouter.of(context)),
    ),
  ),
);

/// Concierge (a), tuteur : la Classe est ouverte par son horloge
/// (`horloge_classe`, tiree des creneaux meme sans seance) alors qu'aucune
/// seance rejoignable n'est connue de la famille.
bool classeRejoignableSansSeance(SessionClockVM? horloge) =>
    horloge?.rejoindreOuvert ?? false;

/// « Rejoindre la salle avec {prenom} » depuis l'horloge de la Classe : la
/// seance connue de l'horloge, sinon celle que le concierge rend (creee si
/// elle manquait, tuteur du foyer accepte par le serveur) ; refus ou rien :
/// K-59, `avantSalle.revenirAvant` (avant-salle a T-20, classe a T-5).
class BoutonRejoindreClasseAvecEleve extends ConsumerWidget {
  /// Cree le bouton.
  const BoutonRejoindreClasseAvecEleve({
    required this.groupeId,
    required this.sessionId,
    required this.eleve,
    this.essai = false,
    super.key,
  });

  /// Vrai de T-20 a T-5 (avant-salle seule).
  final bool essai;

  /// La Classe a rejoindre.
  final String groupeId;

  /// La seance que l'horloge connait deja, ou `null`.
  final String? sessionId;

  /// L'eleve qui la rejoint.
  final ProfilEleveFoyer eleve;

  /// La cle du bouton (tests).
  static const Key cle = ValueKey<String>('rejoindre-classe-avec-eleve');

  /// La cle de la phrase de refus (tests).
  static const Key cleRefus = ValueKey<String>('rejoindre-classe-refus');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? refus = ref.watch(refusEntreeProvider)[groupeId];
    final Widget bouton = _boutonRejoindre(
      context,
      cle: cle,
      eleve: eleve,
      essai: essai,
      onPress: () => rejoindreClasseAvecEleve(
        context,
        groupeId: groupeId,
        sessionId: sessionId,
        eleve: eleve,
      ),
    );
    if (refus == null) return bouton;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        bouton,
        Ecart.vSm,
        Semantics(
          liveRegion: true,
          child: Text(
            refus,
            key: cleRefus,
            style: AppPalette.of(context).inkAlert.applyTo(
              Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
            ),
          ),
        ),
      ],
    );
  }
}
