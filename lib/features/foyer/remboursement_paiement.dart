// Le remboursement d'un paiement, vu par celui qui a paye : ou il en est, en une
// phrase, la meme sur chaque ecran ; et, dans le detail du paiement, de quoi le
// demander. Directeur, 24/12/2026 : « Ce qui est paye est remboursable : demande
// avec une raison, validee par la direction, visible par l'eleve, la famille et
// la direction. »
//
// Aucune somme ni aucune date n'est calculee ici : le serveur les rend, et la
// phrase se tait sur une date qu'il n'a pas. Sans cette source (base d'avant),
// et pour qui ne paie pas, les ecrans restent exactement comme avant.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/port_demandes_remboursement.dart';
import '../../core/capacites/port_paiements_foyer.dart' show PaiementFoyer;
import '../../core/finance/format_montant.dart';
import '../../core/finance/mouvements_profil.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/reseau/etat_sans_donnees.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/texte_tout_lire.dart';
import '../documents_attestes/section_attestes.dart' show ouvertureDuRecu;
import 'demande_remboursement.dart';
import 'ligne_membre.dart' show dateEcheance;

/// Les cles du remboursement chez celui qui paie, pour les tests.
abstract final class ClesRemboursement {
  /// Le bloc « Remboursement » du detail d'un paiement.
  static const Key bloc = ValueKey<String>('remboursement-bloc');

  /// « Demander un remboursement ».
  static const Key demander = ValueKey<String>('remboursement-demander');

  /// « Voir le paiement » du mouvement [id].
  static Key voirPaiement(String id) =>
      ValueKey<String>('remboursement-paiement-$id');

  /// La phrase de la demande du paiement [id].
  static Key phrase(String id) => ValueKey<String>('remboursement-demande-$id');

  /// « Reessayer », quand les demandes n'ont pas pu etre lues.
  static const Key relireSuivi = ValueKey<String>('remboursement-relire-suivi');
}

/// Le jour de [instant] au fuseau de la personne, en toutes lettres.
String _jour(DateTime instant) => dateEcheance(jourChezMoi(instant));

/// H1-SUITE R2 : ou en est le remboursement d'un paiement, en une phrase, la
/// meme sur chaque ecran de la famille (mouvements d'un profil, derniers
/// mouvements du foyer, paiements du compte, mouvements de l'eleve adulte).
/// Trois marches seulement : demande par la direction, envoye a la banque (avec
/// le delai de la banque, docs.stripe.com/refunds : « 5-10 business days »), ou
/// parti en echec. Jamais « recu par votre banque » : personne ne le sait.
String phraseRemboursement(RemboursementPaiement r) {
  final String montant = formaterMontant(r.montant);
  final DateTime? jour = r.jour;
  final String? date = jour == null ? null : _jour(jour);
  final p = t.ficheEleve.mouvements.suiviRemboursement;
  return switch (r.etat) {
    EtatRemboursement.demande =>
      date == null
          ? p.demandeSansDate(montant: montant)
          : p.demande(montant: montant, date: date),
    EtatRemboursement.envoye =>
      date == null
          ? p.envoyeSansDate(montant: montant)
          : p.envoye(montant: montant, date: date),
    EtatRemboursement.echec => p.echec(montant: montant),
  };
}

/// La longueur d'un motif de refus sous la ligne de son paiement ; la suite se
/// lit en entier dans le detail.
const int _motifSousLaLigne = 100;

/// Le debut de [motif], sur une ligne, coupe entre deux mots.
String _debutDuMotif(String motif) {
  final String ligne = motif.replaceAll(RegExp(r'\s+'), ' ').trim();
  final Characters lettres = ligne.characters;
  if (lettres.length <= _motifSousLaLigne) return ligne;
  final String debut = lettres.take(_motifSousLaLigne).string;
  final int espace = debut.lastIndexOf(' ');
  return '${espace > 0 ? debut.substring(0, espace) : debut}…';
}

