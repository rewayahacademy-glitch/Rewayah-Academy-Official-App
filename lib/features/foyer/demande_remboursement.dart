// Demander le remboursement d'un paiement. La personne choisit ce qu'elle
// demande ; sous chaque choix, ce que son contrat prevoit : la somme, puis ce
// qu'il advient des cours. Ce qui ne vaut pas pour ce paiement dit pourquoi,
// sans bouton. Directeur, 24/12/2026 : « Ce qui est paye est remboursable :
// demande avec une raison, validee par la direction, visible par l'eleve, la
// famille et la direction. »
//
// Le bouton dit la consequence (« Demander et arreter les cours »). Rien n'est
// annonce avant la reponse du serveur. Une cle par feuille : un double appui, ou
// « Verifier » apres une coupure, ne fait jamais deux demandes.
//
// Aucun calcul : chaque somme et chaque date viennent du serveur.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/port_demandes_remboursement.dart';
import '../../core/finance/format_montant.dart';
import '../../core/finance/montant.dart';
import '../../core/fraicheur/avis_ephemere.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/zone_saisie.dart';
import 'ligne_membre.dart' show dateEcheance;

/// Les cles de la feuille, pour les tests.
abstract final class ClesDemandeRemboursement {
  /// Le bouton d'envoi, ou « Verifier ».
  static const Key envoyer = ValueKey<String>('demande-remboursement-envoyer');

  /// Le message a la direction.
  static const Key mot = ValueKey<String>('demande-remboursement-mot');

  /// La phrase au-dessus du bouton.
  static const Key phrase = ValueKey<String>('demande-remboursement-phrase');

  /// Une raison qui vaut pour ce paiement.
  static Key raison(RaisonRemboursement r) =>
      ValueKey<String>('demande-remboursement-${r.name}');

  /// Une raison qui ne vaut pas, avec sa cause.
  static Key impossible(RaisonRemboursement r) =>
      ValueKey<String>('demande-remboursement-non-${r.name}');

  /// Une question dont la reponse n'est pas un remboursement.
  static Key jamais(JamaisRembourse j) =>
      ValueKey<String>('demande-remboursement-${j.name}');
}

/// Le plus long message que le serveur enregistre.
const int motRemboursementMax = 1000;

/// Ouvre la demande du paiement de [prevision], deja lue. La feuille suit ce qui
/// se relit : un cours donne entre-temps change ce que le contrat prevoit.
Future<void> ouvrirDemandeRemboursement(
  BuildContext context,
  PrevisionRemboursement prevision,
) {
  final ProviderContainer portee = ProviderScope.containerOf(
    context,
    listen: false,
  );
  final _Demande etat = _Demande(prevision);
  return AppBottomSheet.ouvrir<void>(
    context,
    titre: t.remboursement.demander,
    constructeur: (BuildContext _) => LibererAvecLaFeuille(
      objets: <ChangeNotifier>[etat],
      child: UncontrolledProviderScope(
        container: portee,
        child: _Corps(etat: etat),
      ),
    ),
    actions: (BuildContext feuille) => UncontrolledProviderScope(
      container: portee,
      child: _Pied(
        etat: etat,
        onEnvoyer: () => unawaited(etat.envoyer(portee, feuille)),
      ),
    ),
  );
}

/// La demande en preparation, partagee par le corps de la feuille et son pied.
class _Demande extends ChangeNotifier {
  _Demande(this.prevision) {
    _choisirSeule();
  }

  /// Ce que le contrat prevoit, relu apres un refus.
  PrevisionRemboursement prevision;

  /// Tiree une fois par feuille, rejouee telle quelle a chaque essai.
  final String _cle = const Uuid().v4();

  /// Ce que la personne ecrit.
  final TextEditingController mot = TextEditingController();

  /// Le noeud du message : il y revient quand quelque chose y manque.
  final FocusNode noeudMot = FocusNode();

