// La saisie d'un remboursement par la direction : ce que devient l'eleve quand
// la raison laisse le choix, la somme, pourquoi elle depasse la somme
// conseillee, et la reference d'un paiement rendu a la main. La decision sur une
// demande et « Rembourser » partagent ce formulaire. Directeur, 24/12/2026 :
// « Ce qui est paye est remboursable : demande avec une raison, validee par la
// direction, visible par l'eleve, la famille et la direction. »
//
// **Aucun calcul** : la somme conseillee, ses bornes et la part que l'academie
// prend a sa charge viennent du serveur. Des que la direction ecrit une autre
// somme, cette part change : le chiffre du serveur se retire et une phrase dit
// la regle, sans chiffre. La part exacte se lit apres la decision, telle que le
// serveur l'a arretee.
//
// Quand l'academie arrete les cours, le serveur ne conseille aucune somme : la
// direction lit les faits, puis ecrit la sienne (directeur, 25/12/2026 : « On ne
// rembourse pas l'argent comptant mais on remplace la seance ulterieurement »).

import 'package:flutter/material.dart';

import '../../../core/accessibilite/signaler_manque.dart';
import '../../../core/capacites/port_demandes_remboursement.dart';
import '../../../core/finance/format_montant.dart';
import '../../../core/finance/montant.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/champ_etiquete.dart';
import '../../../core/widgets/choice_card_group.dart';
import '../../../core/widgets/comptable/ligne_activite.dart' show dateComptable;
import '../../../core/widgets/ligne_cle_valeur.dart';
import '../../../core/widgets/zone_saisie.dart';
import '../paiements/paiements_page.dart'
    show mineurDepuisSaisie, saisieDepuisMontant;

/// Le plus long motif que le serveur enregistre.
const int motifRemboursementMax = 500;

/// La plus longue reference que le serveur enregistre.
const int referenceRemboursementMax = 200;

/// Les cles du formulaire, pour les tests.
abstract final class ClesFormulaireRemboursement {
  /// L'eleve quitte sa classe.
  static const Key quitte = ValueKey<String>('remboursement-quitte');

  /// L'eleve garde sa classe.
  static const Key garde = ValueKey<String>('remboursement-garde');

  /// La somme a rendre.
  static const Key somme = ValueKey<String>('remboursement-somme');

  /// Pourquoi cette somme.
  static const Key motif = ValueKey<String>('remboursement-motif');

  /// La reference d'un remboursement fait a la main.
  static const Key reference = ValueKey<String>('remboursement-reference');

  /// Ce qui manque au choix de la classe.
  static const Key erreurClasse = ValueKey<String>(
    'remboursement-erreur-classe',
  );
}

/// Ce que le serveur dit du remboursement en preparation.
@immutable
class RegleSaisie {
  /// Cree la regle.
  const RegleSaisie({
    required this.paiementId,
    required this.raison,
    required this.classe,
    required this.conseille,
    required this.plancher,
    required this.reste,
    required this.parCarte,
    required this.enClasse,
    this.finLe,
    this.issues,
    this.motRequis = false,
    this.aSaisir = false,
    this.faits,
  });

  /// Une demande qui attend la direction.
  RegleSaisie.deLaDemande(RemboursementAValider r)
    : this(
        paiementId: r.paiementId,
        raison: r.raison,
        classe: r.classe,
        conseille: r.conseille,
        plancher: r.plancher,
        reste: r.reste,
        parCarte: r.parCarte,
        enClasse: r.enClasse,
        finLe: r.finLe,
        issues: r.issues,
        aSaisir: r.aSaisir,
      );

  /// Une raison que la direction a choisie pour rendre d'elle-meme : le contrat
  /// conseille une somme, il n'impose aucun minimum.
  RegleSaisie.duCas(CasRemboursement c, PrevisionRemboursement p)
    : this(
        paiementId: p.paiementId,
        raison: c.raison,
        classe: c.classe,
        conseille: c.montant ?? Montant(0, p.reste.devise),
        plancher: Montant(0, p.reste.devise),
        reste: p.reste,
        parCarte: p.parCarte,
        enClasse: p.enClasse,
        finLe: c.finLe,
        issues: c.issues,
        motRequis: c.motRequis,
        aSaisir: c.aSaisir,
        faits: c.faits,
      );

