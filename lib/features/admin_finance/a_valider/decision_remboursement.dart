// La direction decide un remboursement, puis lit ou il en est. Directeur,
// 24/12/2026 : « Ce qui est paye est remboursable : demande avec une raison,
// validee par la direction, visible par l'eleve, la famille et la direction. »
//
// La feuille dit qui demande et pourquoi, le paiement, la somme que le contrat
// prevoit et ce que devient la classe, avant tout bouton. Accepter passe par la
// seconde confirmation demandee par le directeur le 02/11/2026. Quand l'argent
// repart par carte, l'envoi suit l'accord ; puis la demande est relue, et la
// feuille dit l'etape que le serveur rend : jamais « rembourse » avant.
//
// Une cle par decision : un double appui, ou « Verifier » apres une coupure, ne
// decide pas deux fois. Un envoi que la banque a refuse se relance avec une cle
// neuve, et le serveur garde la meme somme. Un envoi reste sans reponse du
// prestataire se verifie : le meme envoi est rejoue, et ne part qu'une fois.
//
// Aucun calcul : sommes et dates viennent du serveur.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/admin/personnes_modifiees.dart';
import '../../../core/capacites/capacite_indisponible.dart';
import '../../../core/capacites/port_demandes_remboursement.dart';
import '../../../core/capacites/port_remboursements_direction.dart';
import '../../../core/capacites/port_validations_finance.dart';
import '../../../core/comptable/statuts_comptable.dart';
import '../../../core/finance/format_montant.dart';
import '../../../core/finance/montant.dart';
import '../../../core/fraicheur/avis_ephemere.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/reseau/service_reseau.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/action_principale.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/bandeau_attention.dart';
import '../../../core/widgets/comptable/ligne_activite.dart' show dateComptable;
import '../../../core/widgets/confirm_destructive.dart';
import '../../../core/widgets/ligne_cle_valeur.dart';
import '../../../core/widgets/montant_argent.dart';
import '../../../core/widgets/montant_sensible.dart';
import '../../../core/widgets/pastilles_comptable.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/texte_tout_lire.dart';
import '../../../core/widgets/zone_saisie.dart';
import '../paiements/paiements_page.dart'
    show elevesPourPaiementProvider, remboursementsAValiderProvider;
import '../paiements/remboursement_direction.dart'
    show elevesRemboursablesProvider, paiementsRemboursablesProvider;
import 'a_valider_page.dart'
    show
        demandesValidationProvider,
        estSaPropreDemande,
        libelleNatureValidation;
import 'formulaire_remboursement.dart';

/// Les cles de la feuille, pour les tests.
abstract final class ClesDecisionRemboursement {
  /// Le bouton qui accepte, confirme un refus, verifie, envoie ou relance.
  static const Key agir = ValueKey<String>('decision-remboursement-agir');

  /// « Refuser ».
  static const Key refuser = ValueKey<String>('decision-remboursement-refuser');

  /// Pourquoi la direction refuse.
  static const Key motifRefus = ValueKey<String>(
    'decision-remboursement-motif-refus',
  );

  /// Ou en est la demande.
  static const Key etape = ValueKey<String>('decision-remboursement-etape');

  /// La phrase au-dessus des boutons.
  static const Key phrase = ValueKey<String>('decision-remboursement-phrase');

  /// Ou faire quitter sa classe a l'eleve sans rendre d'argent.
  static const Key classeSeule = ValueKey<String>(
    'decision-remboursement-classe-seule',
  );
}

/// Ouvre [demande] : la decision tant qu'elle attend, puis ou elle en est. Rend
/// `true` quand quelque chose a change au serveur ; les listes sont deja relues.
Future<bool> ouvrirDecisionRemboursement(
  BuildContext context,
  DemandeValidation demande,
) async {
  final ProviderContainer portee = ProviderScope.containerOf(
    context,
    listen: false,
  );
  final GesteRemboursement geste = GesteRemboursement(portee, demande: demande);
  await AppBottomSheet.ouvrir<void>(
    context,
    titre: t.remboursement.titre,
    constructeur: (BuildContext _) => LibererAvecLaFeuille(
      objets: <ChangeNotifier>[geste],
      child: UncontrolledProviderScope(
        container: portee,
        child: DemandeDecidee(geste: geste),
      ),
    ),
    actions: (BuildContext _) => UncontrolledProviderScope(
      container: portee,
      child: PiedRemboursement(geste: geste),
    ),
  );
  return geste.change;
}

/// Ce que la direction fait d'un remboursement, partage par le corps d'une
/// feuille et son pied.
class GesteRemboursement extends ChangeNotifier {
  /// Cree le geste. Sans [demande] : la direction rend d'elle-meme.
  GesteRemboursement(this._portee, {DemandeValidation? demande}) {
    if (demande != null) _poser(demande);
  }

  final ProviderContainer _portee;

  DemandeValidation? _demande;

  /// La demande, telle que le serveur l'a rendue la derniere fois.
  DemandeValidation? get demande => _demande;

  /// Gardee jusqu'a la fin de la feuille : ses champs peuvent disparaitre puis
  /// revenir.
  SaisieRemboursement? _saisie;
  bool _saisieOuverte = false;

  /// Ce que la direction choisit et ecrit avant d'accepter ; `null` quand elle
  /// n'a rien a accepter.
  SaisieRemboursement? get saisie => _saisieOuverte ? _saisie : null;

  /// Tiree une fois, rejouee telle quelle jusqu'a une reponse du serveur.
  final String _cle = const Uuid().v4();

  /// Celle d'une relance, gardee tant que son issue est inconnue.
  String? _cleRelance;

  /// Le dernier geste envoye, pour « Verifier ».
  Future<DemandeValidation> Function()? _dernier;

  /// Ce que dit l'envoi quand la demande n'a pas pu etre relue apres lui.
  EtapeRemboursement? _etapeSue;

  /// Vrai pendant que la seconde confirmation est ouverte.
  bool _question = false;

  bool _libere = false;

  /// Pourquoi la direction refuse.
  final TextEditingController motifRefus = TextEditingController();

  /// Le noeud du motif d'un refus.
  final FocusNode noeudRefus = FocusNode();

  /// Ce qui manque au motif d'un refus.
  String? erreurRefus;

  /// Vrai quand la direction ecrit pourquoi elle refuse.
  bool refuse = false;

  /// Le geste attend le serveur.
  bool enCours = false;

  /// Le serveur n'a pas repondu : la decision est peut-etre enregistree.
  bool inconnue = false;

  /// Rien ne peut partir d'ici : les boutons se retirent.
  bool fermee = false;

