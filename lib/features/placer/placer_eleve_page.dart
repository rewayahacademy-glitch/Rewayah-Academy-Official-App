/// Placer un eleve : ses heures, chaque enseignant possible avec ce qui va et
/// ce qui ne va pas, l'autre heure qui l'arrange, ou une classe qui existe.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/gestion_eleves/port_demandes_creneaux.dart';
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
import 'classes_existantes.dart';
import 'composants_placer.dart';
import 'feuille_heures.dart';
import 'gestes_placer.dart';
import 'phrases_placer.dart';

/// La page d'un eleve a placer.
class PlacerElevePage extends ConsumerStatefulWidget {
  const PlacerElevePage({required this.eleveId, super.key});

  final String eleveId;

  @override
  ConsumerState<PlacerElevePage> createState() => _EtatPlacerEleve();
}

class _EtatPlacerEleve extends ConsumerState<PlacerElevePage>
    with GestesPlacer<PlacerElevePage> {
  AsyncValue<ChoixEnseignant> _choix =
      const AsyncValue<ChoixEnseignant>.loading();

  /// Les heures convenues ici, ou `null` : celles de la famille.
  List<HeureCours>? _heures;

  @override
  void initState() {
    super.initState();
    unawaited(_lire());
  }

  @override
  void relire() => unawaited(_lire());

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

  @override
  Widget build(BuildContext context) {
    final ChoixEnseignant? lu = _choix.value;
    return PageShell(
      titre: lu == null || lu.eleve.prenom.isEmpty
          ? t.placer.titre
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
              if (c.proposition case final PropositionPlacer p)
                _carteProposition(c, p)
              else if (c.code == 'famille_reflechit')
                AppCard(child: PhrasePlacer(t.placer.familleReflechit))
              else if (c.voeu.creneaux.isNotEmpty)
                _enseignants(c),
              if (c.proposition == null) ...<Widget>[
                Ecart.vSection,
                ClassesExistantes(
                  classes: c.classes,
                  fuseau: c.voeu.fuseauAcademie,
                  enCours: enCours,
                  onMettre: (ClassePlacer x) => unawaited(
                    faire(
                      'classe-${x.id}',
                      (String cle) => mettreDansClasse(
                        ref,
                        eleve: c.eleve.id,
                        classe: x.id,
                        cle: cle,
                      ),
                      fait: (_) => t.placer.fait.misEnClasse(
                        prenom: c.eleve.prenom,
                        classe: x.libelle,
                      ),
                      defaire: (_) =>
                          () => unawaited(defaire(c.eleve, x.id)),
                    ),
                  ),
                ),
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
                  SizedBox(width: 340, child: eleve),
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

  Widget _carteEleve(ChoixEnseignant c) {
    final VoeuPlacer v = c.voeu;
    final bool sansHeure = v.creneaux.isEmpty;
    return AppCard(
      key: const ValueKey<String>('placer-eleve'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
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
          if (c.code == null || c.code == 'creneau_manquant')
            if (c.proposition == null) ...<Widget>[
              Ecart.vLg,
              ActionPrincipale(
                key: const ValueKey<String>('placer-heures'),
                libelle: sansHeure
                    ? t.placer.direHeures
                    : t.placer.changerHeures,
                niveau: NiveauAction.secondaire,
                onPress: () => unawaited(_changerHeures(c)),
              ),
            ],
        ],
      ),
    );
  }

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
          Ecart.vLg,
          if (!p.perimee) ...<Widget>[
            ActionPrincipale(
              key: const ValueKey<String>('placer-deja-oui'),
              libelle: t.placer.dejaOui(nom: e.prenom, prenom: c.eleve.prenom),
              niveau: NiveauAction.secondaire,
              enCours: enCours == 'placer-${c.eleve.id}-${e.id}',
              onPress: enCours == null
                  ? () => unawaited(
                      placer(
                        c.eleve,
                        e,
                        creneaux: p.voeu.creneaux,
                        fuseau: p.voeu.fuseau,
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
          PhrasePlacer(t.placer.personne, encre: palette.inkAlert)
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
              _carteCandidat(c, x, premier: i == 0),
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
    final bool longue = (x.attente ?? 0) > attenteLongue;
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
          if (voisin != null) ...<Widget>[
            Ecart.vMd,
            PhrasePlacer(
              voisin,
              encre: longue
                  ? palette.inkWarning
                  : x.attente != null
                  ? palette.inkSuccess
                  : null,
            ),
          ],
          if (refus != null) ...<Widget>[
            Ecart.vMd,
            PhrasePlacer(refus, encre: palette.inkAlert),
          ],
          if (x.etat.possible) ...<Widget>[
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
                      ),
                    )
                  : null,
            ),
          ],
          if (autre.isNotEmpty) ...<Widget>[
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
            // Convenu de vive voix : la meme heure, sans reposer la question.
            if (demandable)
              ActionPrincipale(
                key: ValueKey<String>('placer-essayer-${e.id}'),
                libelle: t.placer.heure.essayer(heure: heureDe(autre.first)),
                niveau: NiveauAction.tertiaire,
                onPress: () => _prendre(autre),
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
          if (x.etat.possible)
            ActionPrincipale(
              key: ValueKey<String>('placer-tout-de-suite-${e.id}'),
              libelle: t.placer.dejaOui(nom: e.prenom, prenom: c.eleve.prenom),
              niveau: NiveauAction.tertiaire,
              enCours: enCours == 'placer-${c.eleve.id}-${e.id}',
              onPress: enCours == null
                  ? () => unawaited(
                      placer(
                        c.eleve,
                        e,
                        creneaux: _heures,
                        fuseau: _heures == null ? null : c.voeu.fuseau,
                      ),
                    )
                  : null,
            ),
        ],
      ),
    );
  }

  /// L'autre heure se dit a l'heure de la famille, celle qu'on lui demande,
  /// et a celle de l'academie.
  String _phraseAutre(CandidatPlacer x) {
    final bool f = x.personne.feminin;
    final String heure = memeHeure(x.autreHeureAcademie)
        ? '${heureDe(x.autreHeureAcademie.first)} (${villeEnTete(_choix.requireValue.voeu.fuseauAcademie)})'
        : joursEtHeures(x.autreHeureAcademie);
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