  RaisonRemboursement? _choix;

  /// L'envoi attend le serveur.
  bool enCours = false;

  /// Le serveur n'a pas repondu : la demande est peut-etre enregistree.
  bool inconnue = false;

  /// Rien ne peut partir d'ici : le bouton se retire.
  bool fermee = false;

  /// Ce qui manque au message.
  String? erreurMot;

  /// Ce qui a empeche l'envoi.
  String? message;

  bool _libere = false;

  /// Pendant l'envoi, et tant que son issue est inconnue, rien ne change : la
  /// cle rejouee doit porter la meme demande.
  bool get verrouillee => enCours || inconnue;

  /// Le cas choisi, ou `null`.
  CasRemboursement? get cas {
    for (final CasRemboursement c in prevision.possibles) {
      if (c.raison == _choix) return c;
    }
    return null;
  }

  /// Une seule raison vaut : elle se deduit, personne n'a a la choisir.
  void _choisirSeule() {
    final List<CasRemboursement> possibles = prevision.possibles;
    if (possibles.length == 1) _choix = possibles.single.raison;
  }

  void choisir(RaisonRemboursement? raison) {
    _choix = raison;
    message = null;
    erreurMot = null;
    notifyListeners();
  }

  /// La personne ecrit : ce qui manquait ne se dit plus.
  void ecrire() {
    if (erreurMot == null) return;
    erreurMot = null;
    notifyListeners();
  }

  /// Le serveur a relu ce que le contrat prevoit.
  void relue(PrevisionRemboursement p) {
    prevision = p;
    if (cas == null) {
      _choix = null;
      _choisirSeule();
    }
    notifyListeners();
  }

  Future<void> envoyer(ProviderContainer portee, BuildContext feuille) async {
    final CasRemboursement? c = cas;
    if (c == null || enCours) return;
    final d = t.remboursement.demande;
    final String texte = mot.text.trim();
    if (c.motRequis) {
      erreurMot = texte.isEmpty
          ? d.mot.requis
          : texte.runes.length > motRemboursementMax
          ? d.mot.tropLong(n: motRemboursementMax)
          : null;
      if (erreurMot != null) {
        notifyListeners();
        noeudMot.requestFocus();
        return;
      }
    }
    enCours = true;
    inconnue = false;
    message = null;
    notifyListeners();
    final AvisEphemereControleur avis = portee.read(
      avisEphemereProvider.notifier,
    );
    final String id = prevision.paiementId;
    try {
      await portee
          .read(portDemandesRemboursementProvider)
          .demander(
            paiementId: id,
            raison: c.raison,
            cle: _cle,
            mot: c.motRequis ? texte : null,
          );
      // La phrase s'ecrit sur le paiement : les listes la relisent.
      portee
        ..invalidate(mesDemandesRemboursementProvider)
        ..invalidate(previsionRemboursementProvider(id));
      avis.reussite(d.envoyee);
      if (feuille.mounted) Navigator.of(feuille).pop();
    } on RefusRemboursement catch (e) {
      _refuser(e);
      // Ce que le contrat prevoit a change depuis l'ouverture : relu.
      if (e.motif == MotifRefusRemboursement.raisonNonApplicable) {
        portee.invalidate(previsionRemboursementProvider(id));
      }
    } on CapaciteIndisponible {
      message = d.refus.indisponible;
      fermee = true;
    } on Object {
      message = d.refus.inconnu;
      inconnue = true;
      // Peut-etre enregistree : le paiement le dira, meme feuille fermee.
      portee.invalidate(mesDemandesRemboursementProvider);
    } finally {
      enCours = false;
      if (_libere) {
        // La feuille est deja fermee : ce qui a manque se dit en haut.
        final String? dit = message;
        if (dit != null) avis.echec(dit);
      } else {
        notifyListeners();
      }
    }
  }

