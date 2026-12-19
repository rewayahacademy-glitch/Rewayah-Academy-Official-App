// H1-SUITE (18/12/2026), E2 : « celui qui doit etre paye puisse etre paye ».
// Carte des consequences : docs/current/HARMONISATION-2026-12-17/H1-SUITE.md.
//
// Les seances terminees dont la paie attend la direction n'avaient aucun
// ecran : la file `tresorerie_a_reprendre` et ses trois gestes serveur ne se
// lisaient qu'en SQL. Ce bloc se pose en tete de Finance > Paie des
// enseignants, avant les reglages, et seulement quand la file n'est pas vide
// (une alerte va en tete ; une file vide ne dit rien). Il ouvre une feuille :
// chaque seance dit sa classe, son enseignant, sa date, sa cause en une
// phrase vraie et ses mesures, ecrites par le serveur ; pour une ancienne
// politique sans taux (octobre), ce que donnerait le tarif d'aujourd'hui, a
// titre d'information seulement (calcule par le serveur, jamais prerempli ni
// applique seul). Le geste porte son verbe (« Fixer le montant de cette
// seance », « Retenir la duree de la classe », « Relancer le calcul de cette
// seance ») et ouvre la decision : un seul bouton plein, qui attend le serveur
// avec son animation (DECISION-FLUIDITE §2, c'est de l'argent), passe par la
// double verification, puis la verite du geste s'ecrit sur la seance, telle
// que le serveur la rend : qui, quoi, depuis quand.
//
// La comptabilite lit la file sans geste (`peutDecider` rendu par le
// serveur). Etats : chargement et file vide (le bloc n'est pas rendu), erreur
// (phrase et « Reessayer », trois essais espaces au plus avant), indisponible
// (serveur d'avant le lot, personne hors finance : rien), hors ligne (la
// lecture echoue et dit « Reessayer » ; un geste dit qu'il n'est pas confirme,
// sans rien perdre de la saisie).
//
// Correctifs de la relecture (18/12/2026) : le montant tape a un plafond, le
// reglage de la direction `paie.seance_montant_max_mineur` rendu par le
// serveur avec chaque seance (l'aide le dit, la phrase de refus le dit, rien
// n'est ecrit au-dessus) ; une seance deja payee dont une ligne est restee
// ouverte dit « payee », et la relire ferme la ligne sans rien decider
// (« Deja payee le ... », ecrit par le serveur). Le tarif d'aujourd'hui nomme
// la politique employee.
//
// H16-TER (19/12/2026, decision du pilote) : la meme liste rend les sommes
// qui manquaient a la tresorerie libre pour rembourser une famille
// (`somme_a_remettre.dart`) ; elles passent en tete, parce qu'une tresorerie
// libre sous zero ne couvre plus aucune paie. Le bloc s'affiche des qu'une
// seance ou une somme attend.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/port_examens_paie.dart' show ExamenPaie;
import '../../core/capacites/port_reglages_paie.dart';
import '../../core/finance/format_montant.dart';
import '../../core/finance/montant.dart';
import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_mouvement.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/carte_groupee.dart';
import '../../core/widgets/champ_etiquete.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/skeleton.dart';
import '../comptable/paiements/paiements_donnees.dart'
    show obligationPayableProvider, obligationsPayablesProvider;
import '../mfa_controleur/double_verification.dart';
import 'examen_paie_decision.dart';
import 'paiements/paiements_page.dart' show mineurDepuisSaisie;
import 'somme_a_remettre.dart';

/// Les seances dont la paie attend la direction, en tete de la paie des
/// enseignants ; rien quand la file est vide.
class BlocSeancesPaieADecider extends ConsumerWidget {
  /// Cree le bloc.
  const BlocSeancesPaieADecider({super.key});

  /// La cle du bloc.
  static const Key cle = ValueKey<String>('seances-paie-a-decider');