  /// Le paiement dont une somme est rendue.
  final String paiementId;

  /// La raison ; `null` pour un code que cette version ne connait pas.
  final RaisonRemboursement? raison;

  /// Ce qu'il advient de la classe.
  final EffetClasse? classe;

  /// La somme conseillee ; zero quand il n'y en a pas.
  final Montant conseille;

  /// Le minimum du ; zero quand la direction est libre.
  final Montant plancher;

  /// Le plus qu'on puisse rendre.
  final Montant reste;

  /// Faux pour un paiement note a la main, que la direction rend elle-meme.
  final bool parCarte;

  /// Vrai si l'eleve est dans une classe.
  final bool enClasse;

  /// Pour un arret : le dernier jour des cours.
  final DateTime? finLe;

  /// Ce que rend chaque issue, quand la direction choisit.
  final IssuesRemboursement? issues;

  /// Vrai quand la raison demande des mots, quelle que soit la somme.
  final bool motRequis;

  /// Vrai quand aucune somme n'est conseillee : la direction ecrit la sienne,
  /// sans avoir a s'en expliquer.
  final bool aSaisir;

  /// Ce que la direction lit avant de l'ecrire.
  final FaitsRemboursement? faits;

  /// Vrai quand la raison laisse la direction choisir pour la classe.
  bool get choixClasse => classe == EffetClasse.choisir;

  /// Vrai quand le minimum du est aussi le plus qu'on puisse rendre : la somme
  /// ne s'ecrit pas.
  bool get sommeFixe => plancher.mineur > 0 && plancher.mineur >= reste.mineur;
}

/// Ce que la direction choisit et ecrit avant d'accepter. Un seul objet pour le
/// corps d'une feuille et son pied.
class SaisieRemboursement extends ChangeNotifier {
  /// Cree la saisie : la somme conseillee est deja ecrite.
  SaisieRemboursement(RegleSaisie regle) : _regle = regle {
    somme.text = saisieDepuisMontant(regle.conseille);
  }

  RegleSaisie _regle;

  /// Ce que le serveur dit de ce remboursement.
  RegleSaisie get regle => _regle;

  /// La somme a rendre.
  final TextEditingController somme = TextEditingController();

  /// Pourquoi cette somme.
  final TextEditingController motif = TextEditingController();

  /// La reference du remboursement fait a la main.
  final TextEditingController reference = TextEditingController();

  /// Le noeud de la somme.
  final FocusNode noeudSomme = FocusNode();

  /// Le noeud du motif.
  final FocusNode noeudMotif = FocusNode();

  /// Le noeud de la reference.
  final FocusNode noeudReference = FocusNode();

  /// Le choix de la classe, pour y ramener la personne quand il manque.
  final GlobalKey cleChoix = GlobalKey();

  bool? _resteEnClasse;

  /// Vrai : l'eleve garde sa classe ; faux : il la quitte ; `null` tant que la
  /// direction n'a pas choisi, ou quand la raison en decide.
  bool? get resteEnClasse => _regle.choixClasse ? _resteEnClasse : null;

  /// Ce qui manque, sous chaque champ.
  String? erreurClasse;

  /// Ce qui ne va pas dans la somme.
  String? erreurSomme;

  /// Ce qui manque au motif.
  String? erreurMotif;

  /// Ce qui manque a la reference.
  String? erreurReference;

  /// La somme ecrite ; `null` si elle ne se lit pas.
  Montant? get montant {
    if (_regle.sommeFixe) return _regle.reste;
    final String devise = _regle.reste.devise;
    final int? mineur = mineurDepuisSaisie(somme.text, devise);
    return mineur == null ? null : Montant(mineur, devise);
  }

  /// Vrai quand la somme n'est plus celle que le serveur a conseillee : ses
  /// autres chiffres ne valent plus.
  bool get sommeChangee => montant?.mineur != _regle.conseille.mineur;

  /// Vrai quand toute somme s'explique : la raison demande des mots, ou le
  /// contrat ne prevoit aucune somme.
  bool get _toujoursDit =>
      _regle.motRequis || (!_regle.aSaisir && _regle.conseille.mineur == 0);