  void _refuser(RefusRemboursement e) {
    final d = t.remboursement.demande;
    switch (e.motif) {
      case MotifRefusRemboursement.motRequis:
        erreurMot = d.mot.requis;
      case MotifRefusRemboursement.saisie:
        erreurMot = d.mot.tropLong(n: motRemboursementMax);
      case MotifRefusRemboursement.raisonRequise:
        message = d.choisir;
      case MotifRefusRemboursement.raisonNonApplicable:
        message = phraseCause(e.cause, prevision: prevision, finLe: cas?.finLe);
        _choix = null;
      case MotifRefusRemboursement.enCours:
        message = d.causes.enRoute;
        fermee = true;
      case MotifRefusRemboursement.acces:
        message = t.remboursement.pasPayeur;
        fermee = true;
      case MotifRefusRemboursement.introuvable:
        message = d.refus.introuvable;
        fermee = true;
      // Les autres refus ne parlent qu'a la direction.
      case MotifRefusRemboursement.refusInterdit:
      case MotifRefusRemboursement.sommeTropBasse:
      case MotifRefusRemboursement.sommeTropHaute:
      case MotifRefusRemboursement.choixClasseRequis:
      case MotifRefusRemboursement.referenceRequise:
      case MotifRefusRemboursement.demandeEnAttente:
      case MotifRefusRemboursement.sortieImpossible:
      case MotifRefusRemboursement.choixClasseContraire:
      case MotifRefusRemboursement.dejaRenduALInstant:
      case MotifRefusRemboursement.sommeRequise:
      case MotifRefusRemboursement.demandeur:
      case MotifRefusRemboursement.motifRequis:
      case MotifRefusRemboursement.dejaDecidee:
      case MotifRefusRemboursement.autre:
        message = d.refus.panne;
    }
  }

  @override
  void dispose() {
    _libere = true;
    mot.dispose();
    noeudMot.dispose();
    super.dispose();
  }
}

/// Le nom d'une raison, tel que celui qui paie la choisit.
String libelleRaison(RaisonRemboursement raison) {
  final r = t.remboursement.demande.raisons;
  return switch (raison) {
    RaisonRemboursement.retractation => r.retractation,
    RaisonRemboursement.pasCommence => r.pasCommence,
    RaisonRemboursement.enDouble => r.deuxFois,
    RaisonRemboursement.mauvaiseSomme => r.mauvaiseSomme,
    RaisonRemboursement.arret => r.arret,
    // Les trois dernieres ne sont jamais proposees a une famille.
    RaisonRemboursement.autre ||
    RaisonRemboursement.academieArrete ||
    RaisonRemboursement.depart ||
    RaisonRemboursement.nonPrecisee => r.autre,
  };
}

/// Ce que le contrat prevoit pour [c], en deux lignes : la somme, puis les
/// cours. « Cours », jamais « classe » : le serveur ne dit pas ici si l'eleve
/// suit une classe ou un cours individuel. [pourSoi] : la personne qui lit est
/// l'eleve.
String phrasePrevu(
  CasRemboursement c,
  PrevisionRemboursement p, {
  required bool pourSoi,
}) {
  final d = t.remboursement.demande;
  final DateTime? fin = c.finLe;
  return <String>[
    ?_somme(c),
    ?switch (c.classe) {
      EffetClasse.sort when !p.enClasse => d.classe.sortSansClasse,
      EffetClasse.sort =>
        pourSoi
            ? d.classe.sortMoi
            : d.classe.sort(dePrenom: deDevant(p.prenom)),
      EffetClasse.reste => d.classe.reste,
      EffetClasse.finDuMois =>
        fin == null ? null : d.classe.fin(date: dateEcheance(fin)),
      EffetClasse.choisir || EffetClasse.inchangee => null,
    },
  ].join('\n');
}