  /// Ce qui a empeche le geste.
  String? message;

  /// Vrai quand quelque chose a change au serveur.
  bool change = false;

  /// Vrai quand la decision refusee faisait quitter sa classe a l'eleve.
  bool _sortait = false;

  /// Vrai quand le remboursement deja accorde laisse l'eleve dans sa classe,
  /// alors que la direction voulait qu'il la quitte : cela se fait sans argent,
  /// depuis son dossier.
  bool get sortieSeule =>
      _sortait && (_demande?.remboursement?.enClasse ?? false);

  /// Tant que l'issue est inconnue, rien ne change : la cle rejouee doit porter
  /// la meme decision.
  bool get verrouille => enCours || inconnue;

  /// Vrai aussi pendant la seconde confirmation : la somme qu'elle annonce ne
  /// bouge pas sous elle.
  @protected
  bool get engage => verrouille || _question;

  /// Vrai quand la feuille est fermee.
  @protected
  bool get libere => _libere;

  /// Ou en est la demande.
  EtapeRemboursement? get etape => _etapeSue ?? _demande?.remboursement?.etape;

  /// Vrai quand la demande attend une decision.
  bool get ouverte => _demande?.etat == EtatDemandeValidation.enAttente;

  /// Vrai quand une demande acceptee attend son envoi, ou sa relance.
  bool get attendEnvoi =>
      _etapeSue == null &&
      !ouverte &&
      (_demande?.remboursement?.attendEnvoi ?? false);

  /// Vrai quand personne ne sait si l'envoi est parti.
  bool get envoiIncertain =>
      attendEnvoi && _demande?.remboursement?.incertainLe != null;

  /// La direction rend d'elle-meme : voici ce que le serveur dit de la raison
  /// choisie, ou `null` tant qu'elle n'a pas choisi.
  @protected
  void preparer(RegleSaisie? regle) {
    _ouvrirSaisie(regle);
    notifyListeners();
  }

  /// L'eleve dont l'argent est rendu.
  @protected
  String? get eleveId => _demande?.objetId;

  /// La direction rend d'elle-meme, et ce que la feuille montrait a change :
  /// relit le paiement. [deZero] : la raison se choisit de nouveau.
  @protected
  Future<void> relirePaiement({bool deZero = false}) async {}

  /// Plus rien n'attend : ce qui s'est relu pendant le geste peut se poser.
  @protected
  void auRepos() {}

  void _poser(DemandeValidation d) {
    _demande = d;
    _etapeSue = null;
    final RemboursementAValider? r = d.remboursement;
    _ouvrirSaisie(
      r != null && ouverte && r.peutAccepter
          ? RegleSaisie.deLaDemande(r)
          : null,
    );
  }

  void _ouvrirSaisie(RegleSaisie? regle) {
    _saisieOuverte = regle != null;
    if (regle == null) return;
    if (_saisie case final SaisieRemboursement s) {
      s.poser(regle);
    } else {
      _saisie = SaisieRemboursement(regle);
    }
  }

  PortRemboursementsDirection get _port =>
      _portee.read(portRemboursementsDirectionProvider);

  /// Accepte la demande, apres la seconde confirmation. [context] : le pied de
  /// la feuille.
  Future<void> accepter(BuildContext context) async {
    final DemandeValidation? d = _demande;
    if (d == null) return;
    await _confirmer(
      context,
      eleve: d.objet,
      geste: (_Decision x) => _port.decider(
        demandeId: d.id,
        accepter: true,
        cle: _cle,
        montant: x.montant,
        resteEnClasse: x.resteEnClasse,
        motif: x.mots,
        reference: x.reference,
      ),
    );
  }

  /// Rend d'elle-meme le paiement [paiementId] de [eleve].
  @protected
  Future<void> rendre(
    BuildContext context, {
    required String paiementId,
    required RaisonRemboursement raison,
    required String eleve,
  }) => _confirmer(
    context,
    eleve: eleve,
    geste: (_Decision x) => _port.rendre(
      paiementId: paiementId,
      raison: raison,
      cle: _cle,
      montant: x.montant,
      mot: x.mots,
      resteEnClasse: x.resteEnClasse,
      reference: x.reference,
    ),
  );

  /// La seconde confirmation : elle redit la somme et ce qui suivra. « Annuler »
  /// a le focus ; un double appui n'en ouvre pas une deuxieme.
  Future<void> _confirmer(
    BuildContext context, {
    required String eleve,
    required Future<DemandeValidation> Function(_Decision decision) geste,
  }) async {
    final SaisieRemboursement? s = saisie;
    if (s == null || engage || !s.verifier(context)) return;
    final Montant? montant = s.montant;
    if (montant == null) return;
    // Lue une fois : « Verifier » rejoue exactement cette decision.
    final _Decision decision = (
      montant: montant,
      resteEnClasse: s.resteEnClasse,
      mots: s.motifEcrit,
      reference: s.referenceEcrite,
    );
    final p = t.admin.finance.pai;
    final b = t.remboursement.direction.boutons;
    final String somme = formaterMontant(montant);
    final bool parCarte = s.regle.parCarte;
    _question = true;
    final bool oui = await ConfirmDestructive.demander(
      context,
      question: parCarte
          ? p.rembQuestion(montant: somme, prenom: eleve)
          : b.noterQuestion(montant: somme, eleve: eleve),
      consequence: _consequence(s),
      libelleConfirmer: parCarte ? p.rembOui : b.noterOui,
      annulerParDefaut: true,
    );
    _question = false;
    if (_libere) return;
    if (!oui) return auRepos();
    await _agir(() => geste(decision));
  }

  /// La direction refuse : elle ecrit d'abord pourquoi.
  void commencerRefus() {
    refuse = true;
    message = null;
    notifyListeners();
  }

  /// Elle renonce a refuser.
  void quitterRefus() {
    refuse = false;
    erreurRefus = null;
    message = null;
    notifyListeners();
  }

  /// La direction ecrit : ce qui manquait ne se dit plus.
  void ecrireRefus() {
    if (erreurRefus == null) return;
    erreurRefus = null;
    notifyListeners();
  }

  /// Refuse la demande, avec le motif ecrit.
  Future<void> confirmerRefus() async {
    final DemandeValidation? d = _demande;
    if (d == null || verrouille) return;
    erreurRefus = erreurMotifRefus(motifRefus);
    if (erreurRefus != null) {
      notifyListeners();
      noeudRefus.requestFocus();
      return;
    }
    final String motif = motifRefus.text.trim();
    await _agir(
      () => _port.decider(
        demandeId: d.id,
        accepter: false,
        cle: _cle,
        motif: motif,
      ),
    );
  }