  /// Vrai quand la somme doit s'expliquer : toujours, ou parce qu'elle depasse
  /// la somme conseillee.
  bool get motifRequis =>
      _toujoursDit ||
      (!_regle.aSaisir && (montant?.mineur ?? 0) > _regle.conseille.mineur);

  /// Le motif ecrit, quand il est demande.
  String? get motifEcrit => motifRequis ? _ecrit(motif) : null;

  /// La reference ecrite, pour un paiement rendu a la main.
  String? get referenceEcrite => _regle.parCarte ? null : _ecrit(reference);

  String? _ecrit(TextEditingController c) {
    final String s = c.text.trim();
    return s.isEmpty ? null : s;
  }

  /// Le serveur a relu ce remboursement : une somme que personne n'a touchee
  /// suit la nouvelle somme conseillee. Une autre raison repart de la sienne, et
  /// la classe se choisit de nouveau. Un autre paiement n'herite de rien.
  void poser(RegleSaisie regle) {
    final bool autrePaiement = regle.paiementId != _regle.paiementId;
    final bool autreRaison = autrePaiement || regle.raison != _regle.raison;
    final bool touchee =
        somme.text.trim() != saisieDepuisMontant(_regle.conseille);
    _regle = regle;
    if (autrePaiement) {
      motif.clear();
      reference.clear();
    }
    if (autreRaison) _resteEnClasse = null;
    if (autreRaison || !touchee) {
      somme.text = saisieDepuisMontant(regle.conseille);
    }
    _effacer();
    notifyListeners();
  }

  /// Oublie ce que la direction a choisi et ecrit : le meme geste ne doit plus
  /// partir d'un seul appui.
  void vider() {
    _resteEnClasse = null;
    somme.text = saisieDepuisMontant(_regle.conseille);
    motif.clear();
    reference.clear();
    _effacer();
    notifyListeners();
  }

  /// L'eleve garde sa classe, ou la quitte.
  void choisir({required bool? reste}) {
    _resteEnClasse = reste;
    erreurClasse = null;
    notifyListeners();
  }

  /// La direction ecrit : ce qui manquait ne se dit plus.
  void ecrire() {
    _effacer(classe: false);
    notifyListeners();
  }

  void _effacer({bool classe = true}) {
    if (classe) erreurClasse = null;
    erreurSomme = null;
    erreurMotif = null;
    erreurReference = null;
  }

  /// Vrai quand rien ne manque ; sinon chaque champ dit ce qui lui manque, et la
  /// personne revient au premier.
  bool verifier(BuildContext context) {
    final m = t.remboursement.direction.manque;
    final Montant? s = montant;
    erreurClasse = _regle.choixClasse && _resteEnClasse == null
        ? m.classe
        : null;
    erreurSomme = s == null
        ? (_ecrit(somme) == null ? m.somme : t.admin.finance.pai.erreurMontant)
        : s.mineur > _regle.reste.mineur
        ? m.tropHaut(montant: formaterMontant(_regle.reste))
        : s.mineur < _regle.plancher.mineur
        ? m.tropBas(montant: formaterMontant(_regle.plancher))
        : null;
    erreurMotif = motifRequis ? _erreurTexte(motif, _motifManque) : null;
    erreurReference = _regle.parCarte
        ? null
        : _erreurTexte(reference, m.reference, max: referenceRemboursementMax);
    notifyListeners();
    return !_signaler(context);
  }

  /// Ce que dit un motif vide.
  String get _motifManque => _toujoursDit
      ? t.remboursement.direction.manque.mot
      : t.remboursement.direction.manque.motif;

  /// Le serveur a refuse [erreurSomme], [erreurMotif] ou [erreurReference] :
  /// dit sous le champ, comme une erreur de saisie.
  void refuser({
    String? classe,
    String? sommeRefusee,
    bool motifManque = false,
    bool referenceManque = false,
  }) {
    if (classe != null) erreurClasse = classe;
    if (sommeRefusee != null) erreurSomme = sommeRefusee;
    if (motifManque) erreurMotif = _motifManque;
    if (referenceManque) {
      erreurReference = t.remboursement.direction.manque.reference;
    }
    notifyListeners();
  }