String? _somme(CasRemboursement c) {
  final p = t.remboursement.demande.prevu;
  if (c.raison == RaisonRemboursement.autre) return p.autre;
  final Montant? somme = c.montant;
  if (somme == null) return null;
  final String montant = formaterMontant(somme);
  final int suivies = c.seancesSuivies ?? 0;
  return switch (c.raison) {
    RaisonRemboursement.retractation =>
      suivies == 0
          ? p.retractationEntier(montant: montant)
          : p.retractation(n: suivies, montant: montant),
    RaisonRemboursement.pasCommence => p.pasCommence(montant: montant),
    RaisonRemboursement.enDouble => p.deuxFois(montant: montant),
    RaisonRemboursement.mauvaiseSomme => p.mauvaiseSomme(montant: montant),
    RaisonRemboursement.arret => p.arret(montant: montant),
    RaisonRemboursement.autre ||
    RaisonRemboursement.academieArrete ||
    RaisonRemboursement.depart ||
    RaisonRemboursement.nonPrecisee => null,
  };
}

/// Pourquoi une raison ne vaut pas pour ce paiement. [finLe] : jusqu'a quand
/// les cours d'un mois commence continuent.
String phraseCause(
  CauseImpossible? cause, {
  required PrevisionRemboursement prevision,
  DateTime? finLe,
}) {
  final c = t.remboursement.demande.causes;
  final DateTime? finDelai = prevision.finDelai;
  return switch (cause) {
    CauseImpossible.delaiPasse =>
      finDelai == null
          ? c.delaiPasseSansDate
          : c.delaiPasse(date: _dernierJour(finDelai)),
    CauseImpossible.coursCommences => c.coursCommences,
    CauseImpossible.unSeulPaiement => c.unSeulPaiement,
    CauseImpossible.paieUnMois => c.paieUnMois,
    CauseImpossible.sommeConforme => c.sommeConforme,
    CauseImpossible.moisCommence =>
      finLe == null
          ? c.moisCommenceSansDate
          : c.moisCommence(date: dateEcheance(finLe)),
    CauseImpossible.dejaRendu => c.dejaRendu,
    CauseImpossible.enCours => c.enRoute,
    CauseImpossible.rienARendre => c.rienARendre,
    CauseImpossible.contestationOuverte => c.contestee,
    CauseImpossible.inconnue || null => c.inconnue,
  };
}

/// Le dernier jour entier du delai, en toutes lettres.
String _dernierJour(DateTime finDelai) =>
    dateEcheance(dernierJourDuDelai(finDelai, jourChezMoi));

/// Le verbe du bouton dit ce qui suit l'acceptation.
String _verbe(CasRemboursement c, PrevisionRemboursement p) {
  final b = t.remboursement.demande.boutons;
  final DateTime? fin = c.finLe;
  return switch (c.classe) {
    EffetClasse.sort when p.enClasse => b.quitter,
    EffetClasse.finDuMois when fin != null => b.arreter(
      date: dateEcheance(fin),
    ),
    EffetClasse.choisir => b.envoyer,
    EffetClasse.sort ||
    EffetClasse.finDuMois ||
    EffetClasse.reste ||
    EffetClasse.inchangee => b.demander,
  };
}

class _Corps extends ConsumerStatefulWidget {
  const _Corps({required this.etat});

  final _Demande etat;

  @override
  ConsumerState<_Corps> createState() => _EtatCorps();
}

class _EtatCorps extends ConsumerState<_Corps> {
  final GlobalKey _champ = GlobalKey();

