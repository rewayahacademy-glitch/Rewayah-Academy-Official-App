// CHARGEMENT-CODE-1 (03/12/2026) : une page du Coran qui n'est pas arrivee
// dit sa vraie cause (K-59 ; LOT-DEPOT-SIMPLE : « jamais « connexion » pour un
// refus du serveur »). Phrases : `REFONTE-ESPACES/chargement-supports/SPEC.md`
// §3.2 a §3.4 (A4, A5, A8, A13).
//
// Un seul endroit pour ces phrases et ce comportement : le lecteur, la lecture
// agrandie, la vue de la classe, la page de la salle et le panneau de
// l'enseignant le lisent ici. On l'ameliore, on ne le recopie pas.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/coran/vue_lecteur.dart' show CauseEchecPage;
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/livres/moteur_livres.dart' show progresPageCoranProvider;
import '../../core/reseau/service_reseau.dart';
import '../../core/tc_coran/moteur_mushaf.dart' show relireSiEnEchec;
import '../../core/theme/app_color_pair.dart';
import '../../core/theme/app_delais.dart';
import '../../core/widgets/empty_state.dart';
import 'textes_lecteur_coran.dart';

/// A qui la phrase s'adresse.
enum RegistrePageNonArrivee {
  /// L'eleve de l'Interface guidee, et le lecteur par defaut (la cle de base
  /// tutoie).
  tutoiement,

  /// L'adulte qui lit en eleve : vouvoiement, renvoye vers son enseignant et
  /// non vers la direction.
  vouvoiementEleve,

  /// L'enseignant qui ouvre une page hors de la salle (son cahier) :
  /// vouvoiement, renvoye vers la direction.
  enseignant,

  /// La salle, vue de qui presente la page : vouvoiement, « le cours continue »
  /// et « prevenez la direction ».
  salle,

  /// La salle, vue de qui ne presente pas la page (l'eleve) : vouvoiement,
  /// « le cours continue » et « dites-le a votre enseignant ».
  salleEleve,

  /// Comme [salleEleve], tutoye (Interface guidee).
  salleEleveTutoiement;

  /// Vrai pour les trois registres de la salle (« le cours continue »).
  bool get enSalle =>
      this == salle || this == salleEleve || this == salleEleveTutoiement;
}

/// Le registre de la salle : [pourEleve] vient de la salle (qui ne presente
/// pas la page), [tutoie] de son tutoiement ; jamais d'un role lu ici.
RegistrePageNonArrivee registreSalle({
  required bool pourEleve,
  bool tutoie = false,
}) => !pourEleve
    ? RegistrePageNonArrivee.salle
    : tutoie
    ? RegistrePageNonArrivee.salleEleveTutoiement
    : RegistrePageNonArrivee.salleEleve;

/// Le registre du lecteur : celui de son enrobage (MA-TUTOIEMENT-1), sinon
/// le tutoiement de la cle de base. Un enrobage qui vouvoie est celui d'un eleve,
/// ou celui du cahier de l'enseignant.
RegistrePageNonArrivee registrePageNonArrivee(TextesLecteurCoran? enrobage) =>
    switch (enrobage) {
      TextesLecteurCoran(vouvoiement: true, pourEleve: true) =>
        RegistrePageNonArrivee.vouvoiementEleve,
      TextesLecteurCoran(vouvoiement: true) =>
        RegistrePageNonArrivee.enseignant,
      _ => RegistrePageNonArrivee.tutoiement,
    };