  /// Ramene la personne au premier champ en erreur, dans l'ordre ou ils se
  /// lisent ([ChampsRemboursement]). Faux si rien ne manque.
  bool _signaler(BuildContext context) {
    final String? classe = erreurClasse;
    final (String?, FocusNode) laSomme = (erreurSomme, noeudSomme);
    if (_regle.aSaisir && _signalerChamp(context, laSomme)) return true;
    if (classe != null) {
      signalerManque(context, classe);
      final BuildContext? choix = cleChoix.currentContext;
      if (choix != null) {
        Scrollable.ensureVisible(choix);
      }
      return true;
    }
    return <(String?, FocusNode)>[
      laSomme,
      (erreurMotif, noeudMotif),
      (erreurReference, noeudReference),
    ].any(((String?, FocusNode) champ) => _signalerChamp(context, champ));
  }

  bool _signalerChamp(BuildContext context, (String?, FocusNode) champ) {
    final (String? erreur, FocusNode noeud) = champ;
    if (erreur == null) return false;
    signalerManque(context, erreur, champ: noeud);
    return true;
  }

  @override
  void dispose() {
    somme.dispose();
    motif.dispose();
    reference.dispose();
    noeudSomme.dispose();
    noeudMotif.dispose();
    noeudReference.dispose();
    super.dispose();
  }
}

/// L'erreur d'un texte : vide ([manque]) ou trop long.
String? _erreurTexte(
  TextEditingController c,
  String manque, {
  int max = motifRemboursementMax,
}) {
  final String s = c.text.trim();
  if (s.isEmpty) return manque;
  return s.runes.length > max
      ? t.remboursement.direction.manque.tropLong(n: max)
      : null;
}

/// Pourquoi la direction refuse : `null` quand le texte est bon.
String? erreurMotifRefus(TextEditingController motif) =>
    _erreurTexte(motif, t.remboursement.direction.manque.motifRefus);

/// Le nom d'une raison, tel que la direction la lit.
String libelleRaisonDirection(RaisonRemboursement? raison) {
  final r = t.remboursement.direction.raisons;
  return switch (raison) {
    RaisonRemboursement.retractation => r.retractation,
    RaisonRemboursement.pasCommence => r.pasCommence,
    RaisonRemboursement.enDouble => r.enDouble,
    RaisonRemboursement.mauvaiseSomme => r.mauvaiseSomme,
    RaisonRemboursement.arret => r.arret,
    RaisonRemboursement.autre => r.autre,
    RaisonRemboursement.academieArrete => r.academieArrete,
    RaisonRemboursement.depart => r.depart,
    RaisonRemboursement.nonPrecisee || null => r.nonPrecisee,
  };
}

/// D'ou vient la somme conseillee, en une phrase, ou pourquoi il n'y en a pas.
/// [dansDelai] : pendant le delai pour changer d'avis, le contrat rend ce qui
/// n'est pas suivi.
String phraseCalcul(RegleSaisie regle, {required bool dansDelai}) {
  final c = t.remboursement.direction.calcul;
  if (regle.aSaisir) return c.aSaisir;
  if (regle.conseille.mineur == 0) return c.libre;
  return switch (regle.raison) {
    RaisonRemboursement.academieArrete => c.aSaisir,
    RaisonRemboursement.retractation => c.suivi,
    RaisonRemboursement.pasCommence => c.pasCommence,
    RaisonRemboursement.enDouble => c.enDouble,
    RaisonRemboursement.mauvaiseSomme => c.mauvaiseSomme,
    RaisonRemboursement.arret => c.inutilise,
    RaisonRemboursement.autre ||
    RaisonRemboursement.depart ||
    RaisonRemboursement.nonPrecisee ||
    null => dansDelai ? c.suivi : c.inutilise,
  };
}