  void _choisir(ReponseChoix r) {
    final RaisonRemboursement? raison = RaisonRemboursement.deCode(
      r.valeurs.firstOrNull,
    );
    widget.etat.choisir(raison);
    if (!(widget.etat.cas?.motRequis ?? false)) return;
    // Le message s'ouvre sous les cartes : il vient a l'ecran.
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      final BuildContext? champ = _champ.currentContext;
      if (champ == null || !champ.mounted) return;
      unawaited(
        Scrollable.ensureVisible(
          champ,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    // Les dates sont au fuseau du profil.
    ref.watch(monHorlogeProvider);
    ref.listen(
      previsionRemboursementProvider(widget.etat.prevision.paiementId),
      (
        AsyncValue<PrevisionRemboursement>? _,
        AsyncValue<PrevisionRemboursement> lue,
      ) {
        // Pendant l'envoi, la demande ne change pas sous la personne.
        if (lue.isLoading || lue.hasError || widget.etat.verrouillee) return;
        if (lue.value case final PrevisionRemboursement p) widget.etat.relue(p);
      },
    );
    return ListenableBuilder(
      listenable: widget.etat,
      builder: (BuildContext context, Widget? _) => AbsorbPointer(
        absorbing: widget.etat.verrouillee,
        child: ExcludeFocus(
          excluding: widget.etat.verrouillee,
          child: _contenu(context),
        ),
      ),
    );
  }

  Widget _contenu(BuildContext context) {
    final _Demande etat = widget.etat;
    final PrevisionRemboursement p = etat.prevision;
    final d = t.remboursement.demande;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle corps = textes.bodyMedium ?? const TextStyle();
    final TextStyle titre = palette.inkStrong.applyTo(
      textes.titleSmall ?? const TextStyle(),
    );
    final bool pourSoi =
        ref.watch(sessionProvider.select((SessionState s) => s.profileId)) ==
        p.eleveId;
    final List<CasRemboursement> possibles = p.possibles;
    final CasRemboursement? cas = etat.cas;
    final DateTime? finDelai = p.finDelai;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LigneCleValeur(
          cle: t.compte.tuteur.pagePaiements.paiementDu(
            date: dateEcheance(jourChezMoi(p.payeLe)),
          ),
          detailCle: pourSoi ? null : p.prenom,
          valeur: formaterMontant(p.paye),
          chiffres: true,
          valeurEnFin: true,
        ),
        if (p.dejaRendu.mineur > 0 && !p.contestee)
          LigneCleValeur(
            cle: t.remboursement.dejaRendu,
            valeur: formaterMontant(p.dejaRendu),
            chiffres: true,
            valeurEnFin: true,
          ),
        if (p.dansDelai && finDelai != null) ...<Widget>[
          Ecart.vMd,
          Text(
            d.delai(date: _dernierJour(finDelai)),
            style: palette.inkStrong.applyTo(corps),
          ),
        ],
        if (possibles.length > 1) ...<Widget>[
          Ecart.vXl,
          Semantics(header: true, child: Text(d.question, style: titre)),
          Ecart.vMd,
          ChoiceCardGroup(
            // Les raisons qui valent ont change : le choix repart de zero.
            key: ValueKey<String>(
              possibles.map((CasRemboursement c) => c.raison.code).join(' '),
            ),
            compacte: true,
            autoriserSaisieLibre: false,
            valeurInitiale: cas == null
                ? null
                : ReponseChoix(valeurs: <String>{cas.raison.code}),
            options: <OptionChoix>[
              for (final CasRemboursement c in possibles)
                OptionChoix(
                  cle: ClesDemandeRemboursement.raison(c.raison),
                  valeur: c.raison.code,
                  libelle: libelleRaison(c.raison),
                  description: phrasePrevu(c, p, pourSoi: pourSoi),
                ),
            ],
            onChange: _choisir,
          ),
        ] else if (cas != null) ...<Widget>[
          // Une seule raison vaut : ce que le contrat prevoit, sans carte.
          Ecart.vXl,
          Text(
            phrasePrevu(cas, p, pourSoi: pourSoi),
            style: palette.inkStrong.applyTo(corps),
          ),
          Ecart.vLg,
        ],
        if (cas?.motRequis ?? false)
          ZoneSaisie(
            key: _champ,
            cleChamp: ClesDemandeRemboursement.mot,
            controleur: etat.mot,
            noeud: etat.noeudMot,
            libelle: d.mot.champ,
            erreur: etat.erreurMot,
            minLignes: 3,
            lectureSeule: etat.verrouillee,
            sensDeLaFrappe: true,
            onChanged: (String _) => etat.ecrire(),
          ),
        ..._ailleurs(context, p, titre),
      ],
    );
  }