/// Le titre et la phrase d'une page qui n'est pas arrivee.
///
/// [horsLigne] l'emporte sur la cause : l'appareil n'a aucun reseau, c'est le
/// seul fait que l'on dit (sans bouton, la page se rouvre seule).
({String titre, String phrase}) textesPageNonArrivee({
  required int page,
  required CauseEchecPage cause,
  required bool horsLigne,
  required RegistrePageNonArrivee registre,
}) {
  final Traductions$tc$coran$echecPage$fr e = t.tc.coran.echecPage;
  final bool vous =
      registre == RegistrePageNonArrivee.vouvoiementEleve ||
      registre == RegistrePageNonArrivee.enseignant;
  if (horsLigne) {
    return registre.enSalle
        ? (
            titre: registre == RegistrePageNonArrivee.salleEleveTutoiement
                ? e.eleveTuTitreHorsLigne
                : e.salleTitreHorsLigne,
            phrase: e.salleHorsLigne(page: page),
          )
        : (
            titre: e.titreHorsLigne(page: page),
            phrase: vous ? e.horsLigneVous : e.horsLigne,
          );
  }
  final String titre = switch (cause) {
    CauseEchecPage.reseau ||
    CauseEchecPage.inconnue => e.titreArrivee(page: page),
    CauseEchecPage.serveur => e.titreServeur(page: page),
    CauseEchecPage.integrite => e.titreIntegrite(page: page),
  };
  return (titre: titre, phrase: phraseCausePage(cause, registre));
}

/// La phrase de la cause seule (sans titre) : aussi lue par le panneau de
/// l'enseignant quand une page qu'il voulait presenter n'a pas pu etre lue.
///
/// [horsLigne] l'emporte sur la cause, comme dans [textesPageNonArrivee] :
/// jamais « ce n'est pas votre reseau » a un appareil coupe.
String phraseCausePage(
  CauseEchecPage cause,
  RegistrePageNonArrivee registre, {
  bool horsLigne = false,
}) {
  final Traductions$tc$coran$echecPage$fr e = t.tc.coran.echecPage;
  if (horsLigne) {
    return switch (registre) {
      RegistrePageNonArrivee.salle ||
      RegistrePageNonArrivee.salleEleve => e.salleAttendreReseau,
      RegistrePageNonArrivee.salleEleveTutoiement => e.eleveTuAttendreReseau,
      RegistrePageNonArrivee.vouvoiementEleve ||
      RegistrePageNonArrivee.enseignant => e.horsLigneVous,
      RegistrePageNonArrivee.tutoiement => e.horsLigne,
    };
  }
  return switch (registre) {
    RegistrePageNonArrivee.salle => switch (cause) {
      CauseEchecPage.reseau => e.salleReseau,
      CauseEchecPage.serveur => e.salleServeur,
      CauseEchecPage.integrite => e.salleIntegrite,
      CauseEchecPage.inconnue => e.salleInconnue,
    },
    RegistrePageNonArrivee.salleEleve => switch (cause) {
      CauseEchecPage.reseau => e.salleReseau,
      CauseEchecPage.serveur => e.eleveServeur,
      CauseEchecPage.integrite => e.eleveIntegrite,
      CauseEchecPage.inconnue => e.salleInconnue,
    },
    RegistrePageNonArrivee.salleEleveTutoiement => switch (cause) {
      CauseEchecPage.reseau => e.eleveTuReseau,
      CauseEchecPage.serveur => e.eleveTuServeur,
      CauseEchecPage.integrite => e.eleveTuIntegrite,
      CauseEchecPage.inconnue => e.eleveTuInconnue,
    },
    RegistrePageNonArrivee.vouvoiementEleve => switch (cause) {
      CauseEchecPage.reseau => e.reseauVous,
      CauseEchecPage.serveur => e.serveurEleveVous,
      CauseEchecPage.integrite => e.integriteEleveVous,
      CauseEchecPage.inconnue => e.inconnueVous,
    },
    RegistrePageNonArrivee.enseignant => switch (cause) {
      CauseEchecPage.reseau => e.reseauVous,
      CauseEchecPage.serveur => e.serveurEnseignant,
      CauseEchecPage.integrite => e.integriteEnseignant,
      CauseEchecPage.inconnue => e.inconnueVous,
    },
    RegistrePageNonArrivee.tutoiement => switch (cause) {
      CauseEchecPage.reseau => e.reseau,
      CauseEchecPage.serveur => e.serveur,
      CauseEchecPage.integrite => e.integrite,
      CauseEchecPage.inconnue => e.inconnue,
    },
  };
}