  /// La cle du lien qui ouvre la feuille.
  static const Key cleOuvrir = ValueKey<String>(
    'seances-paie-a-decider-ouvrir',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<SeancesPaieADecider> valeur = ref.watch(
      seancesPaieADeciderProvider,
    );
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final r = t.admin.finance.seancesPaie;
    final Widget enTete = Semantics(
      header: true,
      child: Text(
        r.titre,
        style: palette.inkStrong.applyTo(
          textes.titleSmall ?? const TextStyle(),
        ),
      ),
    );
    final TextStyle corps = palette.inkStrong.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final List<Widget> rangee;
    if (valeur.hasValue) {
      final SeancesPaieADecider file = valeur.requireValue;
      // Une file vide ne dit rien : le bloc n'est pas rendu.
      if (file.vide) return const SizedBox.shrink();
      rangee = <Widget>[
        enTete,
        // H16-TER : les sommes a remettre d'abord, puis les seances.
        if (file.manques.isNotEmpty)
          Text(r.manque.resume(n: file.manques.length), style: corps),
        if (file.seances.isNotEmpty)
          Text(r.resume(n: file.seances.length), style: corps),
        LienFleche(
          key: cleOuvrir,
          libelle: file.seances.isEmpty
              ? r.manque.voir
              : file.peutDecider
              ? r.decider
              : r.voir,
          legende: true,
          onPress: () => ouvrirSeancesPaieADecider(context),
        ),
      ];
    } else if (valeur.hasError && valeur.error is! CapaciteIndisponible) {
      rangee = <Widget>[
        enTete,
        Text(
          r.erreurLecture,
          style: palette.inkAlert.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
        LienFleche(
          libelle: t.commun.reessayer,
          legende: true,
          onPress: () => ref.invalidate(seancesPaieADeciderProvider),
        ),
      ];
    } else {
      // Chargement (une file le plus souvent vide : rien ne s'annonce), ou
      // serveur d'avant le lot, ou personne hors finance.
      return const SizedBox.shrink();
    }
    // Une seule rangee au bureau, repliee en lignes sur telephone : la liste
    // de la paie garde sa hauteur.
    return Semantics(
      key: cle,
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Wrap(
            spacing: AppSpacing.lg,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: rangee,
          ),
          Ecart.vMd,
        ],
      ),
    );
  }
}

/// Ouvre la feuille des seances a decider (panneau lateral au bureau).
Future<void> ouvrirSeancesPaieADecider(BuildContext context) async {
  final ProviderContainer portee = ProviderScope.containerOf(
    context,
    listen: false,
  );
  await AppBottomSheet.ouvrir<void>(
    context,
    titre: t.admin.finance.seancesPaie.titre,
    panneauLateral: true,
    constructeur: (BuildContext _) => UncontrolledProviderScope(
      container: portee,
      child: const FeuilleSeancesPaie(),
    ),
  );
}

/// L'instant d'une seance ou d'un geste, « samedi 24 octobre 2026 a 18:00 »
/// (place dans une phrase), a l'heure du profil.
String quandSeancePaie(DateTime instant) {
  final DateTime d = chezMoi(instant);
  return t.commun.formats.dateHeure(
    date: dateDansLaPhrase('${dateDeLAppareil(d)} ${d.year}'),
    heure: heureChezMoi(instant),
  );
}

/// « Classe · Enseignant », avec un mot quand le serveur n'a pas de nom.
String titreSeancePaie(SeancePaie s) {
  final r = t.admin.finance.seancesPaie;
  return r.ligne(
    classe: s.classe ?? r.classeInconnue,
    enseignant: s.enseignant ?? r.enseignantInconnu,
  );
}

/// La cause, en une phrase qui commence par la date de la seance.
String causeSeancePaie(SeancePaie s) {
  final c = t.admin.finance.seancesPaie.cause;
  final String date = quandSeancePaie(s.debut);
  return switch (s.cause) {
    CauseSeancePaie.politiqueSansTaux => c.politiqueSansTaux(date: date),
    CauseSeancePaie.echecTechnique => c.echecTechnique(date: date),
    CauseSeancePaie.dureeNonMesuree => c.dureeNonMesuree(date: date),
    CauseSeancePaie.reglageDureeAbsent => c.reglageDureeAbsent(date: date),
    CauseSeancePaie.tauxChangeAbsent => c.tauxChangeAbsent(date: date),
    CauseSeancePaie.dejaPayee => c.dejaPayee(date: date),
    // H16-CAISSE : qui, quoi, combien manque, depuis quand, en une phrase.
    CauseSeancePaie.fondsInsuffisants => switch (s.fonds) {
      final FondsSeancePaie f => c.fondsInsuffisants(
        date: date,
        du: formaterMontant(f.du),
        enseignant:
            s.enseignant ?? t.admin.finance.seancesPaie.enseignantInconnu,
        manque: formaterMontant(f.manque),
        depuis: quandSeancePaie(f.depuis),
      ),
      null => c.autre(date: date),
    },
    CauseSeancePaie.autre || null => c.autre(date: date),
  };
}