  /// Rejoue le dernier geste avec la meme cle : le serveur rend ce qu'il a deja
  /// enregistre, ou l'enregistre une seule fois.
  Future<void> verifier() async {
    final Future<DemandeValidation> Function()? geste = _dernier;
    if (geste != null && !enCours) await _agir(geste);
  }

  /// Envoie l'argent d'une demande acceptee, ou relance un envoi que la banque a
  /// refuse.
  Future<void> envoyer() async {
    final DemandeValidation? d = _demande;
    if (d == null || verrouille) return;
    if (d.remboursement?.aEnvoyer ?? false) {
      _commencer();
      try {
        await _envoyer();
      } finally {
        _finir();
      }
      return;
    }
    final String cle = _cleRelance ??= const Uuid().v4();
    await _agir(() => _port.decider(demandeId: d.id, accepter: true, cle: cle));
    if (!inconnue) _cleRelance = null;
  }

  void _commencer() {
    enCours = true;
    inconnue = false;
    message = null;
    notifyListeners();
  }

  Future<void> _agir(Future<DemandeValidation> Function() geste) async {
    if (enCours) return;
    _dernier = geste;
    _commencer();
    final m = t.remboursement.direction.manque;
    try {
      _recevoir(await geste());
      refuse = false;
      if (_demande?.remboursement?.aEnvoyer ?? false) await _envoyer();
    } on RefusRemboursement catch (e) {
      await _refuser(e);
    } on CapaciteIndisponible {
      message = m.indisponible;
      fermee = true;
    } on Object {
      message = m.inconnu;
      inconnue = true;
      // Peut-etre enregistree : les listes disent ce que le serveur en sait.
      relireRemboursements(_portee);
    } finally {
      _finir();
    }
  }

  void _finir() {
    enCours = false;
    if (!_libere) {
      if (!inconnue) auRepos();
      notifyListeners();
      return;
    }
    // La feuille est deja fermee : l'issue se dit en haut de l'ecran.
    final AvisEphemereControleur avis = _portee.read(
      avisEphemereProvider.notifier,
    );
    final EtapeDite? dite = etapeDite(_demande, sue: _etapeSue);
    if (inconnue) {
      // « Verifier » a disparu avec la feuille.
      avis.echec(t.remboursement.direction.manque.inconnuFerme);
    } else if (message case final String m) {
      avis.echec(m);
    } else if (dite != null) {
      final String phrase = '${dite.titre}. ${dite.phrase}';
      dite.ton == TonEtat.alerte || dite.ton == TonEtat.avertissement
          ? avis.echec(phrase)
          : avis.reussite(phrase);
    }
  }

  /// Le serveur a rendu la demande : la feuille la montre, les listes et les
  /// compteurs se relisent.
  void _recevoir(DemandeValidation d) {
    final bool dejaParti = _depart(_demande?.remboursement);
    if (!_libere) {
      _poser(d);
    } else {
      _demande = d;
      _etapeSue = null;
    }
    change = true;
    final RemboursementAValider? r = d.remboursement;
    relireRemboursements(_portee);
    if (d.objetId case final String eleve) {
      _portee.invalidate(paiementsRemboursablesProvider(eleve));
    }
    if (r == null) return;
    _portee.invalidate(previsionRemboursementProvider(r.paiementId));
    // Sa fiche et les effectifs changent partout, une seule fois.
    if (_depart(r) && !dejaParti) {
      _portee.read(personnesModifieesProvider.notifier).signaler();
    }
  }

  /// Vrai quand l'eleve a quitte sa classe, ou que son depart est enregistre.
  static bool _depart(RemboursementAValider? r) =>
      r != null &&
      (r.sortiLe != null || (r.etape.estAcceptee && r.finLe != null));

  /// Envoie, puis relit la demande : l'etape affichee est celle du serveur. Un
  /// envoi refuse par la banque et un envoi parti sans reponse ne se
  /// distinguent que la.
  Future<void> _envoyer() async {
    final String? id = _demande?.remboursement?.envoiId;
    if (id == null) return;
    final m = t.remboursement.direction.manque;
    final bool verifiait = envoiIncertain;
    String rate = verifiait ? m.verification : t.admin.finance.pai.rembErreur;
    IssueRemboursement? issue;
    try {
      issue = await _port.envoyer(id);
    } on CapaciteIndisponible {
      // La fonction n'a rien tente cette fois-ci.
      if (!verifiait) rate = m.pasParti;
    } on Object {
      issue = null;
    }
    if (await _relire() == _Relecture.lue) {
      // Toujours a envoyer : la personne sait que rien n'est confirme. Un doute
      // qui vient de naitre se lit deja sur la demande.
      if ((_demande?.remboursement?.aEnvoyer ?? false) &&
          (verifiait || !envoiIncertain)) {
        message = rate;
      }
      return;
    }
    switch (issue) {
      case IssueRemboursement.envoye:
        _etapeSue = EtapeRemboursement.envoyee;
      case IssueRemboursement.rembourse:
        _etapeSue = EtapeRemboursement.remboursee;
      case IssueRemboursement.refuse || null:
        message = rate;
    }
  }

  /// La demande [id] de cet eleve, telle que le serveur la rend maintenant ;
  /// `null` s'il n'y en a pas. Une lecture ratee remonte.
  @protected
  Future<DemandeValidation?> chercher(String id) async {
    final List<DemandeValidation> lues = await _portee
        .read(portValidationsFinanceProvider)
        .demandes(
          FiltreDemandesValidation(
            nature: NatureDemandeValidation.remboursement,
            objetId: eleveId,
          ),
        );
    for (final DemandeValidation d in lues) {
      if (d.id == id) return d;
    }
    return null;
  }

  Future<_Relecture> _relire() async {
    final DemandeValidation? d = _demande;
    if (d == null) return _Relecture.ratee;
    try {
      final DemandeValidation? lue = await chercher(d.id);
      if (lue == null) return _Relecture.absente;
      _recevoir(lue);
      return _Relecture.lue;
    } on Object {
      return _Relecture.ratee;
    }
  }

  /// Le remboursement [id] vient d'etre accorde sur ce paiement : la feuille le
  /// montre a la place de ce qui se preparait. S'il ne se lit pas, le paiement
  /// est relu et tout se choisit de nouveau : la meme somme, renvoyee d'un appui
  /// un peu plus tard, partirait une seconde fois.
  Future<void> _montrerDejaAccorde(String? id) async {
    final SaisieRemboursement? s = saisie;
    _sortait =
        s != null &&
        (s.resteEnClasse == false || s.regle.classe == EffetClasse.sort);
    DemandeValidation? accorde;
    try {
      if (id != null) accorde = await chercher(id);
    } on Object {
      // Le refus se dit de toute facon, au pied de la feuille.
    }
    if (accorde != null) {
      _recevoir(accorde);
      return;
    }
    relireRemboursements(_portee);
    await relirePaiement(deZero: true);
    if (!_libere) _saisie?.vider();
  }