/// L'etat d'une page du Coran qui n'est pas arrivee.
///
/// - Hors ligne (le fait vient de [horsLigneProvider], jamais d'une
///   supposition) : la phrase, **sans bouton** ; au retour du reseau, la page
///   est relue **une fois**, d'elle-meme (A4, A13), jamais en boucle.
/// - Sinon : la phrase de la cause et un seul « Reessayer » (K-56).
class PageNonArrivee extends ConsumerStatefulWidget {
  /// Cree l'etat.
  const PageNonArrivee({
    required this.page,
    required this.cause,
    required this.onReessayer,
    this.registre = RegistrePageNonArrivee.tutoiement,
    this.encre,
    super.key,
  });

  /// Le numero de la page demandee.
  final int page;

  /// Pourquoi elle n'est pas arrivee.
  final CauseEchecPage cause;

  /// Relit la page (et ses sources).
  final VoidCallback onReessayer;

  /// A qui la phrase s'adresse.
  final RegistrePageNonArrivee registre;

  /// L'encre de la surface ou l'etat se pose (salle).
  final AppColorPair? encre;

  @override
  ConsumerState<PageNonArrivee> createState() => _PageNonArriveeEtat();
}

class _PageNonArriveeEtat extends ConsumerState<PageNonArrivee> {
  /// Vrai une fois la relecture de CE retour du reseau faite ; remis a faux
  /// a chaque passage hors ligne : une relecture par retour, jamais de boucle.
  bool _relue = false;

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<bool>>(horsLigneProvider, (
      AsyncValue<bool>? avant,
      AsyncValue<bool> apres,
    ) {
      final bool etaitHorsLigne = avant?.value ?? false;
      final bool estHorsLigne = apres.value ?? false;
      if (estHorsLigne) {
        _relue = false;
        return;
      }
      if (etaitHorsLigne && !_relue) {
        _relue = true;
        widget.onReessayer();
      }
    });
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final ({String titre, String phrase}) textes = textesPageNonArrivee(
      page: widget.page,
      cause: widget.cause,
      horsLigne: horsLigne,
      registre: widget.registre,
    );
    return EmptyState(
      message: textes.titre,
      invitation: textes.phrase,
      icone: horsLigne ? AppIcons.horsLigne : AppIcons.rienAAfficher,
      libelleAction: horsLigne ? null : t.commun.reessayer,
      onAction: horsLigne ? null : widget.onReessayer,
      encre: widget.encre,
    );
  }
}

/// Le delai « sans nouvelle » d'une page attendue : [surPerdu] sonne apres
/// [AppDelais.requeteMax] **sans aucun octet recu pour cette page**, la meme
/// regle que le transport. Chaque changement du signal donne a [armer] (un
/// morceau recu d'un fichier de la page, voir `progresPageCoranProvider`)
/// repart de zero : un telechargement lent de la page qui avance n'est jamais
/// dit « pas arrive ». Revue adverse finale (04/12, point 2) : un autre
/// telechargement ne le repousse pas.
class DelaiSansNouvelle {
  /// Cree le delai ; il ne court qu'apres [armer].
  DelaiSansNouvelle({required this.surPerdu});

  /// Sonne quand rien n'est arrive pendant tout le delai.
  final VoidCallback surPerdu;

  Timer? _minuteur;
  Listenable? _progres;

  /// Part (ou repart) de zero, a l'ecoute de [progres] (le signal des
  /// fichiers de la page attendue).
  void armer(Listenable progres) {
    _progres?.removeListener(_avance);
    _progres = progres..addListener(_avance);
    _depart();
  }

  void _depart() {
    _minuteur?.cancel();
    _minuteur = Timer(AppDelais.requeteMax, surPerdu);
  }

  void _avance() {
    if (_minuteur != null) _depart();
  }

  /// Arrete le delai (page arrivee, ou ecran quitte).
  void arreter() {
    _minuteur?.cancel();
    _minuteur = null;
    _progres?.removeListener(_avance);
    _progres = null;
  }
}