/// Ce que devient la classe quand la raison en decide ; `null` quand c'est a la
/// direction de choisir.
String? phraseClasse(RegleSaisie regle) {
  final c = t.remboursement.direction.classe;
  final DateTime? fin = regle.finLe;
  return switch (regle.classe) {
    EffetClasse.sort => regle.enClasse ? c.sort : c.sortSansClasse,
    EffetClasse.finDuMois when !regle.enClasse =>
      fin == null
          ? null
          : t.remboursement.dernierJour(date: dateComptable(fin)),
    EffetClasse.finDuMois =>
      fin == null ? c.finDuMois : c.fin(date: dateComptable(fin)),
    EffetClasse.inchangee when regle.raison == RaisonRemboursement.depart =>
      c.parti,
    EffetClasse.reste ||
    EffetClasse.inchangee => t.remboursement.demande.classe.reste,
    EffetClasse.choisir || null => null,
  };
}

/// Ce que la direction lit avant d'ecrire la somme : ou en est l'eleve quand
/// aucune somme n'est conseillee ([faits]), et le credit de parrainage, qui ne se
/// rend pas ([credit]).
List<Widget> reperesRemboursement(
  BuildContext context, {
  FaitsRemboursement? faits,
  Montant? credit,
}) {
  final d = t.remboursement.direction;
  LigneCleValeur ligne(String cle, String valeur) => LigneCleValeur(
    cle: cle,
    valeur: valeur,
    chiffres: true,
    valeurEnFin: true,
  );
  return <Widget>[
    if (faits != null) ...<Widget>[
      ligne(d.faits.suivies, '${faits.seancesSuivies}'),
      ligne(d.faits.manquees, '${faits.seancesManquees}'),
      ligne(d.faits.restantes, '${faits.seancesRestantes}'),
      if (faits.moisAVenir.mineur > 0)
        ligne(d.faits.aVenir, formaterMontant(faits.moisAVenir)),
    ],
    if (credit != null) ...<Widget>[
      if (faits != null) Ecart.vSm,
      Text(
        d.credit(montant: formaterMontant(credit)),
        style: AppPalette.of(context).inkMuted.applyTo(
          Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
        ),
      ),
    ],
  ];
}

/// Les champs d'un remboursement, dans l'ordre ou l'on decide : la classe, puis
/// la somme deja conseillee. Sans somme conseillee, elle s'ecrit d'abord, sous
/// les faits, et chaque issue la redit.
class ChampsRemboursement extends StatelessWidget {
  /// Cree les champs de [saisie].
  const ChampsRemboursement({required this.saisie, super.key});