/// H16-CAISSE : apres un geste, la paie attend toujours l'argent (ce qui
/// manque encore, relu par le serveur) ; `null` si la seance n'attend pas
/// l'argent.
String? fondsManqueEncore(SeancePaie s) {
  if (s.etat != EtatSeancePaie.enFile ||
      s.cause != CauseSeancePaie.fondsInsuffisants) {
    return null;
  }
  final Montant? manque = s.fonds?.manque;
  final v = t.admin.finance.seancesPaie.verite;
  return manque == null
      ? v.relancee
      : v.fondsManqueEncore(manque: formaterMontant(manque));
}

/// La verite d'une seance sortie de la file, telle que le serveur l'a ecrite
/// (qui, quoi, depuis quand) ; `null` pour une seance qui attend encore.
String? veriteSeancePaie(SeancePaie s) {
  final v = t.admin.finance.seancesPaie.verite;
  final String par =
      s.decision?.par ?? s.traitePar ?? t.admin.finance.seancesPaie.laDirection;
  final DateTime? le = s.decision?.le ?? s.traiteLe;
  switch (s.etat) {
    case EtatSeancePaie.enFile:
      // H16-CAISSE : la decision de la direction est ecrite, mais l'argent
      // manque : elle se lit sur la seance, « pas encore verse ».
      final DecisionSeancePaie? d = s.decision;
      if (s.cause != CauseSeancePaie.fondsInsuffisants ||
          d == null ||
          le == null) {
        return null;
      }
      final String date = quandSeancePaie(le);
      if (d.montant case final Montant m) {
        return v.montantEnAttente(
          montant: formaterMontant(m),
          par: par,
          date: date,
        );
      }
      if (d.minutes case final int minutes) {
        return v.dureeEnAttente(minutes: minutes, par: par, date: date);
      }
      return null;
    case EtatSeancePaie.payee:
      final Montant? montant = s.montant ?? s.decision?.montant;
      if (montant == null) return null;
      final String m = formaterMontant(montant);
      // Un geste arrive sur une seance deja payee : rien n'a ete decide.
      if (s.dejaPayee) {
        final DateTime? payee = s.payeeLe;
        return payee == null
            ? v.dejaPayeeSansDate(montant: m)
            : v.dejaPayee(montant: m, date: quandSeancePaie(payee));
      }
      if (le == null) return v.payeeSansDate(montant: m);
      final String date = quandSeancePaie(le);
      final DecisionSeancePaie? d = s.decision;
      if (d?.montant != null) {
        final String? motif = d?.motif;
        return motif == null
            ? v.payeeMontantSansMotif(montant: m, par: par, date: date)
            : v.payeeMontant(montant: m, par: par, date: date, motif: motif);
      }
      if (d?.minutes case final int minutes) {
        return v.payeeDuree(montant: m, minutes: minutes, par: par, date: date);
      }
      return v.payee(montant: m, date: date);
    case EtatSeancePaie.rienDu:
      final DateTime? sortie = s.traiteLe;
      return sortie == null ? null : v.rienDu(date: quandSeancePaie(sortie));
    case EtatSeancePaie.abandonnee:
      final DateTime? sortie = s.traiteLe ?? le;
      return sortie == null
          ? null
          : v.abandonnee(date: quandSeancePaie(sortie));
  }
}

/// La feuille : la liste des seances, puis la decision sur l'une d'elles.
class FeuilleSeancesPaie extends ConsumerStatefulWidget {
  /// Cree la feuille.
  const FeuilleSeancesPaie({super.key});

  /// La cle d'une ligne.
  static Key cleLigne(String id) => ValueKey<String>('seance-paie-$id');

  /// La cle du lien qui ouvre la decision d'une seance.
  static Key cleGeste(String id) => ValueKey<String>('seance-paie-geste-$id');

  /// La cle de la verite ecrite sur une seance.
  static Key cleVerite(String id) => ValueKey<String>('seance-paie-verite-$id');

  /// H16-CAISSE : la cle de la phrase « il manque encore » apres un geste,
  /// quand la seance porte deja une verite (decision ecrite, pas versee).
  static Key cleRelance(String id) =>
      ValueKey<String>('seance-paie-relance-$id');

  /// H16-CAISSE : la cle de l'issue d'un geste dont la paie attend toujours
  /// l'argent, dans la decision.
  static const Key cleIssue = ValueKey<String>('seance-paie-issue');