  /// Ce qui ne vaut pas pour ce paiement, et pourquoi : des lignes a lire.
  List<Widget> _ailleurs(
    BuildContext context,
    PrevisionRemboursement p,
    TextStyle titre,
  ) {
    final d = t.remboursement.demande;
    final List<LigneRubrique> lignes = <LigneRubrique>[
      for (final CasRemboursement c in p.impossibles)
        LigneRubrique(
          cle: ClesDemandeRemboursement.impossible(c.raison),
          libelle: libelleRaison(c.raison),
          legende: phraseCause(c.cause, prevision: p, finLe: c.finLe),
        ),
      for (final JamaisRembourse j in p.jamais)
        LigneRubrique(
          cle: ClesDemandeRemboursement.jamais(j),
          libelle: switch (j) {
            JamaisRembourse.seanceManquee => d.jamais.seanceManquee,
            JamaisRembourse.seanceAnnulee => d.jamais.seanceAnnulee,
          },
          legende: switch (j) {
            JamaisRembourse.seanceManquee => d.jamais.seanceManqueePhrase,
            JamaisRembourse.seanceAnnulee => d.jamais.seanceAnnuleePhrase,
          },
        ),
    ];
    if (lignes.isEmpty) return const <Widget>[];
    return <Widget>[
      Ecart.vXl,
      Semantics(header: true, child: Text(d.ailleurs.titre, style: titre)),
      Ecart.vXs,
      Text(
        d.ailleurs.aide,
        style: AppPalette.of(context).inkMuted.applyTo(
          Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
        ),
      ),
      Ecart.vMd,
      GroupeReglages(lignes: lignes),
    ];
  }
}

/// Le pied de la feuille : ce qui se passera, puis le bouton. Il reste au-dessus
/// du clavier.
class _Pied extends ConsumerWidget {
  const _Pied({required this.etat, required this.onEnvoyer});

  final _Demande etat;
  final VoidCallback onEnvoyer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    return ListenableBuilder(
      listenable: etat,
      builder: (BuildContext context, Widget? _) {
        final d = t.remboursement.demande;
        final AppPalette palette = AppPalette.of(context);
        final TextStyle base =
            Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
        final PrevisionRemboursement p = etat.prevision;
        final CasRemboursement? cas = etat.cas;
        final String? message = etat.message;
        final String phrase =
            message ??
            (horsLigne
                ? d.horsLigne
                : cas != null
                ? d.attend
                : p.possibles.isNotEmpty
                ? d.choisir
                // Tout vient d'etre rendu : il ne reste rien a choisir.
                : phraseCause(p.impossibles.firstOrNull?.cause, prevision: p));
        // « Verifier » reste sous la phrase qui le nomme, reseau ou non.
        final bool agir =
            cas != null && !etat.fermee && (!horsLigne || etat.inconnue);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // En pleine fenetre, le corps s'arrete au ras du pied.
            Ecart.vMd,
            Semantics(
              liveRegion: message != null,
              child: Text(
                phrase,
                key: ClesDemandeRemboursement.phrase,
                style: message == null
                    ? palette.inkMuted.applyTo(base)
                    : palette.inkAlert.applyTo(base),
              ),
            ),
            if (agir) ...<Widget>[
              Ecart.vMd,
              ActionPrincipale(
                key: ClesDemandeRemboursement.envoyer,
                libelle: etat.inconnue ? d.boutons.verifier : _verbe(cas, p),
                enCours: etat.enCours,
                onPress: onEnvoyer,
              ),
            ],
          ],
        );
      },
    );
  }
}