  /// Ce que la direction choisit et ecrit.
  final SaisieRemboursement saisie;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: saisie,
    builder: (BuildContext context, Widget? _) {
      final RegleSaisie regle = saisie.regle;
      final List<List<Widget>> blocs = <List<Widget>>[
        if (regle.aSaisir) _somme(),
        if (regle.choixClasse) _choixClasse(context),
        if (!regle.aSaisir && (!regle.sommeFixe || saisie.motifRequis))
          _somme(),
        if (!regle.parCarte) _reference(context),
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final (int i, List<Widget> bloc) in blocs.indexed) ...<Widget>[
            if (i > 0) Ecart.vXl,
            ...bloc,
          ],
        ],
      );
    },
  );

  /// La somme, puis pourquoi elle depasse ce qui est conseille.
  List<Widget> _somme() {
    final d = t.remboursement.direction;
    final RegleSaisie regle = saisie.regle;
    return <Widget>[
      if (!regle.sommeFixe)
        ChampEtiquete(
          cleChamp: ClesFormulaireRemboursement.somme,
          libelle: d.somme.champ,
          controller: saisie.somme,
          focusNode: saisie.noeudSomme,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          aide: regle.plancher.mineur > 0
              ? d.somme.entre(
                  min: formaterMontant(regle.plancher),
                  max: formaterMontant(regle.reste),
                )
              : d.somme.auPlus(max: formaterMontant(regle.reste)),
          erreur: saisie.erreurSomme,
          onChanged: (String _) => saisie.ecrire(),
        ),
      if (saisie.motifRequis) ...<Widget>[
        if (!regle.sommeFixe) Ecart.vLg,
        ZoneSaisie(
          cleChamp: ClesFormulaireRemboursement.motif,
          controleur: saisie.motif,
          noeud: saisie.noeudMotif,
          libelle: saisie._toujoursDit ? d.motif.champLibre : d.motif.champ,
          explication: d.motif.prive,
          erreur: saisie.erreurMotif,
          minLignes: 2,
          sensDeLaFrappe: true,
          onChanged: (String _) => saisie.ecrire(),
        ),
      ],
    ];
  }

  /// Un paiement note a la main se rend a la main : la direction en ecrit la
  /// reference.
  List<Widget> _reference(BuildContext context) {
    final r = t.remboursement.direction.reference;
    return <Widget>[
      Text(
        r.dAbord,
        style: AppPalette.of(context).inkStrong.applyTo(
          Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
        ),
      ),
      Ecart.vMd,
      ChampEtiquete(
        cleChamp: ClesFormulaireRemboursement.reference,
        libelle: r.champ,
        controller: saisie.reference,
        focusNode: saisie.noeudReference,
        aide: r.aide,
        erreur: saisie.erreurReference,
        onChanged: (String _) => saisie.ecrire(),
      ),
    ];
  }

  List<Widget> _choixClasse(BuildContext context) {
    final c = t.remboursement.direction.choix;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final bool enClasse = saisie.regle.enClasse;
    final bool? reste = saisie.resteEnClasse;
    final String? erreur = saisie.erreurClasse;
    return <Widget>[
      Semantics(
        key: saisie.cleChoix,
        header: true,
        child: Text(
          enClasse ? c.question : c.questionSansClasse,
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
      ),
      if (erreur != null) ...<Widget>[
        Ecart.vXs,
        Text(
          erreur,
          key: ClesFormulaireRemboursement.erreurClasse,
          style: palette.inkAlert.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
      ],
      Ecart.vMd,
      ChoiceCardGroup(
        compacte: true,
        autoriserSaisieLibre: false,
        valeurInitiale: reste == null
            ? null
            : ReponseChoix(valeurs: <String>{if (reste) _garde else _quitte}),
        options: <OptionChoix>[
          OptionChoix(
            cle: ClesFormulaireRemboursement.quitte,
            valeur: _quitte,
            libelle: enClasse ? c.quitte : c.quitteSansClasse,
            description: _effetQuitte(),
          ),
          OptionChoix(
            cle: ClesFormulaireRemboursement.garde,
            valeur: _garde,
            libelle: enClasse ? c.garde : c.gardeSansClasse,
            description: _effetGarde(),
          ),
        ],
        onChange: (ReponseChoix r) =>
            saisie.choisir(reste: r.valeurs.contains(_garde)),
      ),
    ];
  }

  static const String _quitte = 'quitte';
  static const String _garde = 'garde';

  /// La somme rendue : celle qui est ecrite, telle quelle.
  String? _rend() {
    final Montant? s = saisie.montant;
    return s == null
        ? null
        : t.remboursement.direction.choix.rend(montant: formaterMontant(s));
  }

  String _effetQuitte() {
    final c = t.remboursement.direction.choix;
    return <String>[
      ?_rend(),
      if (saisie.regle.enClasse) c.quitteEffet else c.quitteEffetSansClasse,
    ].join('\n');
  }

  String _effetGarde() {
    final c = t.remboursement.direction.choix;
    return <String>[?_rend(), ..._charge(), c.gardeEffet].join('\n');
  }

  /// Si l'eleve reste : ce que l'academie prend a sa charge, et ce qui
  /// redevient a payer. Les chiffres du serveur ne valent que pour la somme
  /// qu'il a conseillee : une somme que la direction ecrit n'a que la regle.
  List<String> _charge() {
    final c = t.remboursement.direction.choix;
    final IssuesRemboursement? issues = saisie.regle.issues;
    final FaitsRemboursement? faits = saisie.regle.faits;
    if (saisie.montant == null) return const <String>[];
    if (faits != null) {
      return <String>[
        if (faits.moisAVenir.mineur > 0) c.aVenirDAbord else c.offertSomme,
      ];
    }
    if (issues == null) return const <String>[];
    final Montant? geste = issues.geste;
    final Montant? aVenir = issues.aVenir;
    if (saisie.sommeChangee) {
      return <String>[if (aVenir == null) c.offertSomme else c.aVenirDAbord];
    }
    return <String>[
      if (geste != null) c.offert(montant: formaterMontant(geste)),
      if (aVenir != null) c.aVenir(montant: formaterMontant(aVenir)),
    ];
  }
}
