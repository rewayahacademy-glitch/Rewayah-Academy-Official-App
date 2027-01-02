/// Placer un eleve : ses heures, chaque enseignant possible avec ce qui va et
/// ce qui ne va pas, l'autre heure qui l'arrange, ou une classe qui existe.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/fraicheur/lectures_vivantes.dart' show RelitAuTirage;
import '../../core/gestion_eleves/port_demandes_creneaux.dart';
import '../../core/gestion_eleves/reponse_geste.dart' show phraseDuCode;
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/placer/modele_placer.dart';
import '../../core/placer/port_placer.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/etat_systeme.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton.dart';
import '../admin_personnes/dossier/corrections_eleve_dossier.dart'
    show RelancerFamille;
import 'classes_existantes.dart';
import 'composants_placer.dart';
import 'feuille_fermer_demande.dart';
import 'feuille_heures.dart';
import 'gestes_placer.dart';
import 'noter_langue.dart';
import 'phrases_placer.dart';

/// La page d'un eleve a placer.
class PlacerElevePage extends ConsumerStatefulWidget {
  const PlacerElevePage({required this.eleveId, super.key});

  final String eleveId;

  @override
  ConsumerState<PlacerElevePage> createState() => _EtatPlacerEleve();
}

class _EtatPlacerEleve extends ConsumerState<PlacerElevePage>
    with GestesPlacer<PlacerElevePage>, RelitAuTirage {
  AsyncValue<ChoixEnseignant> _choix =
      const AsyncValue<ChoixEnseignant>.loading();

  /// La colonne de l'eleve, sur ordinateur.
  static const double _largeurEleve = 340;

  /// Les heures convenues ici, ou `null` : celles de la famille.
  List<HeureCours>? _heures;

  @override
  void initState() {
    super.initState();
    unawaited(_lire());
  }

  @override
  void relire() => unawaited(_lire());

  @override
  void relireAuTirage() => relire();

  Future<void> _lire() async {
    final List<HeureCours>? heures = _heures;
    final AsyncValue<ChoixEnseignant> lu =
        await AsyncValue.guard<ChoixEnseignant>(
          () => ref
              .read(portPlacerProvider)
              .enseignantsPour(
                widget.eleveId,
                creneaux: heures,
                fuseau: heures == null ? null : _choix.value?.voeu.fuseau,
              ),
        );
    if (mounted && identical(heures, _heures)) setState(() => _choix = lu);
  }

  void _prendre(List<HeureCours>? heures) {
    setState(() {
      _heures = heures;
      retour = null;
    });
    relire();
  }

  Future<void> _changerHeures(ChoixEnseignant c) async {
    final List<HeureCours>? h = await ouvrirHeures(
      context,
      eleve: c.eleve,
      fuseau: c.voeu.fuseau,
      depart: c.voeu.creneaux,
    );
    if (h != null && mounted) _prendre(h);
  }

  /// La famille a demande d'autres heures : on lui pose la question. Le
  /// serveur ne sait poser qu'une heure commune a tous les jours.
  Future<void> _demander(ChoixEnseignant c, List<HeureCours> h) => faire(
    'demander-${h.first.heure}-${h.first.minute}',
    (String cle) => ref
        .read(portDemandesCreneauxProvider)
        .contreProposer(
          c.voeu.demande!,
          jours: <int>[for (final HeureCours x in h) x.jour]..sort(),
          heure: h.first.heure,
          minute: h.first.minute,
          fuseau: c.voeu.fuseau,
          motif: t.placer.heure.motif,
          cle: cle,
        ),
    fait: (_) => t.placer.fait.demande,
  );

  /// Ferme la demande de la famille, qui en lit la raison.
  Future<void> _fermer(String demande) async {
    final String? motif = await ouvrirFermerDemande(context);
    if (motif == null || !mounted) return;
    await faire(
      'fermer-$demande',
      (String cle) => ref
          .read(portDemandesCreneauxProvider)
          .fermer(demande, motif: motif, cle: cle),
      fait: (_) => t.cy.fermer.fait,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ChoixEnseignant? lu = _choix.value;
    return PageShell(
      titre: lu == null || lu.eleve.prenom.isEmpty
          ? t.placer.titre
          : lu.classe != null
          ? t.placer.enseignantDeClasse(classe: nomDeClasse(lu.classe!))
          : t.placer.titreEleve(prenom: lu.eleve.prenom),
      onRetour: () => retourBureau(context, repli: RoutesGestionEleves.aPlacer),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          avis,
          BlocAsynchrone<ChoixEnseignant>(
            key: const ValueKey<String>('placer-choix'),
            valeur: _choix,
            squelette: const Skeleton.liste(lignes: 4),
            onReessayer: relire,
            erreurVersEtat: (Object _, VoidCallback? reessayer) => EtatSysteme(
              nature: NatureEtat.echecServeur,
              phrase: t.placer.erreur,
              onAction: reessayer,
            ),
            construire: _contenu,
          ),
        ],
      ),
    );
  }

  Widget _contenu(ChoixEnseignant c) {
    if (c.code == 'introuvable') return PhrasePlacer(t.ge.codes.introuvable);
    final Widget eleve = _carteEleve(c);
    final bool ferme =
        c.code == 'deja_en_classe' || c.code == 'eleve_non_officiel';
    final Widget suite = ferme
        ? _Ferme(choix: c)
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // D'abord une classe qui existe et qui lui convient.
              if (c.proposition == null &&
                  c.classe == null &&
                  c.classes.isNotEmpty) ...<Widget>[
                ClassesExistantes(
                  classes: c.classes,
                  fuseau: c.voeu.fuseauAcademie,
                  principale: _classeDAbord(c),
                  enCours: c.classes
                      .where(
                        (ClassePlacer x) =>
                            enCours == 'classe-${c.eleve.id}-${x.id}',
                      )
                      .firstOrNull
                      ?.id,
                  onMettre: enCours == null
                      ? (ClassePlacer x) => unawaited(mettre(c.eleve, x))
                      : null,
                ),
                Ecart.vSection,
              ],
              if (c.proposition case final PropositionPlacer p)
                _carteProposition(c, p)
              else if (c.code == 'famille_reflechit')
                AppCard(child: PhrasePlacer(t.placer.familleReflechit))
              else if (c.code == 'langue_inconnue')
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      PhrasePlacer(t.placer.langue.premiereInconnue),
                      Ecart.vLg,
                      NoterLangue(
                        eleve: c.eleve,
                        premiere: true,
                        onFait: relire,
                      ),
                    ],
                  ),
                )
              else if (c.voeu.creneaux.isNotEmpty)
                _enseignants(c),
              if (c.proposition == null && c.classe == null) ...<Widget>[
                if (c.code == null && c.empechement == null) ...<Widget>[
                  Ecart.vSection,
                  _sansEnseignant(c),
                ],
              ],
            ],
          );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints b) {
        final bool large =
            b.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= 880;
        return large
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(width: _largeurEleve, child: eleve),
                  const SizedBox(width: AppSpacing.xxl),
                  Expanded(child: suite),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[eleve, Ecart.vXxl, suite],
              );
      },
    );
  }

  /// Vrai si la premiere classe lui convient vraiment : elle porte alors le
  /// bouton plein, a la place du premier enseignant.
  static bool _classeDAbord(ChoixEnseignant c) =>
      c.empechement == null &&
      c.classe == null &&
      c.classes.isNotEmpty &&
      (c.classes.first.choisie || c.classes.first.conseillee);

  Widget _carteEleve(ChoixEnseignant c) {
    final VoeuPlacer v = c.voeu;
    final bool sansHeure = v.creneaux.isEmpty;
    return AppCard(
      key: const ValueKey<String>('placer-eleve'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (c.classe case final ClasseEnAttente g)
            TeteClasse(classe: g)
          else
            TetePersonne(
              personne: c.eleve,
              titre: nomEtAge(c.eleve, complet: true),
              ligne: niveauDe(c.eleve),
            ),
          Ecart.vLg,
          PhrasePlacer(
            sansHeure ? t.placer.sansHeure : joursDe(v.creneaux),
            forte: !sansHeure,
          ),
          if (!sansHeure) ...<Widget>[
            Ecart.vMd,
            DeuxHeures(
              ici: chezEleve(c.eleve, v.fuseau),
              heuresIci: v.creneaux,
              labas: villeEnTete(v.fuseauAcademie),
              heuresLabas: v.academie,
            ),
            Ecart.vMd,
            PhrasePlacer(
              t.placer.duree(duree: dureeMinutes(v.creneaux.first.duree)),
            ),
          ],
          if (c.empechement case final String e) ...<Widget>[
            Ecart.vLg,
            PhrasePlacer(
              phraseDuCode(t, e, const <String, Object?>{}),
              encre: AppPalette.of(context).inkAlert,
            ),
            if (e == 'photo_manquante') ...<Widget>[
              Ecart.vSm,
              RelancerFamille(
                eleveId: c.eleve.id,
                libelle: t.ge.eleves.relanceFamille.demanderTuteur,
              ),
            ],
          ],
          if (c.code == null || c.code == 'creneau_manquant')
            if (c.proposition == null && c.classe == null) ...<Widget>[
              Ecart.vLg,
              ActionPrincipale(
                key: const ValueKey<String>('placer-heures'),
                libelle: sansHeure
                    ? t.placer.direHeures
                    : t.placer.changerHeures,
                niveau: NiveauAction.secondaire,
                onPress: () => unawaited(_changerHeures(c)),
              ),
              if (v.demande case final String demande) ...<Widget>[
                Ecart.vXs,
                ActionPrincipale(
                  key: const ValueKey<String>('placer-fermer-demande'),
                  libelle: t.cy.fermer.titre,
                  niveau: NiveauAction.tertiaire,
                  enCours: enCours == 'fermer-$demande',
                  onPress: enCours == null
                      ? () => unawaited(_fermer(demande))
                      : null,
                ),
              ],
            ],
        ],
      ),
    );
  }

  String _dejaOui(ChoixEnseignant c, PersonnePlacer e) => c.classe == null
      ? t.placer.dejaOui(nom: e.prenom, prenom: c.eleve.prenom)
      : t.placer.dejaOuiClasse(nom: e.prenom);

  /// Le dernier choix : la classe existe, l'eleve dedans, elle attend.
  Widget _sansEnseignant(ChoixEnseignant c) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      SectionHeader(titre: t.placer.sansEnseignant.titre),
      Ecart.vSm,
      PhrasePlacer(t.placer.sansEnseignant.phrase(prenom: c.eleve.prenom)),
      Ecart.vSm,
      PhrasePlacer('${heuresEtVille(c.voeu)}.'),
      Ecart.vLg,
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: ActionPrincipale(
          key: const ValueKey<String>('placer-sans-enseignant'),
          libelle: t.placer.sansEnseignant.action(prenom: c.eleve.prenom),
          niveau: NiveauAction.secondaire,
          pleineLargeur: false,
          enCours: enCours == 'sans-${c.eleve.id}',
          onPress: enCours == null
              ? () => unawaited(
                  placerSansEnseignant(
                    c.eleve,
                    creneaux: _heures,
                    fuseau: _heures == null ? null : c.voeu.fuseau,
                    vu: c.voeu.base,
                  ),
                )
              : null,
        ),
      ),
    ],
  );

  Widget _carteProposition(ChoixEnseignant c, PropositionPlacer p) {
    final PersonnePlacer e = p.enseignant;
    return AppCard(
      key: const ValueKey<String>('placer-proposition'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TetePersonne(
            personne: e,
            titre: t.placer.propose(nom: e.nomComplet),
            ligne: p.perimee
                ? t.placer.perimee
                : e.feminin
                ? t.placer.femme.attend
                : t.placer.homme.attend,
          ),
          Ecart.vSm,
          PhrasePlacer(
            '${joursEtHeures(p.voeu.academie)}. ${villeEnTete(p.voeu.fuseauAcademie)}.',
          ),
          if (phraseLangue(
                p.voeu.langue,
                seconde: p.voeu.seconde,
                plusieurs: (c.classe?.eleves.length ?? 1) > 1,
              )
              case final String l)
            PhrasePlacer(l, forte: p.voeu.seconde),
          Ecart.vLg,
          if (!p.perimee) ...<Widget>[
            ActionPrincipale(
              key: const ValueKey<String>('placer-deja-oui'),
              libelle: _dejaOui(c, e),
              niveau: NiveauAction.secondaire,
              enCours: enCours == 'placer-${c.eleve.id}-${e.id}',
              onPress: enCours == null
                  ? () => unawaited(
                      placer(
                        c.eleve,
                        e,
                        classeEnAttente: c.classe != null,
                        creneaux: c.classe != null ? null : p.voeu.creneaux,
                        fuseau: c.classe != null ? null : p.voeu.fuseau,
                        vu: p.voeu.base,
                      ),
                    )
                  : null,
            ),
            Ecart.vXs,
          ],
          ActionPrincipale(
            key: const ValueKey<String>('placer-retirer'),
            libelle: t.placer.retirer,
            niveau: NiveauAction.tertiaire,
            enCours: enCours == 'retirer-${p.id}',
            onPress: enCours == null ? () => unawaited(retirer(p)) : null,
          ),
        ],
      ),
    );
  }

  Widget _enseignants(ChoixEnseignant c) {
    final AppPalette palette = AppPalette.of(context);
    final List<HeureCours> a = c.voeu.academie;
    final bool personne = !c.candidats.any(
      (CandidatPlacer x) => x.etat.possible,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(titre: t.placer.enseignants),
        Ecart.vLg,
        if (c.candidats.isEmpty)
          SansLangue(
            voeu: c.voeu,
            eleves: c.classe?.eleves ?? <PersonnePlacer>[c.eleve],
            feminin: c.eleve.feminin,
            onFait: relire,
          )
        else if (personne) ...<Widget>[
          PhrasePlacer(
            memeHeure(a)
                ? t.placer.personneLibre(heure: heureDe(a.first))
                : t.placer.personneLibreCesHeures,
            encre: palette.inkAlert,
            forte: true,
          ),
          Ecart.vLg,
        ],
        EnColonnes(
          largeurCarte: 320,
          maximum: 2,
          enfants: <Widget>[
            for (final (int i, CandidatPlacer x) in c.candidats.indexed)
              _carteCandidat(c, x, premier: i == 0 && !_classeDAbord(c)),
          ],
        ),
      ],
    );
  }

  Widget _carteCandidat(
    ChoixEnseignant c,
    CandidatPlacer x, {
    required bool premier,
  }) {
    final AppPalette palette = AppPalette.of(context);
    final PersonnePlacer e = x.personne;
    final String? refus = refusCandidat(x);
    final String? voisin = voisinCandidat(x);
    final List<HeureCours> autre = x.autreHeure;
    final bool demandable =
        c.voeu.demande != null &&
        memeHeure(autre) &&
        (_heures == null || _heures!.length == autre.length);
    return AppCard(
      key: ValueKey<String>('placer-candidat-${e.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          TetePersonne(
            personne: e,
            titre: titreCandidat(x),
            ligne: chargeCandidat(x),
          ),
          if (phraseLangue(
                x.langue,
                seconde: x.seconde,
                plusieurs: (c.classe?.eleves.length ?? 1) > 1,
              )
              case final String l) ...<Widget>[
            Ecart.vMd,
            PhrasePlacer(l, forte: x.seconde),
          ],
          if (voisin != null) ...<Widget>[
            Ecart.vMd,
            PhrasePlacer(
              voisin,
              encre: x.longue
                  ? palette.inkWarning
                  : x.attente != null
                  ? palette.inkSuccess
                  : null,
            ),
          ],
          if (limiteCandidat(x) case final String limite) ...<Widget>[
            Ecart.vMd,
            PhrasePlacer(limite, encre: palette.inkWarning),
          ],
          if (refus != null) ...<Widget>[
            Ecart.vMd,
            PhrasePlacer(refus, encre: palette.inkAlert),
          ],
          if (x.etat.possible && c.empechement == null) ...<Widget>[
            Ecart.vLg,
            ActionPrincipale(
              key: ValueKey<String>('placer-proposer-${e.id}'),
              libelle: t.placer.proposerA(nom: e.prenom),
              niveau: premier && refus == null
                  ? NiveauAction.principale
                  : NiveauAction.secondaire,
              enCours: enCours == 'proposer-${c.eleve.id}-${e.id}',
              onPress: enCours == null
                  ? () => unawaited(
                      proposer(
                        c.eleve,
                        e,
                        creneaux: _heures,
                        fuseau: _heures == null ? null : c.voeu.fuseau,
                        vu: c.voeu.base,
                      ),
                    )
                  : null,
            ),
          ],
          // Les heures d'une classe qui existe ne se changent pas ici.
          if (autre.isNotEmpty && c.classe == null) ...<Widget>[
            Ecart.vLg,
            PhrasePlacer(_phraseAutre(x)),
            Ecart.vSm,
            ActionPrincipale(
              key: ValueKey<String>('placer-autre-${e.id}'),
              libelle: demandable
                  ? t.placer.heure.demander(heure: heureDe(autre.first))
                  : t.placer.heure.essayer(heure: heureDe(autre.first)),
              niveau: NiveauAction.secondaire,
              enCours:
                  enCours ==
                  'demander-${autre.first.heure}-${autre.first.minute}',
              onPress: enCours == null
                  ? () => demandable
                        ? unawaited(_demander(c, autre))
                        : _prendre(autre)
                  : null,
            ),
          ],
          Ecart.vXs,
          ActionPrincipale(
            key: ValueKey<String>('placer-journee-${e.id}'),
            libelle: t.placer.voirJournee(deNom: deDevant(e.prenom)),
            niveau: NiveauAction.tertiaire,
            onPress: () => unawaited(
              voirJournee(e, c.eleve, voeu: c.voeu, creneaux: _heures),
            ),
          ),
          if (x.etat.possible && c.empechement == null)
            ActionPrincipale(
              key: ValueKey<String>('placer-tout-de-suite-${e.id}'),
              libelle: _dejaOui(c, e),
              niveau: NiveauAction.tertiaire,
              enCours: enCours == 'placer-${c.eleve.id}-${e.id}',
              onPress: enCours == null
                  ? () => unawaited(
                      placer(
                        c.eleve,
                        e,
                        classeEnAttente: c.classe != null,
                        creneaux: _heures,
                        fuseau: _heures == null ? null : c.voeu.fuseau,
                        vu: c.voeu.base,
                      ),
                    )
                  : null,
            ),
        ],
      ),
    );
  }

  /// L'autre heure, a l'heure de la famille : celle du bouton qui suit.
  String _phraseAutre(CandidatPlacer x) {
    final bool f = x.personne.feminin;
    final String heure = heureDansVille(
      x.autreHeure,
      _choix.requireValue.voeu.fuseau,
    );
    final bool suite = x.etat.possible && x.attente != null;
    if (suite) {
      return f
          ? t.placer.femme.enchainerait(heure: heure)
          : t.placer.homme.enchainerait(heure: heure);
    }
    return f
        ? t.placer.femme.libreA(heure: heure)
        : t.placer.homme.libreA(heure: heure);
  }
}

class _Ferme extends StatelessWidget {
  const _Ferme({required this.choix});

  final ChoixEnseignant choix;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PhrasePlacer(
          choix.code == 'deja_en_classe'
              ? t.placer.dejaPlace(prenom: choix.eleve.prenom)
              : t.placer.nonAccepte,
          forte: true,
        ),
        Ecart.vLg,
        ActionPrincipale(
          key: const ValueKey<String>('placer-dossier'),
          libelle: t.placer.voirDossier,
          niveau: NiveauAction.secondaire,
          onPress: () =>
              context.go(RoutesGestionEleves.elevePour(choix.eleve.id)),
        ),
      ],
    ),
  );
}