/// Ou en est une demande de remboursement, en une phrase. [avecMotif] : le
/// motif d'un refus suit, raccourci ; le detail du paiement l'ecrit en entier.
/// `null` quand il n'y a rien de vrai a dire.
String? phraseDemande(DemandeRemboursement d, {bool avecMotif = true}) {
  final s = t.remboursement.suivi;
  final existant = t.ficheEleve.mouvements.suiviRemboursement;
  final String? montant = switch (d.montant) {
    null => null,
    final m => formaterMontant(m),
  };
  String? jour(DateTime? instant) => instant == null ? null : _jour(instant);
  switch (d.etape) {
    case EtapeRemboursement.demandee:
      final String date = _jour(d.demandeLe);
      return montant == null
          ? s.demandee(date: date)
          : s.demandeeMontant(montant: montant, date: date);
    case EtapeRemboursement.acceptee:
      if (montant == null) return null;
      final String? date = jour(d.decideLe);
      if (!d.parLaFamille) {
        // La famille n'a rien demande : la direction rend d'elle-meme.
        return date == null
            ? existant.demandeSansDate(montant: montant)
            : existant.demande(montant: montant, date: date);
      }
      return date == null
          ? s.accepteeSansDate(montant: montant)
          : s.acceptee(montant: montant, date: date);
    case EtapeRemboursement.envoyee:
      if (montant == null) return null;
      final String? date = jour(d.envoyeLe);
      return date == null
          ? existant.envoyeSansDate(montant: montant)
          : existant.envoye(montant: montant, date: date);
    case EtapeRemboursement.remboursee:
      if (montant == null) return null;
      final String? date = jour(d.rembourseLe);
      if (d.parCarte) {
        return date == null
            ? s.effectueSansDate(montant: montant)
            : s.effectue(montant: montant, date: date);
      }
      return date == null
          ? s.renduSansDate(montant: montant)
          : s.rendu(montant: montant, date: date);
    case EtapeRemboursement.refusee:
      final String? date = jour(d.decideLe);
      final String phrase = date == null
          ? s.refuseeSansDate
          : s.refusee(date: date);
      final String? motif = d.motif;
      return motif == null || !avecMotif
          ? phrase
          : s.refuseeMotif(phrase: phrase, motif: _debutDuMotif(motif));
    case EtapeRemboursement.echec:
      return montant == null ? null : existant.echec(montant: montant);
    case EtapeRemboursement.retiree:
      return null;
  }
}

/// Une phrase du suivi, et si elle dit que quelque chose a manque.
typedef PhraseDeSuivi = ({Key cle, String texte, bool alerte});

/// Ce qui se dit du remboursement du paiement [id], dans l'ordre ; vide quand
/// il n'y a ni remboursement ni demande.
///
/// Le remboursement que porte le paiement et la demande acceptee disent la meme
/// chose : une seule phrase, celle de la demande, qui sait qui a demande. Une
/// demande encore ouverte, ou refusee, s'ajoute a un remboursement d'avant.
List<PhraseDeSuivi> phrasesDeSuivi(
  String id, {
  RemboursementPaiement? remboursement,
  DemandeRemboursement? demande,
  bool avecMotif = true,
}) {
  final String? dit = demande == null
      ? null
      : phraseDemande(demande, avecMotif: avecMotif);
  final bool remplace = dit != null && demande!.etape.estAcceptee;
  return <PhraseDeSuivi>[
    if (remboursement != null && !remplace)
      (
        cle: PhraseRemboursement.cle(id),
        texte: phraseRemboursement(remboursement),
        alerte: remboursement.etat == EtatRemboursement.echec,
      ),
    if (dit != null)
      (
        cle: ClesRemboursement.phrase(id),
        texte: dit,
        alerte: demande!.etape == EtapeRemboursement.echec,
      ),
  ];
}

/// Ces phrases, posees sous la ligne du paiement. L'echec se dit par les mots,
/// l'encre d'alerte ne fait que l'appuyer.
class PhraseRemboursement extends StatelessWidget {
  /// Cree les phrases.
  const PhraseRemboursement(
    this.paiementId, {
    super.key,
    this.remboursement,
    this.demande,
    this.avecMotif = true,
  });

  /// La cle de la phrase du remboursement du paiement [id] (tests).
  static Key cle(String id) => ValueKey<String>('remboursement-$id');

  /// Le paiement.
  final String paiementId;