  /// Le serveur a refuse : rien n'est enregistre. Chaque refus a sa phrase, sous
  /// le champ quand il en vient.
  Future<void> _refuser(RefusRemboursement e) async {
    final d = t.remboursement.direction;
    final MotifRefusRemboursement motif = e.motif;
    final SaisieRemboursement? avant = saisie;
    final Montant? conseille = avant?.regle.conseille;
    final bool intacte = avant != null && !avant.sommeChangee;
    final bool somme =
        motif == MotifRefusRemboursement.sommeTropBasse ||
        motif == MotifRefusRemboursement.sommeTropHaute ||
        // Le motif n'etait pas demande ici : la somme conseillee a baisse.
        (motif == MotifRefusRemboursement.motifRequis &&
            avant != null &&
            !refuse &&
            !avant.motifRequis);
    // Ce que la feuille montrait a change depuis son ouverture : relu.
    final bool relire =
        somme ||
        switch (motif) {
          MotifRefusRemboursement.raisonNonApplicable ||
          MotifRefusRemboursement.enCours ||
          MotifRefusRemboursement.refusInterdit ||
          MotifRefusRemboursement.demandeEnAttente ||
          MotifRefusRemboursement.choixClasseContraire ||
          MotifRefusRemboursement.dejaRenduALInstant ||
          MotifRefusRemboursement.dejaDecidee => true,
          _ => false,
        };
    final bool accorde = motif == MotifRefusRemboursement.dejaRenduALInstant;
    if (_demande == null) {
      if (accorde) {
        await _montrerDejaAccorde(e.demandeId);
      } else if (relire) {
        await relirePaiement();
      }
    } else if (relire) {
      if (await _relire() == _Relecture.absente) {
        message = d.manque.fermee;
        fermee = true;
        return;
      }
      // Un remboursement vient d'etre accorde sur ce paiement : la direction le
      // relit avant toute autre decision, et y revient ensuite.
      if (accorde) fermee = true;
    }
    if (_libere) {
      message = _phraseRefus(e);
      return;
    }
    final SaisieRemboursement? s = saisie;
    // Personne n'avait touche a la somme : elle suit le serveur, et rien ne part
    // sans que la direction l'ait lue.
    if (somme && intacte && s != null && s.regle.conseille != conseille) {
      message = d.manque.sommeChangee;
      return;
    }
    switch (motif) {
      case MotifRefusRemboursement.sommeTropBasse ||
              MotifRefusRemboursement.sommeTropHaute
          when s != null && e.mineur != 0 && !s.regle.sommeFixe:
        s.refuser(sommeRefusee: _phraseRefus(e));
        s.noeudSomme.requestFocus();
      case MotifRefusRemboursement.sommeRequise
          when s != null && !s.regle.sommeFixe:
        s.refuser(sommeRefusee: d.manque.somme);
        s.noeudSomme.requestFocus();
      case MotifRefusRemboursement.motifRequis when refuse:
        erreurRefus = d.manque.motifRefus;
        noeudRefus.requestFocus();
      case MotifRefusRemboursement.motifRequis ||
              MotifRefusRemboursement.motRequis
          when s != null && s.motifRequis:
        s.refuser(motifManque: true);
        s.noeudMotif.requestFocus();
      case MotifRefusRemboursement.choixClasseRequis
          when s != null && s.regle.choixClasse:
        s.refuser(classe: d.manque.classe);
      case MotifRefusRemboursement.referenceRequise
          when s != null && !s.regle.parCarte:
        s.refuser(referenceManque: true);
        s.noeudReference.requestFocus();
      case MotifRefusRemboursement.refusInterdit:
        refuse = false;
        message = _phraseRefus(e);
      case MotifRefusRemboursement.demandeur ||
          MotifRefusRemboursement.acces ||
          MotifRefusRemboursement.introuvable:
        message = _phraseRefus(e);
        fermee = true;
      default:
        message = _phraseRefus(e);
    }
  }

  String _phraseRefus(RefusRemboursement e) {
    final d = t.remboursement.direction;
    final m = d.manque;
    final String? devise =
        _saisie?.regle.reste.devise ?? _demande?.montant.devise;
    final Montant? borne = switch ((e.mineur, devise)) {
      (final int x, final String d) => Montant(x, d),
      _ => null,
    };
    return switch (e.motif) {
      MotifRefusRemboursement.raisonRequise => m.raison,
      MotifRefusRemboursement.raisonNonApplicable => m.raisonNonApplicable,
      MotifRefusRemboursement.motRequis => m.mot,
      MotifRefusRemboursement.enCours => m.enCours,
      MotifRefusRemboursement.refusInterdit => d.refus.interdit,
      MotifRefusRemboursement.sommeTropBasse when borne != null => m.tropBas(
        montant: formaterMontant(borne),
      ),
      MotifRefusRemboursement.sommeTropHaute
          when borne != null && borne.mineur > 0 =>
        m.tropHaut(montant: formaterMontant(borne)),
      MotifRefusRemboursement.sommeTropHaute => m.plusRien,
      MotifRefusRemboursement.choixClasseRequis => m.classe,
      MotifRefusRemboursement.referenceRequise => m.reference,
      MotifRefusRemboursement.demandeEnAttente => m.demandeEnAttente,
      MotifRefusRemboursement.sortieImpossible => m.sortie,
      MotifRefusRemboursement.choixClasseContraire => m.classeContraire,
      MotifRefusRemboursement.dejaRenduALInstant => m.dejaAccorde,
      MotifRefusRemboursement.sommeRequise => m.somme,
      MotifRefusRemboursement.demandeur =>
        t.comptable.validation.refusDemandeur,
      MotifRefusRemboursement.motifRequis => refuse ? m.motifRefus : m.motif,
      MotifRefusRemboursement.dejaDecidee => m.dejaDecidee,
      MotifRefusRemboursement.saisie => m.tropLong(n: motifRemboursementMax),
      MotifRefusRemboursement.introuvable =>
        _demande == null ? m.paiementIntrouvable : m.fermee,
      MotifRefusRemboursement.acces => m.acces,
      MotifRefusRemboursement.sommeTropBasse ||
      MotifRefusRemboursement.autre => m.panne,
    };
  }