  /// La cle du champ du montant.
  static const Key cleMontant = ValueKey<String>('seance-paie-montant');

  /// La cle du champ du motif.
  static const Key cleMotif = ValueKey<String>('seance-paie-motif');

  /// La cle du bouton qui confirme la decision.
  static const Key cleConfirmer = ValueKey<String>('seance-paie-confirmer');

  /// La cle du lien qui revient a la liste.
  static const Key cleRetour = ValueKey<String>('seance-paie-retour');

  @override
  ConsumerState<FeuilleSeancesPaie> createState() => _FeuilleSeancesPaieEtat();
}

class _FeuilleSeancesPaieEtat extends ConsumerState<FeuilleSeancesPaie> {
  /// Les seances telles que le serveur les a rendues apres un geste de cette
  /// feuille : leur verite reste lue ici, meme sorties de la file.
  final Map<String, SeancePaie> _reglees = <String, SeancePaie>{};

  /// La seance dont la decision est ouverte, ou `null` pour la liste.
  String? _ouverte;

  /// H13 (PR 2) : l'examen (contestation ou signalement) dont la decision
  /// est ouverte, ou `null`.
  String? _examenOuvert;

  final TextEditingController _montant = TextEditingController();
  final TextEditingController _motif = TextEditingController();
  String? _erreurMontant;
  String? _erreurMotif;
  String? _erreurEnvoi;
  bool _envoi = false;
  Object? _reussite;

  /// H16-CAISSE : l'issue d'un geste dont la paie attend toujours l'argent
  /// (rien n'est verse) ; `null` sinon.
  String? _issue;

  /// H16-TER : les sommes telles que le serveur les a rendues apres
  /// « J'ai remis la somme » ; leur verite reste lue ici, sorties de la file.
  final Map<int, SommeARemettre> _remises = <int, SommeARemettre>{};

  /// H16-TER : la somme dont la decision est ouverte, ou `null`.
  int? _manqueOuvert;

  @override
  void dispose() {
    _montant.dispose();
    _motif.dispose();
    super.dispose();
  }

  void _ouvrir(String id) => setState(() {
    _ouverte = id;
    _examenOuvert = null;
    _manqueOuvert = null;
    _montant.clear();
    _motif.clear();
    _erreurMontant = null;
    _erreurMotif = null;
    _erreurEnvoi = null;
    _reussite = null;
    _issue = null;
  });

  void _revenir() => setState(() {
    _ouverte = null;
    _examenOuvert = null;
    _manqueOuvert = null;
    _erreurEnvoi = null;
  });

  /// H16-TER : les sommes de la file, plus celles remises ici (leur verite),
  /// de la plus ancienne a la plus recente.
  List<SommeARemettre> _manques(SeancesPaieADecider file) {
    final Map<int, SommeARemettre> parId = <int, SommeARemettre>{
      for (final SommeARemettre m in file.manques) m.id: m,
      ..._remises,
    };
    return parId.values.toList()..sort(
      (SommeARemettre a, SommeARemettre b) => a.le.compareTo(b.le) != 0
          ? a.le.compareTo(b.le)
          : a.id.compareTo(b.id),
    );
  }

  /// Les seances de la file, plus celles reglees ici (leur verite), de la
  /// plus ancienne a la plus recente.
  List<SeancePaie> _seances(SeancesPaieADecider file) {
    final Map<String, SeancePaie> parId = <String, SeancePaie>{
      for (final SeancePaie s in file.seances) s.seanceId: s,
      ..._reglees,
    };
    return parId.values.toList()
      ..sort((SeancePaie a, SeancePaie b) => a.debut.compareTo(b.debut));
  }