  /// Le remboursement qu'il porte.
  final RemboursementPaiement? remboursement;

  /// Sa demande la plus recente.
  final DemandeRemboursement? demande;

  /// Faux quand le motif d'un refus s'ecrit en entier dessous.
  final bool avecMotif;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextStyle base =
        Theme.of(context).textTheme.bodySmall ?? const TextStyle();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: <Widget>[
        for (final PhraseDeSuivi p in phrasesDeSuivi(
          paiementId,
          remboursement: remboursement,
          demande: demande,
          avecMotif: avecMotif,
        ))
          Text(
            p.texte,
            key: p.cle,
            style: p.alerte
                ? palette.inkAlert.applyTo(base)
                : palette.inkMuted.applyTo(base),
          ),
      ],
    );
  }
}

/// Les demandes de la personne connectee, lues une fois pour tous les paiements
/// d'un ecran.
@immutable
class SuiviDemandes {
  const SuiviDemandes._({
    required this.disponible,
    required this.illisible,
    required this._parPaiement,
  });

  /// Lit les demandes, et les suit.
  factory SuiviDemandes.de(WidgetRef ref) {
    final AsyncValue<List<DemandeRemboursement>> lues = ref.watch(
      mesDemandesRemboursementProvider,
    );
    final Object? erreur = lues.hasError ? lues.error : null;
    // La base d'avant, ou une personne qui ne paie pas : rien ne change.
    final bool ferme =
        erreur is CapaciteIndisponible ||
        (erreur is RefusRemboursement &&
            erreur.motif == MotifRefusRemboursement.acces);
    return SuiviDemandes._(
      disponible: !ferme && lues.hasValue,
      illisible: !ferme && erreur != null,
      parPaiement: <String, DemandeRemboursement>{
        if (!ferme && lues.hasValue)
          // La plus recente vient d'abord : elle est posee la derniere.
          for (final DemandeRemboursement d in lues.requireValue.reversed)
            d.paiementId: d,
      },
    );
  }

  /// Les lit seulement si l'un de ces [mouvements] est un paiement : une
  /// demande ne concerne rien d'autre.
  factory SuiviDemandes.pourMouvements(
    WidgetRef ref,
    Iterable<MouvementProfil> mouvements,
  ) =>
      mouvements.any(
        (MouvementProfil m) => m.nature == NatureMouvement.recharge,
      )
      ? SuiviDemandes.de(ref)
      : const SuiviDemandes._(
          disponible: false,
          illisible: false,
          parPaiement: <String, DemandeRemboursement>{},
        );

  /// Vrai quand la personne paie et que la base sait rendre un paiement.
  final bool disponible;

  /// Vrai quand la derniere lecture a manque.
  final bool illisible;

  final Map<String, DemandeRemboursement> _parPaiement;

  /// La demande la plus recente du paiement [id].
  DemandeRemboursement? pour(String id) => _parPaiement[id];
}

/// Une lecture des demandes qui a manque se dit au-dessus des paiements, avec
/// de quoi relire : sans elle, une demande en cours semblerait perdue. Presque
/// personne n'en a une : la phrase ne parle pas de remboursement.
class SuiviIllisible extends ConsumerWidget {
  /// Cree la phrase.
  const SuiviIllisible({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppPalette palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            t.remboursement.erreurSuivi,
            style: palette.inkAlert.applyTo(
              Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
            ),
          ),
          LienFleche(
            key: ClesRemboursement.relireSuivi,
            libelle: t.commun.reessayer,
            fleche: false,
            alignerEnDebut: true,
            onPress: () => ref.invalidate(mesDemandesRemboursementProvider),
          ),
        ],
      ),
    );
  }
}

/// Ce qui peut etre rendu n'a pas pu etre lu : dit, avec de quoi relire. Hors
/// ligne, le bandeau de la page dit deja pourquoi.
class RemboursementIllisible extends ConsumerWidget {
  /// Cree la phrase.
  const RemboursementIllisible({
    required this.onRelire,
    super.key,
    this.enCours = false,
  });

  /// Relit.
  final VoidCallback onRelire;