  @override
  void dispose() {
    _libere = true;
    _saisie?.dispose();
    motifRefus.dispose();
    noeudRefus.dispose();
    super.dispose();
  }
}

enum _Relecture { lue, absente, ratee }

/// Ce que la direction a decide, tel qu'elle l'a confirme.
typedef _Decision = ({
  Montant montant,
  bool? resteEnClasse,
  String? mots,
  String? reference,
});

/// Relit ce que les listes disent des remboursements : a decider, a envoyer,
/// eleves qui ont encore une somme a recevoir, reste a payer.
void relireRemboursements(ProviderContainer portee) => portee
  ..invalidate(demandesValidationProvider)
  ..invalidate(remboursementsAValiderProvider)
  ..invalidate(elevesPourPaiementProvider)
  ..invalidate(elevesRemboursablesProvider);

/// Ce qui suivra l'accord, redit dans la seconde confirmation.
String _consequence(SaisieRemboursement s) {
  final d = t.remboursement.direction;
  final RegleSaisie regle = s.regle;
  final String? classe = switch (s.resteEnClasse) {
    true => regle.enClasse ? d.consequence.garde : d.choix.gardeEffet,
    false =>
      regle.enClasse ? d.consequence.sort : d.choix.quitteEffetSansClasse,
    null when regle.classe == EffetClasse.sort && regle.enClasse =>
      d.consequence.sort,
    null => phraseClasse(regle),
  };
  return <String>[
    ?classe,
    if (regle.parCarte)
      t.admin.finance.pai.rembSansRetour
    else
      d.consequence.main,
  ].join(' ');
}

/// Ou en est une demande, en un titre et une phrase.
typedef EtapeDite = ({String titre, String phrase, TonEtat ton});

/// L'etape de [demande], dite a la direction ; `null` tant qu'elle attend une
/// decision. [sue] : ce que dit l'envoi quand la demande n'a pas pu etre relue.
EtapeDite? etapeDite(DemandeValidation? demande, {EtapeRemboursement? sue}) {
  final RemboursementAValider? r = demande?.remboursement;
  if (demande == null || r == null) return null;
  final e = t.remboursement.direction.etapes;
  final String? reference = r.reference;
  return switch (sue ?? r.etape) {
    EtapeRemboursement.demandee || EtapeRemboursement.retiree => null,
    EtapeRemboursement.acceptee when r.incertainLe != null => (
      titre: e.incertain,
      phrase: e.incertainPhrase,
      ton: TonEtat.avertissement,
    ),
    EtapeRemboursement.acceptee => (
      titre: e.acceptee,
      phrase: e.accepteePhrase,
      ton: TonEtat.avertissement,
    ),
    EtapeRemboursement.envoyee => (
      titre: e.envoyee,
      phrase: e.envoyeePhrase,
      ton: TonEtat.succes,
    ),
    EtapeRemboursement.remboursee => (
      titre: e.remboursee,
      phrase: r.parCarte || reference == null
          ? e.rembourseePhrase
          : e.rembourseeMain(reference: reference),
      ton: TonEtat.succes,
    ),
    EtapeRemboursement.refusee => (
      titre: e.refusee,
      phrase: switch (demande.motifDecision) {
        final String motif => t.comptable.validation.motif(motif: motif),
        null => '',
      },
      ton: TonEtat.neutre,
    ),
    EtapeRemboursement.echec => (
      titre: e.echec,
      phrase: r.aRelancer ? e.echecPhrase : e.echecSansReste,
      ton: TonEtat.alerte,
    ),
  };
}

/// Qui est a l'origine de la demande, et quand.
String phraseOrigine(DemandeValidation d) {
  final o = t.remboursement.direction.origine;
  final String date = dateComptable(d.date);
  return switch (d.remboursement?.origine) {
    OrigineRemboursement.direction => o.direction,
    OrigineRemboursement.depart => o.depart(date: date),
    OrigineRemboursement.famille || null =>
      d.demandeur.isEmpty
          ? o.famille(date: date)
          : t.comptable.validation.demandePar(
              demandeur: d.demandeur,
              date: date,
            ),
  };
}

/// Qui a decide, et quand ; `null` tant que personne ne l'a fait.
String? phraseDecision(DemandeValidation d) {
  final v = t.comptable.validation;
  final String? decideur = d.decideur;
  final DateTime? quand = d.dateDecision;
  if (decideur == null || decideur.isEmpty || quand == null) return null;
  return d.etat == EtatDemandeValidation.validee
      ? v.valideePar(decideur: decideur, date: dateComptable(quand))
      : v.refuseePar(decideur: decideur, date: dateComptable(quand));
}

/// La carte d'une demande de remboursement dans une liste : l'eleve, la raison,
/// qui l'a faite et quand, ce qui est decide, la somme (masquable). Le reste se
/// lit dans la feuille.
class CarteDemandeRemboursement extends StatelessWidget {
  /// Cree la carte.
  const CarteDemandeRemboursement({
    required this.demande,
    required this.onOuvrir,
    super.key,
  });

  /// La demande.
  final DemandeValidation demande;

  /// Ouvre la feuille de la demande.
  final VoidCallback onOuvrir;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final v = t.comptable.validation;
    final DemandeValidation d = demande;
    final TextStyle attenue = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    final bool attend = d.etat == EtatDemandeValidation.enAttente;
    final ({String libelle, TonEtat ton})? envoi = _pastilleEnvoi(
      d.remboursement,
    );
    return AppCard(
      onPress: onOuvrir,
      libelleSemantique: v.ouvrir(objet: d.objet),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                libelleNatureValidation(d.nature),
                style: palette.inkStrong.applyTo(
                  textes.titleSmall ?? const TextStyle(),
                ),
              ),
              if (envoi == null)
                PastilleDemandeValidation(d.etat)
              else
                StatusPill(libelle: envoi.libelle, ton: envoi.ton),
            ],
          ),
          Ecart.vXs,
          Text(
            d.objet,
            style: palette.inkStrong.applyTo(
              textes.bodyLarge ?? const TextStyle(),
            ),
          ),
          Ecart.vXs,
          Text(
            libelleRaisonDirection(d.remboursement?.raison),
            style: palette.inkStrong.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
          for (final String ligne in <String>[
            phraseOrigine(d),
            ?phraseDecision(d),
            if (attend && estSaPropreDemande(d)) v.votreDemandeTitre,
            if (d.remboursement?.departAEnregistrer ?? false)
              t.remboursement.direction.depart.aEnregistrer,
          ]) ...<Widget>[Ecart.vXs, Text(ligne, style: attenue)],
          if (d.motifDecision case final String motif) ...<Widget>[
            Ecart.vXs,
            // Le motif entier se lit dans la feuille.
            Text(
              v.motif(motif: motif),
              style: attenue,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          Ecart.vSm,
          if (attend && d.montant.mineur == 0)
            Text(t.remboursement.direction.sommeAChoisir, style: attenue)
          else
            MontantSensible(d.montant),
        ],
      ),
    );
  }
}