  Future<void> _confirmer(SeancePaie s) async {
    if (_envoi) return;
    final r = t.admin.finance.seancesPaie;
    final PortReglagesPaie port = ref.read(portReglagesPaieProvider);
    final Future<SeancePaie> Function() geste;
    switch (s.geste) {
      case GesteSeancePaie.fixerMontant:
        final int? mineur = mineurDepuisSaisie(_montant.text, s.devise);
        final String motif = _motif.text.trim();
        final bool motifLisible = motif.length >= 5 && motif.length <= 500;
        // Le plafond rendu par le serveur : au-dessus, rien ne part (le
        // serveur refuserait de meme).
        final Montant? max = s.montantMax;
        final bool auDessus =
            mineur != null && max != null && mineur > max.mineur;
        setState(() {
          _erreurMontant = mineur == null
              ? r.erreurMontant
              : auDessus
              ? r.erreurPlafond(max: formaterMontant(max))
              : null;
          _erreurMotif = motifLisible ? null : r.erreurMotif;
          _erreurEnvoi = null;
        });
        if (mineur == null || auDessus || !motifLisible) return;
        geste = () => port.fixerMontantSeance(
          seanceId: s.seanceId,
          montantMineur: mineur,
          motif: motif,
        );
      case GesteSeancePaie.retenirDuree:
        geste = () => port.retenirDureeSeance(s.seanceId);
      case GesteSeancePaie.reprendre || null:
        geste = () => port.reprendreSeance(s.seanceId);
    }
    setState(() {
      _envoi = true;
      _erreurEnvoi = null;
      _issue = null;
    });
    try {
      final SeancePaie ecrite = await avecDoubleVerification<SeancePaie>(
        context,
        ref,
        geste,
      );
      if (!mounted) return;
      // H16-CAISSE : le serveur a repondu, mais l'argent manque toujours :
      // rien n'est verse. Pas de coche de reussite ; le bouton revient pret
      // (« Reessayer la paie ») et l'issue se lit dessus, sur la seance.
      if (fondsManqueEncore(ecrite) case final String issue) {
        setState(() {
          _envoi = false;
          _issue = issue;
          _reglees[ecrite.seanceId] = ecrite;
          _montant.clear();
          _motif.clear();
        });
        ref
          ..invalidate(seancesPaieADeciderProvider)
          ..invalidate(obligationsPayablesProvider)
          ..invalidate(obligationPayableProvider);
        return;
      }
      // La reussite se voit apres la confirmation du serveur (FLUIDITE §2) ;
      // la seance garde ce que le serveur a ecrit.
      setState(() {
        _envoi = false;
        _reussite = Object();
        _reglees[ecrite.seanceId] = ecrite;
      });
      // La file, la paie de chaque enseignant et son releve suivent.
      ref
        ..invalidate(seancesPaieADeciderProvider)
        ..invalidate(obligationsPayablesProvider)
        ..invalidate(obligationPayableProvider);
      await Future<void>.delayed(AppMouvement.reussiteMaintien);
      if (mounted) {
        setState(() {
          _ouverte = null;
          _reussite = null;
        });
      }
    } on SeancePaieRefusee catch (e) {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        switch (e.raison) {
          case RefusSeancePaie.montant:
            _erreurMontant = r.erreurMontant;
          case RefusSeancePaie.plafond:
            final Montant? max = s.montantMax;
            _erreurMontant = max == null
                ? r.erreurPlafondSansMontant
                : r.erreurPlafond(max: formaterMontant(max));
          case RefusSeancePaie.plafondAbsent:
            _erreurEnvoi = r.erreurPlafondAbsent;
          case RefusSeancePaie.motif:
            _erreurMotif = r.erreurMotif;
          case RefusSeancePaie.dejaReglee:
            _erreurEnvoi = r.erreurDejaReglee;
          case RefusSeancePaie.fenetre:
            _erreurEnvoi = r.erreurFenetre;
        }
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _envoi = false;
        _erreurEnvoi = estRefusDeDroit(e) ? r.erreurDroit : r.erreurEnvoi;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<SeancesPaieADecider> valeur = ref.watch(
      seancesPaieADeciderProvider,
    );
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final r = t.admin.finance.seancesPaie;
    if (valeur.hasValue) {
      final SeancesPaieADecider file = valeur.requireValue;
      final List<SeancePaie> seances = _seances(file);
      final List<SommeARemettre> manques = _manques(file);
      // H16-TER : « J'ai remis la somme ».
      if (_manqueOuvert case final int id when file.peutDecider) {
        for (final SommeARemettre m in manques) {
          if (m.id != id) continue;
          return DecisionSommeARemettre(
            key: ValueKey<String>('somme-a-remettre-decision-$id'),
            somme: m,
            onRevenir: _revenir,
            onEcrite: (SommeARemettre ecrite) =>
                setState(() => _remises[ecrite.id] = ecrite),
          );
        }
      }
      final SeancePaie? ouverte = seances
          .where((SeancePaie s) => s.seanceId == _ouverte)
          .firstOrNull;
      if (ouverte != null && file.peutDecider) {
        return _decision(ouverte, palette, textes);
      }
      // H13 (PR 2) : la decision d'une contestation ou d'un signalement.
      if (_examenOuvert case final String id when file.peutDecider) {
        for (final SeancePaie s in seances) {
          for (final ExamenPaie e in s.examens) {
            if (e.id != id) continue;
            return VueDecisionExamenPaie(
              key: ValueKey<String>('examen-paie-decision-$id'),
              seance: s,
              examen: e,
              onRevenir: _revenir,
              // La seance garde ce que le serveur a ecrit : sa decision se lit
              // ici, meme sortie de la file.
              onEcrite: (SeancePaie ecrite) =>
                  setState(() => _reglees[ecrite.seanceId] = ecrite),
            );
          }
        }
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // L'explication des sommes, tant qu'une est a remettre.
          if (manques.any((SommeARemettre m) => !m.remise)) ...<Widget>[
            Text(
              file.peutDecider ? r.manque.intro : r.manque.introLecture,
              style: textes.bodyMedium,
            ),
            Ecart.vSm,
          ],
          if (seances.isNotEmpty || manques.isEmpty)
            Text(
              file.peutDecider ? r.intro : r.introLecture,
              style: textes.bodyMedium,
            ),
          Ecart.vLg,
          if (seances.isEmpty && manques.isEmpty)
            Text(
              r.vide,
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            )
          else
            CarteGroupee(
              sections: <Widget>[
                for (final SommeARemettre m in manques)
                  LigneSommeARemettre(
                    somme: m,
                    peutDecider: file.peutDecider,
                    onRemettre: () => setState(() {
                      _ouverte = null;
                      _examenOuvert = null;
                      _manqueOuvert = m.id;
                    }),
                  ),
                for (final SeancePaie s in seances)
                  _ligne(s, file.peutDecider, palette, textes),
              ],
            ),
        ],
      );
    }
    if (valeur.hasError) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            r.erreurLecture,
            style: palette.inkAlert.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
          Ecart.vSm,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              libelle: t.commun.reessayer,
              alignerEnDebut: true,
              onPress: () => ref.invalidate(seancesPaieADeciderProvider),
            ),
          ),
        ],
      );
    }
    return const Skeleton.texte(lignes: 4);
  }

  /// Ce que le serveur a mesure, et ce que donnerait le tarif d'aujourd'hui
  /// ou la duree de la classe : des informations, jamais une valeur posee.
  List<Widget> _mesures(SeancePaie s, TextStyle attenue) {
    final r = t.admin.finance.seancesPaie;
    final TarifAujourdhui? tarif = s.tarifAujourdhui;
    final int? fenetre = s.fenetreMinutes;
    final Montant? montantDuree = s.montantDuree;
    return <Widget>[
      Text(
        r.presents(n: s.elevesPresents, inscrits: s.elevesInscrits),
        style: attenue,
      ),
      Text(
        s.enseignantMinutes > 0
            ? r.enseignantMesure(minutes: s.enseignantMinutes)
            : r.enseignantNonMesure,
        style: attenue,
      ),
      if (tarif != null)
        Text(
          r.tarif(
            politique: tarif.politique,
            n: tarif.presents,
            montant: formaterMontant(tarif.montant),
            taux: formaterMontant(tarif.taux),
            minutes: tarif.minutes,
          ),
          key: ValueKey<String>('seance-paie-tarif-${s.seanceId}'),
          style: attenue,
        ),
      if (s.geste == GesteSeancePaie.retenirDuree && fenetre != null)
        Text(
          montantDuree == null
              ? r.propositionSansMontant(minutes: fenetre)
              : r.proposition(
                  minutes: fenetre,
                  montant: formaterMontant(montantDuree),
                ),
          style: attenue,
        ),
    ];
  }

  String _verbe(SeancePaie s, GesteSeancePaie geste) {
    final g = t.admin.finance.seancesPaie.geste;
    if (s.cause == CauseSeancePaie.dejaPayee) return g.relireDejaPayee;
    if (s.cause == CauseSeancePaie.fondsInsuffisants &&
        geste == GesteSeancePaie.reprendre) {
      return g.reessayerFonds;
    }
    return switch (geste) {
      GesteSeancePaie.fixerMontant => g.fixerMontant,
      GesteSeancePaie.retenirDuree => g.retenirDuree,
      GesteSeancePaie.reprendre => g.reprendre,
    };
  }

  Widget _ligne(
    SeancePaie s,
    bool peutDecider,
    AppPalette palette,
    TextTheme textes,
  ) {
    final TextStyle attenue = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    final TextStyle corps = palette.inkStrong.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final String? verite = veriteSeancePaie(s);
    // H13 (PR 2) : une seance entree dans la file par son seul examen n'a
    // pas d'autre cause a dire ; l'examen dit la sienne et ses mesures.
    final bool parExamen =
        verite == null && s.cause == null && s.examens.isNotEmpty;
    // Un calcul relance dont la cause demeure : la seance attend toujours ;
    // H16-CAISSE : faute d'argent, ce qui manque encore.
    final bool relancee =
        s.etat == EtatSeancePaie.enFile && _reglees.containsKey(s.seanceId);
    final String relance =
        fondsManqueEncore(s) ?? t.admin.finance.seancesPaie.verite.relancee;
    // Le serveur propose un geste tant qu'une ligne est ouverte, meme sur une
    // seance deja payee (sa verite se lit, puis la ligne a fermer).
    final GesteSeancePaie? geste = s.geste;
    return Column(
      key: FeuilleSeancesPaie.cleLigne(s.seanceId),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          titreSeancePaie(s),
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        Ecart.vXs,
        if (verite != null)
          Text(
            verite,
            key: FeuilleSeancesPaie.cleVerite(s.seanceId),
            style: corps,
          ),
        if (verite != null && geste != null) ...<Widget>[
          Ecart.vXs,
          Text(causeSeancePaie(s), style: attenue),
          if (relancee) ...<Widget>[
            Ecart.vXs,
            Text(
              relance,
              key: FeuilleSeancesPaie.cleRelance(s.seanceId),
              style: corps,
            ),
          ],
        ],
        if (verite != null && peutDecider && geste != null) ...<Widget>[
          Ecart.vXs,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LienFleche(
              key: FeuilleSeancesPaie.cleGeste(s.seanceId),
              libelle: _verbe(s, geste),
              alignerEnDebut: true,
              onPress: () => _ouvrir(s.seanceId),
            ),
          ),
        ],
        if (verite == null && !parExamen) ...<Widget>[
          Text(causeSeancePaie(s), style: corps),
          Ecart.vXs,
          ..._mesures(s, attenue),
          if (relancee) ...<Widget>[
            Ecart.vXs,
            Text(
              relance,
              key: FeuilleSeancesPaie.cleVerite(s.seanceId),
              style: corps,
            ),
          ],
          if (peutDecider && geste != null) ...<Widget>[
            Ecart.vXs,
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: LienFleche(
                key: FeuilleSeancesPaie.cleGeste(s.seanceId),
                libelle: _verbe(s, geste),
                alignerEnDebut: true,
                onPress: () => _ouvrir(s.seanceId),
              ),
            ),
          ],
        ],
        // H13 (PR 2) : la contestation de l'enseignant ou le signalement de
        // la seance, ses mesures, sa decision, et « Examiner ».
        if (s.examens.isNotEmpty) ...<Widget>[
          if (!parExamen) Ecart.vMd,
          ExamensSeancePaie(
            examens: s.examens,
            peutDecider: peutDecider,
            onExaminer: (ExamenPaie e) => setState(() {
              _ouverte = null;
              _examenOuvert = e.id;
            }),
          ),
        ],
      ],
    );
  }

  Widget _decision(SeancePaie s, AppPalette palette, TextTheme textes) {
    final r = t.admin.finance.seancesPaie;
    final TextStyle attenue = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    final TextStyle corps = palette.inkStrong.applyTo(
      textes.bodyMedium ?? const TextStyle(),
    );
    final String? verite = veriteSeancePaie(s);
    // Une ligne est ouverte tant que le serveur propose un geste ; une
    // seance deja payee en garde un (la relire ferme sa ligne).
    final bool attend = s.geste != null;
    final bool dejaPayee = s.cause == CauseSeancePaie.dejaPayee;
    // H16-CAISSE : la paie attend l'argent ; « Reessayer la paie ».
    final FondsSeancePaie? fonds = s.cause == CauseSeancePaie.fondsInsuffisants
        ? s.fonds
        : null;
    final GesteSeancePaie geste = s.geste ?? GesteSeancePaie.reprendre;
    final int? mineur = mineurDepuisSaisie(_montant.text, s.devise);
    final Montant? max = s.montantMax;
    final int? fenetre = s.fenetreMinutes;
    final String libelle = switch (geste) {
      GesteSeancePaie.fixerMontant =>
        mineur == null
            ? r.confirmerSansMontant
            : r.confirmerMontant(
                montant: formaterMontant(Montant(mineur, s.devise)),
              ),
      GesteSeancePaie.retenirDuree =>
        fenetre == null ? _verbe(s, geste) : r.confirmerDuree(minutes: fenetre),
      GesteSeancePaie.reprendre =>
        dejaPayee
            ? r.confirmerDejaPayee
            : fonds != null
            ? r.confirmerReessayer
            : r.confirmerReprendre,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: LienFleche(
            key: FeuilleSeancesPaie.cleRetour,
            libelle: r.retour,
            icone: AppIcons.retour,
            fleche: false,
            alignerEnDebut: true,
            onPress: _revenir,
          ),
        ),
        Ecart.vMd,
        Text(
          titreSeancePaie(s),
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        Ecart.vXs,
        Text(causeSeancePaie(s), style: corps),
        if (!dejaPayee) ...<Widget>[Ecart.vXs, ..._mesures(s, attenue)],
        Ecart.vLg,
        if (verite != null)
          Text(
            verite,
            key: FeuilleSeancesPaie.cleVerite(s.seanceId),
            style: corps,
          ),
        if (verite != null && attend) Ecart.vMd,
        if (attend) ...<Widget>[
          switch (geste) {
            GesteSeancePaie.fixerMontant => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                ChampEtiquete(
                  key: FeuilleSeancesPaie.cleMontant,
                  libelle: r.montant(devise: s.devise),
                  controller: _montant,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  obligatoire: true,
                  aide: max == null
                      ? r.montantAide
                      : r.montantAidePlafond(max: formaterMontant(max)),
                  erreur: _erreurMontant,
                  onChanged: (_) => setState(() => _erreurMontant = null),
                ),
                Ecart.vLg,
                ChampEtiquete(
                  key: FeuilleSeancesPaie.cleMotif,
                  libelle: r.motif,
                  controller: _motif,
                  maxLines: 3,
                  obligatoire: true,
                  aide: r.motifAide,
                  onChanged: (_) => setState(() => _erreurMotif = null),
                ),
                // La zone de plusieurs lignes ne porte pas d'erreur : la
                // phrase se pose dessous, a l'encre d'alerte.
                if (_erreurMotif case final String e) ...<Widget>[
                  Ecart.vXs,
                  Text(
                    e,
                    key: const ValueKey<String>('seance-paie-motif-erreur'),
                    style: palette.inkAlert.applyTo(
                      textes.bodySmall ?? const TextStyle(),
                    ),
                  ),
                ],
              ],
            ),
            GesteSeancePaie.retenirDuree => Text(
              fenetre == null
                  ? r.erreurFenetre
                  : r.retenirDetail(minutes: fenetre),
              style: textes.bodyMedium,
            ),
            GesteSeancePaie.reprendre => Text(
              dejaPayee
                  ? r.reprendreDejaPayee
                  : fonds != null
                  ? r.reessayerFondsDetail(du: formaterMontant(fonds.du))
                  : r.reprendreDetail,
              style: textes.bodyMedium,
            ),
          },
        ],
        // H16-CAISSE : l'issue du geste qui vient d'etre fait, quand l'argent
        // manque toujours (aucune coche de reussite : rien n'est verse).
        if (_issue case final String issue) ...<Widget>[
          Ecart.vMd,
          Text(
            issue,
            key: FeuilleSeancesPaie.cleIssue,
            style: palette.inkStrong.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
        if (_erreurEnvoi case final String e) ...<Widget>[
          Ecart.vMd,
          Text(
            e,
            style: palette.inkAlert.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
        // Le bouton reste le temps de sa coche de reussite, puis la feuille
        // revient a la liste, ou la verite reste ecrite sur la seance. Sans
        // duree de classe, « retenir » ne peut pas aboutir : pas de bouton
        // (le serveur ne le propose d'ailleurs pas).
        if ((attend &&
                !(geste == GesteSeancePaie.retenirDuree && fenetre == null)) ||
            _reussite != null) ...<Widget>[
          Ecart.vXl,
          ActionPrincipale(
            key: FeuilleSeancesPaie.cleConfirmer,
            libelle: libelle,
            libelleAttente: r.attente,
            enCours: _envoi,
            reussite: _reussite,
            onPress: () => _confirmer(s),
          ),
        ],
      ],
    );
  }
}