  /// Vrai pendant la relecture.
  final bool enCours;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = t.remboursement;
    if (ref.watch(horsLigneProvider).value ?? false) {
      return EtatSansDonnees(quoi: r.sansDonnees, onAction: onRelire);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          r.erreur,
          style: AppPalette.of(context).inkAlert.applyTo(
            Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
          ),
        ),
        LienFleche(
          libelle: t.commun.reessayer,
          fleche: false,
          alignerEnDebut: true,
          enCours: enCours,
          onPress: onRelire,
        ),
      ],
    );
  }
}

/// Ce qui ouvre le detail du paiement [p] : son recu quand le serveur en a un,
/// et son remboursement dessous. `null` : rien a ouvrir, la ligne se lit.
VoidCallback? ouvertureDuPaiement(
  BuildContext context,
  WidgetRef ref,
  PaiementFoyer p,
  SuiviDemandes suivi,
) {
  // Un paiement encore en confirmation n'est pas paye : rien a rendre.
  final bool remboursable = suivi.disponible && p.statutServeur == 'confirme';
  return ouvertureDuRecu(
        context,
        ref,
        p,
        suite: remboursable
            ? _bloc(
                context,
                paiementId: p.id,
                payeLe: p.date,
                remboursement: p.remboursement,
              )
            : null,
      ) ??
      (remboursable
          ? () => ouvrirPaiement(
              context,
              paiementId: p.id,
              payeLe: p.date,
              remboursement: p.remboursement,
            )
          : null);
}

/// Ouvre le detail d'un paiement sans recu : son remboursement.
void ouvrirPaiement(
  BuildContext context, {
  required String paiementId,
  required DateTime payeLe,
  RemboursementPaiement? remboursement,
}) => unawaited(
  AppBottomSheet.ouvrir<void>(
    context,
    titre: t.compte.tuteur.pagePaiements.paiementDu(date: _jour(payeLe)),
    gardeSaisie: false,
    constructeur: (BuildContext _) =>
        _bloc(context, paiementId: paiementId, remboursement: remboursement),
  ),
);

/// Le bloc d'une feuille ouverte depuis [page], dans la portee de la page.
///
/// « Demander un remboursement » ferme le detail, puis ouvre la demande :
/// jamais deux feuilles l'une sur l'autre.
Widget _bloc(
  BuildContext page, {
  required String paiementId,
  required RemboursementPaiement? remboursement,
  DateTime? payeLe,
}) => UncontrolledProviderScope(
  container: ProviderScope.containerOf(page, listen: false),
  child: BlocRemboursement(
    paiementId: paiementId,
    payeLe: payeLe,
    remboursement: remboursement,
    onDemander: (BuildContext feuille, PrevisionRemboursement prevision) {
      Navigator.of(feuille).pop();
      if (!page.mounted) return;
      unawaited(ouvrirDemandeRemboursement(page, prevision));
    },
  ),
);

/// Le remboursement dans le detail d'un paiement : ce qui a ete paye, ou en est
/// la demande, et « Demander un remboursement » s'il reste quelque chose a
/// rendre.
class BlocRemboursement extends ConsumerWidget {
  /// Cree le bloc.
  const BlocRemboursement({
    required this.paiementId,
    required this.onDemander,
    super.key,
    this.payeLe,
    this.remboursement,
  });

  /// Le paiement.
  final String paiementId;

  /// La date du paiement, quand le titre du detail ne la porte pas.
  final DateTime? payeLe;

  /// Le remboursement que porte le paiement.
  final RemboursementPaiement? remboursement;

  /// Ouvre la demande, depuis le detail.
  final void Function(BuildContext feuille, PrevisionRemboursement prevision)
  onDemander;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Les dates sont au fuseau du profil : le bloc se redessine quand il arrive.
    ref.watch(monHorlogeProvider);
    final r = t.remboursement;
    final AsyncValue<PrevisionRemboursement> lecture = ref.watch(
      previsionRemboursementProvider(paiementId),
    );
    final Object? erreur = lecture.hasError ? lecture.error : null;
    if (erreur is CapaciteIndisponible) return const SizedBox.shrink();
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle corpsDeTexte = textes.bodyMedium ?? const TextStyle();
    void relire() => ref.invalidate(previsionRemboursementProvider(paiementId));