/// Ou en est l'argent d'une demande acceptee, en un mot ; `null` avant.
({String libelle, TonEtat ton})? _pastilleEnvoi(RemboursementAValider? r) {
  final p = t.remboursement.direction.pastilles;
  return switch (r?.etape) {
    EtapeRemboursement.acceptee => (
      libelle: r!.incertainLe == null ? p.aEnvoyer : p.aVerifier,
      ton: TonEtat.avertissement,
    ),
    EtapeRemboursement.envoyee => (libelle: p.envoye, ton: TonEtat.succes),
    EtapeRemboursement.remboursee => (
      libelle: p.rembourse,
      ton: TonEtat.succes,
    ),
    EtapeRemboursement.echec => (
      libelle: r!.aRelancer ? p.aRelancer : p.pasArrive,
      ton: TonEtat.alerte,
    ),
    EtapeRemboursement.demandee ||
    EtapeRemboursement.refusee ||
    EtapeRemboursement.retiree ||
    null => null,
  };
}

/// Le corps de la feuille d'une demande : ce qu'elle dit, ce que la direction
/// choisit, ou elle en est.
class DemandeDecidee extends StatefulWidget {
  /// Cree le corps de la demande de [geste].
  const DemandeDecidee({required this.geste, super.key});

  /// Le geste de la direction ; sa demande est connue.
  final GesteRemboursement geste;

  @override
  State<DemandeDecidee> createState() => _EtatDemandeDecidee();
}

class _EtatDemandeDecidee extends State<DemandeDecidee> {
  final GlobalKey _refus = GlobalKey();
  late (EtapeRemboursement?, bool) _etape = _lire();
  late bool _refuse = widget.geste.refuse;

  /// L'etape montree, et si son envoi est reste sans reponse.
  (EtapeRemboursement?, bool) _lire() =>
      (widget.geste.etape, widget.geste.envoiIncertain);

  @override
  void initState() {
    super.initState();
    widget.geste.addListener(_suivre);
    // La demande prend la place de ce que la direction vient de remplir : elle
    // se lit depuis le haut.
    _remonter();
  }

  @override
  void dispose() {
    widget.geste.removeListener(_suivre);
    super.dispose();
  }

  /// Ce qui vient de changer vient a l'ecran : la nouvelle etape, ou le motif a
  /// ecrire.
  void _suivre() {
    final GesteRemboursement g = widget.geste;
    final (EtapeRemboursement?, bool) lue = _lire();
    final bool etape = lue != _etape;
    final bool refus = g.refuse && !_refuse;
    _etape = lue;
    _refuse = g.refuse;
    if (etape) {
      _remonter();
    } else if (refus) {
      _ecrireLeRefus();
    }
  }