/// L'attente d'une page, bornee a [AppDelais.requeteMax] **sans nouvelle** :
/// passe ce delai sans un octet recu, la page est dite « pas arrivee », **sans
/// cause** (A8 : on ne la connait pas), avec « Reessayer ». Avant, [attente]
/// (le squelette) reste.
///
/// Une reponse qui arrive ensuite remplace ce composant par la page : rien
/// n'est annule, la lecture continue en dessous.
class AttentePageCoran extends ConsumerStatefulWidget {
  /// Cree l'attente.
  const AttentePageCoran({
    required this.page,
    required this.attente,
    required this.onReessayer,
    this.registre = RegistrePageNonArrivee.tutoiement,
    this.encre,
    super.key,
  });

  /// Le numero de la page attendue.
  final int page;

  /// Ce qui se montre pendant l'attente.
  final Widget attente;

  /// Relit la page.
  final VoidCallback onReessayer;

  /// A qui la phrase s'adresse.
  final RegistrePageNonArrivee registre;

  /// L'encre de la surface (salle).
  final AppColorPair? encre;

  @override
  ConsumerState<AttentePageCoran> createState() => _AttentePageCoranEtat();
}

class _AttentePageCoranEtat extends ConsumerState<AttentePageCoran> {
  late final DelaiSansNouvelle _delai;
  bool _perdue = false;

  @override
  void initState() {
    super.initState();
    _delai = DelaiSansNouvelle(
      surPerdu: () {
        if (mounted) setState(() => _perdue = true);
      },
    );
    _armer();
  }

  @override
  void didUpdateWidget(AttentePageCoran ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.page != widget.page) {
      _armer();
    }
  }

  @override
  void dispose() {
    _delai.arreter();
    super.dispose();
  }

  void _armer() {
    _perdue = false;
    _delai.armer(ref.read(progresPageCoranProvider(widget.page)));
  }

  void _reessayer() {
    setState(_armer);
    widget.onReessayer();
  }

  @override
  Widget build(BuildContext context) => _perdue
      ? PageNonArrivee(
          page: widget.page,
          cause: CauseEchecPage.inconnue,
          onReessayer: _reessayer,
          registre: widget.registre,
          encre: widget.encre,
        )
      : widget.attente;
}

/// Revue adverse finale (04/12, point 3) : les pages d'un ecran du Coran
/// (lecteur, mode focus, lecture agrandie) se relisent a l'arrivee si elles
/// sont en echec en cache. Les familles de pages ne se jettent pas : sans
/// cela, une page quittee en echec reviendrait avec son ancienne erreur,
/// sans relecture. Le retour du reseau, lui, est ecoute par le moteur
/// (`moteur_mushaf.dart`), qu'un ecran soit monte ou non.
class RelectureALArrivee extends ConsumerStatefulWidget {
  /// Enveloppe [child], qui montre [pages].
  const RelectureALArrivee({
    required this.pages,
    required this.child,
    super.key,
  });

  /// Les pages montrees.
  final List<int> pages;

  /// L'ecran.
  final Widget child;

  @override
  ConsumerState<RelectureALArrivee> createState() => _RelectureALArriveeEtat();
}

class _RelectureALArriveeEtat extends ConsumerState<RelectureALArrivee> {
  @override
  void initState() {
    super.initState();
    _relire();
  }

  @override
  void didUpdateWidget(RelectureALArrivee ancien) {
    super.didUpdateWidget(ancien);
    if (!_memes(ancien.pages, widget.pages)) _relire();
  }

  static bool _memes(List<int> a, List<int> b) =>
      a.length == b.length &&
      Iterable<int>.generate(a.length).every((int i) => a[i] == b[i]);

  /// Apres l'image : on ne relit pas un provider pendant la construction.
  void _relire() {
    final List<int> pages = widget.pages;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) return;
      for (final int page in pages) {
        relireSiEnEchec(ref, page);
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