    final List<Widget> corps;
    if (erreur is RefusRemboursement &&
        erreur.motif == MotifRefusRemboursement.acces) {
      corps = <Widget>[
        Text(r.pasPayeur, style: palette.inkMuted.applyTo(corpsDeTexte)),
      ];
    } else if (erreur != null) {
      corps = <Widget>[
        RemboursementIllisible(enCours: lecture.isLoading, onRelire: relire),
      ];
    } else if (!lecture.hasValue) {
      corps = const <Widget>[Skeleton.texte(lignes: 2)];
    } else {
      corps = _contenu(context, ref, lecture.requireValue);
    }
    return Column(
      key: ClesRemboursement.bloc,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            r.titre,
            style: palette.inkStrong.applyTo(
              textes.titleMedium ?? const TextStyle(),
            ),
          ),
        ),
        Ecart.vSm,
        ...corps,
      ],
    );
  }

  List<Widget> _contenu(
    BuildContext context,
    WidgetRef ref,
    PrevisionRemboursement p,
  ) {
    final r = t.remboursement;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle style = palette.inkStrong.applyTo(
      Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
    );
    final DemandeRemboursement? ouverte = p.demande;
    final DemandeRemboursement? demande =
        SuiviDemandes.de(ref).pour(paiementId) ??
        // La demande que la famille vient de faire, avant la relecture. Celle
        // que le serveur ecrit au depart de l'eleve n'est pas la sienne.
        (ouverte != null && ouverte.parLaFamille ? ouverte : null);
    final bool pourSoi =
        ref.watch(sessionProvider.select((SessionState s) => s.profileId)) ==
        p.eleveId;
    final DateTime? date = payeLe;
    final bool acceptee = demande?.etape.estAcceptee ?? false;
    return <Widget>[
      LigneCleValeur(
        cle: r.paye,
        detailCle: date == null ? null : _jour(date),
        valeur: formaterMontant(p.paye),
        chiffres: true,
        valeurEnFin: true,
      ),
      if (p.dejaRendu.mineur > 0 && !p.contestee)
        LigneCleValeur(
          cle: r.dejaRendu,
          valeur: formaterMontant(p.dejaRendu),
          chiffres: true,
          valeurEnFin: true,
        ),
      if (!pourSoi)
        LigneCleValeur(cle: r.eleve, valeur: p.prenom, valeurEnFin: true),
      Ecart.vSm,
      PhraseRemboursement(
        paiementId,
        remboursement: remboursement,
        demande: demande,
        avecMotif: false,
      ),
      // L'argent n'est ni rendu ni perdu : la banque le retient.
      if (p.contestee)
        Text(
          phraseCause(CauseImpossible.contestationOuverte, prevision: p),
          style: style,
        ),
      if (demande?.sortiLe case final DateTime jour)
        Text(r.classeQuittee(date: _jour(jour)), style: style)
      else if (acceptee && demande?.finLe != null)
        Text(r.dernierJour(date: dateEcheance(demande!.finLe!)), style: style),
      if (demande?.motif case final String motif)
        ..._ecrit(context, r.reponse, motif),
      if (demande?.etape == EtapeRemboursement.demandee)
        if (demande?.mot case final String mot)
          ..._ecrit(context, r.votreMessage, mot),
      if (p.peutDemander)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: LienFleche(
            key: ClesRemboursement.demander,
            libelle: r.demander,
            alignerEnDebut: true,
            onPress: () => onDemander(context, p),
          ),
        ),
    ];
  }

  /// Des mots ecrits par une personne, sous leur titre : quatre lignes, puis
  /// « Lire la suite ».
  static List<Widget> _ecrit(BuildContext context, String titre, String texte) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return <Widget>[
      Ecart.vMd,
      Text(
        titre,
        style: palette.inkMuted.applyTo(textes.labelLarge ?? const TextStyle()),
      ),
      Ecart.vXs,
      TexteToutLire.portion(
        texte,
        style: palette.inkStrong.applyTo(
          textes.bodyMedium ?? const TextStyle(),
        ),
      ),
    ];
  }
}