  /// Revient en haut de la feuille, titre compris.
  void _remonter() =>
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (!mounted) return;
        final ScrollPosition? feuille = Scrollable.maybeOf(context)?.position;
        if (feuille == null || !feuille.hasContentDimensions) return;
        feuille.jumpTo(feuille.minScrollExtent);
      });

  /// Amene le motif a l'ecran : la direction l'ecrit tout de suite.
  void _ecrireLeRefus() =>
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        final BuildContext? cible = _refus.currentContext;
        if (cible == null || !cible.mounted) return;
        unawaited(Scrollable.ensureVisible(cible));
        widget.geste.noeudRefus.requestFocus();
      });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.geste,
    builder: (BuildContext context, Widget? _) => AbsorbPointer(
      absorbing: widget.geste.verrouille,
      child: ExcludeFocus(
        excluding: widget.geste.verrouille,
        child: _contenu(context),
      ),
    ),
  );

  Widget _contenu(BuildContext context) {
    final GesteRemboursement g = widget.geste;
    final DemandeValidation? d = g.demande;
    final RemboursementAValider? r = d?.remboursement;
    if (d == null || r == null) return const SizedBox.shrink();
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle attenue = palette.inkMuted.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final v = t.comptable.validation;
    final EtapeDite? etape = etapeDite(d, sue: g._etapeSue);
    final String? decision = phraseDecision(d);
    final SaisieRemboursement? saisie = g.saisie;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            d.objet,
            style: palette.inkStrong.applyTo(
              textes.titleMedium ?? const TextStyle(),
            ),
          ),
        ),
        Ecart.vXs,
        Text(phraseOrigine(d), style: attenue),
        if (decision != null) Text(decision, style: attenue),
        if (etape != null) ...<Widget>[
          Ecart.vLg,
          BandeauAttention(
            key: ClesDecisionRemboursement.etape,
            titre: etape.titre,
            message: etape.phrase,
            ton: etape.ton,
          ),
        ],
        if (r.etape.estAcceptee) ...<Widget>[
          Ecart.vLg,
          MontantArgent(d.montant, taille: TailleMontant.grand),
        ],
        if (g.ouverte && estSaPropreDemande(d)) ...<Widget>[
          Ecart.vLg,
          BandeauAttention(
            titre: v.votreDemandeTitre,
            message: v.votreDemandePhrase,
            ton: TonEtat.neutre,
          ),
        ],
        Ecart.vLg,
        LigneCleValeur(
          cle: v.detail.raison,
          valeur: libelleRaisonDirection(r.raison),
        ),
        ..._ecrits(context, d, r),
        ..._paiement(r),
        ..._suite(d, r, attenue),
        if (g.ouverte) ..._prevu(context, r, decide: !estSaPropreDemande(d)),
        if (g.ouverte && g.refuse) ...<Widget>[
          Ecart.vXl,
          ZoneSaisie(
            key: _refus,
            cleChamp: ClesDecisionRemboursement.motifRefus,
            controleur: g.motifRefus,
            noeud: g.noeudRefus,
            libelle: t.remboursement.direction.refus.champ,
            // Un depart s'ecrit sans que personne ne demande : la famille n'en
            // attend aucune reponse.
            explication: r.origine == OrigineRemboursement.famille
                ? t.remboursement.direction.refus.lu
                : t.remboursement.direction.motif.prive,
            erreur: g.erreurRefus,
            minLignes: 2,
            sensDeLaFrappe: true,
            onChanged: (String _) => g.ecrireRefus(),
          ),
        ] else if (saisie != null &&
            g.ouverte &&
            r.reste.mineur > 0) ...<Widget>[
          Ecart.vXl,
          ChampsRemboursement(saisie: saisie),
        ],
      ],
    );
  }

  /// Ce que la famille a ecrit, puis ce que la direction a note.
  List<Widget> _ecrits(
    BuildContext context,
    DemandeValidation d,
    RemboursementAValider r,
  ) {
    final n = t.remboursement.direction;
    final String? mot = r.mot;
    final String? motif = d.motifDecision;
    final bool famille = r.origine == OrigineRemboursement.famille;
    return <Widget>[
      if (mot != null) ..._ecrit(context, famille ? n.message : n.note, mot),
      // Le motif d'un refus se lit deja dans l'etape.
      if (r.etape.estAcceptee && motif != null && motif != mot)
        ..._ecrit(context, n.note, motif),
    ];
  }

  /// Des mots ecrits par une personne, sous leur titre : quatre lignes, puis
  /// « Lire la suite ».
  List<Widget> _ecrit(BuildContext context, String titre, String texte) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    return <Widget>[
      Ecart.vSm,
      Text(
        titre,
        style: palette.inkMuted.applyTo(textes.labelLarge ?? const TextStyle()),
      ),
      Ecart.vXs,
      TexteToutLire.portion(
        texte,
        style: palette.inkStrong.applyTo(textes.bodyLarge ?? const TextStyle()),
      ),
      Ecart.vSm,
    ];
  }

  /// Le paiement, et ce qu'on peut encore en rendre.
  List<Widget> _paiement(RemboursementAValider r) {
    final d = t.remboursement.direction;
    return <Widget>[
      LigneCleValeur(
        cle: t.admin.finance.pai.rembPaiement(date: dateComptable(r.payeLe)),
        detailCle: r.paiementReference,
        valeur: formaterMontant(r.paye),
        chiffres: true,
        valeurEnFin: true,
      ),
      if (r.dejaRendu.mineur > 0)
        _SiConteste(
          paiementId: _sansReste(r) ? r.paiementId : null,
          sinon: LigneCleValeur(
            cle: t.remboursement.dejaRendu,
            valeur: formaterMontant(r.dejaRendu),
            chiffres: true,
            valeurEnFin: true,
          ),
        ),
      if (widget.geste.ouverte && r.reste.mineur != r.paye.mineur)
        LigneCleValeur(
          cle: d.reste,
          valeur: formaterMontant(r.reste),
          chiffres: true,
          valeurEnFin: true,
        ),
    ];
  }

  /// Vrai quand une demande attend alors que rien ne reste a rendre.
  bool _sansReste(RemboursementAValider r) =>
      widget.geste.ouverte && r.reste.mineur == 0;

  /// Ce que la decision a change : la part offerte, la classe.
  List<Widget> _suite(
    DemandeValidation d,
    RemboursementAValider r,
    TextStyle style,
  ) {
    if (!r.etape.estAcceptee) return const <Widget>[];
    final Montant? geste = r.geste;
    final String? classe = r.sortiLe != null
        ? t.remboursement.classeQuittee(date: dateComptable(r.sortiLe!))
        : r.finLe != null
        ? t.remboursement.dernierJour(date: dateComptable(r.finLe!))
        : (r.resteEnClasse ?? false) && r.enClasse
        ? t.remboursement.direction.consequence.garde
        : null;
    return <Widget>[
      if (geste != null && geste.mineur > 0)
        LigneCleValeur(
          cle: t.remboursement.direction.offert,
          valeur: formaterMontant(geste),
          chiffres: true,
          valeurEnFin: true,
        ),
      if (classe != null) ...<Widget>[Ecart.vSm, Text(classe, style: style)],
      if (widget.geste.sortieSeule) ...<Widget>[
        Ecart.vXs,
        Text(
          t.remboursement.direction.manque.classeSeule,
          key: ClesDecisionRemboursement.classeSeule,
          style: style,
        ),
      ],
      if (r.departAEnregistrer) ...<Widget>[
        Ecart.vXs,
        Text(t.remboursement.direction.depart.phrase, style: style),
      ],
    ];
  }

  /// Ce que le contrat prevoit, avant toute decision. [decide] : la personne
  /// peut decider ; faux pour sa propre demande.
  List<Widget> _prevu(
    BuildContext context,
    RemboursementAValider r, {
    required bool decide,
  }) {
    final d = t.remboursement.direction;
    final AppPalette palette = AppPalette.of(context);
    final TextStyle corps =
        Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
    final TextStyle fort = palette.inkStrong.applyTo(corps);
    if (r.raison == null || r.classe == null) {
      return <Widget>[Ecart.vMd, Text(d.raisonInconnue, style: fort)];
    }
    if (_sansReste(r)) {
      return <Widget>[
        Ecart.vMd,
        _SiConteste(
          paiementId: r.paiementId,
          attente: const Skeleton.texte(lignes: 2),
          alors: Text(t.remboursement.demande.causes.contestee, style: fort),
          sinon: Text(d.refus.rienARendre, style: fort),
        ),
      ];
    }
    final RegleSaisie regle = RegleSaisie.deLaDemande(r);
    final String? classe = phraseClasse(regle);
    return <Widget>[
      if (r.seancesSuivies > 0)
        LigneCleValeur(
          cle: d.seances,
          valeur: '${r.seancesSuivies}',
          chiffres: true,
          valeurEnFin: true,
        ),
      if (r.conseille.mineur > 0)
        LigneCleValeur(
          cle: regle.sommeFixe ? d.somme.champ : d.conseille,
          valeur: formaterMontant(r.conseille),
          chiffres: true,
          valeurForte: true,
          valeurEnFin: true,
        ),
      if (r.plancher.mineur > 0 && !regle.sommeFixe)
        LigneCleValeur(
          cle: d.minimum,
          valeur: formaterMontant(r.plancher),
          chiffres: true,
          valeurEnFin: true,
        ),
      Text(
        phraseCalcul(regle, dansDelai: r.dansDelai),
        style: palette.inkMuted.applyTo(corps),
      ),
      if (r.dansDelai && r.origine == OrigineRemboursement.famille) ...<Widget>[
        Ecart.vXs,
        Text(d.dansDelai, style: palette.inkMuted.applyTo(corps)),
      ],
      if (r.creditParrainage != null) ...<Widget>[
        Ecart.vXs,
        ...reperesRemboursement(context, credit: r.creditParrainage),
      ],
      // Pourquoi il n'y a pas de bouton pour refuser.
      if (decide && !r.refusPossible) ...<Widget>[
        Ecart.vXs,
        Text(d.refus.interdit, style: palette.inkMuted.applyTo(corps)),
      ],
      if (classe != null) ...<Widget>[Ecart.vMd, Text(classe, style: fort)],
    ];
  }
}

/// Ce qui se dit quand la banque retient l'argent d'un paiement conteste. La
/// demande compte cet argent comme deja rendu, et ne le distingue pas : le
/// paiement est relu, et rien de faux ne s'affiche en attendant.
class _SiConteste extends ConsumerWidget {
  const _SiConteste({
    required this.paiementId,
    required this.sinon,
    this.alors = const SizedBox.shrink(),
    this.attente = const SizedBox.shrink(),
  });

  /// Le paiement a relire ; `null` quand rien ne le demande.
  final String? paiementId;

  /// Quand il est conteste.
  final Widget alors;

  /// Quand il ne l'est pas, ou que sa lecture a echoue.
  final Widget sinon;

  /// Pendant la lecture.
  final Widget attente;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? id = paiementId;
    if (id == null) return sinon;
    final AsyncValue<PrevisionRemboursement> lue = ref.watch(
      previsionRemboursementProvider(id),
    );
    if (lue.value case final PrevisionRemboursement p) {
      return p.contestee ? alors : sinon;
    }
    return lue.hasError ? sinon : attente;
  }
}

/// Le bouton plein du pied : un seul a la fois.
typedef _Agir = ({String libelle, VoidCallback geste});

/// Le pied d'une feuille de remboursement : ce qui manque ou ce qui bloque, puis
/// les boutons. Il reste au-dessus du clavier.
class PiedRemboursement extends ConsumerWidget {
  /// Cree le pied. [rendre] : la direction rend d'elle-meme.
  const PiedRemboursement({
    required this.geste,
    super.key,
    this.rendre,
    this.invite,
  });

  /// Le geste de la direction.
  final GesteRemboursement geste;

  /// Rend le paiement choisi, quand il n'y a pas de demande.
  final Future<void> Function(BuildContext context)? rendre;

  /// Ce qu'il faut faire avant que le bouton n'apparaisse.
  final String? invite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    return ListenableBuilder(
      listenable: geste,
      builder: (BuildContext context, Widget? _) => ListenableBuilder(
        // La somme ecrite est dans le bouton.
        listenable: geste.saisie ?? geste,
        builder: (BuildContext context, Widget? _) =>
            _contenu(context, horsLigne: horsLigne),
      ),
    );
  }

  Widget _contenu(BuildContext context, {required bool horsLigne}) {
    final v = t.comptable.validation;
    final GesteRemboursement g = geste;
    final RemboursementAValider? r = g.demande?.remboursement;
    final bool bloque = horsLigne || g.fermee;
    // Une raison que cette version ne connait pas ne se decide pas d'ici.
    final bool lisible = r == null || (r.raison != null && r.classe != null);
    final bool decide = g.demande == null
        ? rendre != null
        : g.ouverte && lisible;
    final bool peutRefuser = decide && (r?.peutRefuser ?? false) && !bloque;
    // « Verifier » reste sous la phrase qui le nomme, reseau ou non.
    final _Agir? agir = bloque && !g.inconnue
        ? null
        : _agir(context, decide: decide);
    final AppPalette palette = AppPalette.of(context);
    final TextStyle base =
        Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
    final String? message = g.message;
    final String? phrase =
        message ??
        (horsLigne && (decide || g.attendEnvoi)
            ? v.horsLigne
            : g.demande == null && agir == null && !bloque
            ? invite
            : null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (phrase != null) ...<Widget>[
          // En pleine fenetre, le corps s'arrete au ras du pied.
          Ecart.vMd,
          Semantics(
            liveRegion: message != null,
            child: Text(
              phrase,
              key: ClesDecisionRemboursement.phrase,
              style: message == null
                  ? palette.inkMuted.applyTo(base)
                  : palette.inkAlert.applyTo(base),
            ),
          ),
          Ecart.vMd,
        ],
        RangeeActions(
          children: <Widget>[
            if (!g.verrouille && g.refuse && agir != null)
              ActionPrincipale(
                libelle: v.annuler,
                niveau: NiveauAction.tertiaire,
                onPress: g.quitterRefus,
              )
            else if (!g.verrouille && peutRefuser && !g.refuse)
              ActionPrincipale(
                key: ClesDecisionRemboursement.refuser,
                libelle: v.refuser,
                niveau: NiveauAction.secondaire,
                onPress: g.commencerRefus,
              )
            else if (!g.verrouille)
              ActionPrincipale(
                libelle: g.demande == null && !bloque ? v.annuler : v.fermer,
                niveau: NiveauAction.tertiaire,
                onPress: () => Navigator.of(context).pop(),
              ),
            if (agir != null)
              ActionPrincipale(
                key: ClesDecisionRemboursement.agir,
                libelle: agir.libelle,
                enCours: g.enCours,
                onPress: agir.geste,
              ),
          ],
        ),
      ],
    );
  }

  /// Le geste plein du moment, avec son verbe ; `null` s'il n'y en a pas.
  _Agir? _agir(BuildContext context, {required bool decide}) {
    final v = t.comptable.validation;
    final b = t.remboursement.direction.boutons;
    final GesteRemboursement g = geste;
    if (g.inconnue) {
      return (
        libelle: t.remboursement.demande.boutons.verifier,
        geste: () => unawaited(g.verifier()),
      );
    }
    if (g.attendEnvoi) {
      return (
        libelle: g.envoiIncertain
            ? b.verifierEnvoi
            : g.etape == EtapeRemboursement.echec
            ? b.relancer
            : b.envoyer,
        geste: () => unawaited(g.envoyer()),
      );
    }
    if (!decide) return null;
    if (g.refuse) {
      return (
        libelle: v.confirmerRefus,
        geste: () => unawaited(g.confirmerRefus()),
      );
    }
    final SaisieRemboursement? s = g.saisie;
    if (s == null || s.regle.reste.mineur == 0) return null;
    final Montant? montant = s.montant;
    final String libelle = montant == null
        ? t.admin.finance.pai.rembourser
        : s.regle.parCarte
        ? t.admin.finance.pai.rembConfirmer(montant: formaterMontant(montant))
        : b.noter(montant: formaterMontant(montant));
    final Future<void> Function(BuildContext context) accepter =
        g.demande == null ? rendre! : g.accepter;
    return (libelle: libelle, geste: () => unawaited(accepter(context)));
  }
}
