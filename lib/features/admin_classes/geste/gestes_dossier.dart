// GESTION-CLASSES, CL-E3 : les gestes qui agissent sur les gens d'une classe :
// changer d'enseignant (`changer_enseignant_classe`), placer un eleve
// (`placer_eleve`, choisi parmi `eleves_conseilles_classe`), retirer un eleve
// (`retirer_de_classe`), fermer la classe (`fermer_classe`). Chacun remplit
// la page `PageGesteClasse` : champs, apercu, motif, confirmation.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:go_router/go_router.dart';

import '../../../core/formulaires/motifs_proposes.dart';
import '../../../core/gestion_eleves/modeles_classes.dart';
import '../../../core/gestion_eleves/modeles_dossier_classe.dart';
import '../../../core/gestion_eleves/page_curseur.dart';
import '../../../core/gestion_eleves/port_conseils.dart';
import '../../../core/gestion_eleves/port_dossier_classe.dart';
import '../../../core/gestion_eleves/port_gestes_classe.dart';
import '../../../core/gestion_eleves/port_placement.dart';
import '../../../core/i18n/strings.g.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/router/routes_gestion_eleves.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/empty_state.dart';
import '../../admin_inscriptions/libelles_inscriptions.dart' show phraseRaison;
import '../libelles_classes.dart';
import 'gestes_communs.dart';
import 'page_geste_classe.dart';

/// Les enseignants conseilles pour une classe (moteur `enseignants_conseilles`).
final FutureProviderFamily<PageCurseur<Conseil>, String>
enseignantsConseillesClasseProvider = FutureProvider.autoDispose
    .family<PageCurseur<Conseil>, String>(
      (Ref ref, String classe) =>
          ref.watch(portConseilsProvider).enseignantsConseilles(classe),
      retry: (int _, Object _) => null,
    );

String _contexteClasse(DossierClasse d) {
  final LigneClasse c = d.classe;
  return <String>[
    t.ge.classes.geste.classeNommee(nom: nomDossier(d)),
    libellePublicClasse(c),
    c.langue?.nom ?? t.ge.classes.langueAPoser,
    creneauxEnMots(c),
  ].where((String s) => s.isNotEmpty).join(' · ');
}

String _nomEnseignant(EnseignantDossierClasse? e) => e?.complet ?? '';

/// Changer (ou donner) l'enseignant attitre de la classe.
class GesteChangerEnseignant extends ConsumerStatefulWidget {
  /// Cree la page.
  const GesteChangerEnseignant({required this.dossier, super.key});

  /// Le dossier de la classe.
  final DossierClasse dossier;

  @override
  ConsumerState<GesteChangerEnseignant> createState() => _ChangerEtat();
}

class _ChangerEtat extends ConsumerState<GesteChangerEnseignant> {
  String? _choix;

  @override
  Widget build(BuildContext context) {
    final l = t.ge.classes.geste;
    final DossierClasse d = widget.dossier;
    final String id = d.classe.id;
    final bool premier = d.enseignant == null;
    final AsyncValue<PageCurseur<Conseil>> lu = ref.watch(
      enseignantsConseillesClasseProvider(id),
    );
    final List<Conseil> candidats = <Conseil>[
      for (final Conseil c in lu.value?.lignes ?? const <Conseil>[])
        if (c.cible is CibleEnseignant && c.cible.id != d.enseignant?.id) c,
    ];
    String? nomChoisi;
    for (final Conseil c in candidats) {
      final CibleConseil cible = c.cible;
      if (cible.id == _choix && cible is CibleEnseignant) {
        nomChoisi = '${cible.prenom} ${cible.nom}'.trim();
      }
    }
    final String nouveau = nomChoisi ?? l.leNouvelEnseignant;
    final String ancien = _nomEnseignant(d.enseignant);
    return PageGesteClasse(
      titre: premier ? l.enseignant.titrePremier : l.enseignant.titre,
      libelleRetour: l.classeNommee(nom: nomDossier(d)),
      adresseRetour: RoutesGestionEleves.classePour(id),
      contexte: _contexteClasse(d),
      numeroMotif: 2,
      motifs: <String>[
        l.enseignant.motifDepart,
        l.enseignant.motifAbsences,
        l.enseignant.motifDemandeEnseignant,
        l.enseignant.motifDemandeFamilles,
      ],
      libelleBouton: premier ? l.enseignant.boutonPremier : l.enseignant.bouton,
      formulaire: <Widget>[
        TitreChampGeste(titre: l.enseignant.champ, aide: l.enseignant.aide),
        ListeOptionsGeste(
          etat: lu,
          vide: l.enseignant.aucun,
          onReessayer: () =>
              ref.invalidate(enseignantsConseillesClasseProvider(id)),
          options: () => <Widget>[
            for (final Conseil c in candidats)
              if (c.cible is CibleEnseignant)
                OptionCarteGeste(
                  cle: ValueKey<String>('enseignant-${c.cible.id}'),
                  titre:
                      '${(c.cible as CibleEnseignant).prenom} ${(c.cible as CibleEnseignant).nom}'
                          .trim(),
                  detail: l.enseignant.charge(
                    n: '${(c.cible as CibleEnseignant).classes}',
                  ),
                  raisons: c.raisons,
                  bande: c.conforme ? l.conseille : l.neConvientPasBande,
                  choisissable: c.conforme,
                  retenue: _choix == c.cible.id,
                  onChoix: () => setState(() => _choix = c.cible.id),
                ),
          ],
        ),
      ],
      apercu: <LigneApercu>[
        LigneApercu(TonApercu.fait, l.enseignant.apercuSeances(nom: nouveau)),
        LigneApercu(
          TonApercu.fait,
          l.enseignant.apercuPrevenus(
            ancien: ancien.isEmpty ? l.aucunAncien : ancien,
            nouveau: nouveau,
            n: '${d.eleves.length}',
          ),
        ),
        LigneApercu(TonApercu.info, l.enseignant.apercuFamilles),
        LigneApercu(TonApercu.info, l.apercuJournal),
      ],
      valider: () => _choix == null ? l.enseignant.choisir : null,
      appeler: (WidgetRef r, String motif, String cle) => r
          .read(portGestesClasseProvider)
          .changerEnseignant(id, _choix!, motif: motif, cle: cle),
      apres: (BuildContext c, WidgetRef r, _) => versLeDossier(
        c,
        r,
        id,
        l.enseignant.fait(nom: nouveau, classe: nomDossier(d)),
      ),
    );
  }
}

/// Placer un eleve sans classe dans la classe, parmi les eleves que le moteur
/// inverse conseille.
class GestePlacerEleve extends ConsumerStatefulWidget {
  /// Cree la page ; [eleveId] preselectionne un eleve.
  const GestePlacerEleve({required this.dossier, this.eleveId, super.key});

  /// Le dossier de la classe.
  final DossierClasse dossier;

  /// L'eleve a preselectionner.
  final String? eleveId;

  @override
  ConsumerState<GestePlacerEleve> createState() => _PlacerEtat();
}

class _PlacerEtat extends ConsumerState<GestePlacerEleve> {
  String? _choix;
  bool _initialise = false;

  @override
  Widget build(BuildContext context) {
    final l = t.ge.classes.geste;
    final DossierClasse d = widget.dossier;
    final String id = d.classe.id;
    final RequeteConseillesClasse requete = (classe: id, curseur: null);
    final AsyncValue<PageElevesConseilles> lu = ref.watch(
      elevesConseillesClasseProvider(requete),
    );
    final List<EleveConseilleClasse> lignes =
        lu.value?.lignes ?? const <EleveConseilleClasse>[];
    if (!_initialise && lu.hasValue) {
      _initialise = true;
      final EleveConseilleClasse? voulu = lignes
          .where(
            (EleveConseilleClasse e) =>
                e.id == widget.eleveId && e.placementPossible,
          )
          .firstOrNull;
      _choix =
          voulu?.id ??
          lignes
              .where((EleveConseilleClasse e) => e.placementPossible)
              .firstOrNull
              ?.id;
    }
    final EleveConseilleClasse? choisi = lignes
        .where((EleveConseilleClasse e) => e.id == _choix)
        .firstOrNull;
    final int apres = d.eleves.length + 1;
    final String prenom = choisi?.prenom ?? l.placer.lEleve;
    final bool aucunPossible =
        lu.hasValue &&
        !lignes.any((EleveConseilleClasse e) => e.placementPossible);
    return PageGesteClasse(
      titre: l.placer.titre,
      libelleRetour: l.classeNommee(nom: nomDossier(d)),
      adresseRetour: RoutesGestionEleves.classePour(id),
      contexte: _contexteClasse(d),
      motif: ModeMotif.facultatif,
      numeroMotif: 2,
      motifParDefaut: l.placer.motifParDefaut,
      libelleBouton: l.placer.bouton(prenom: prenom),
      etat: aucunPossible && lignes.isEmpty
          ? EmptyState(
              message: l.placer.aucunTitre,
              invitation: l.placer.aucunDetail,
              icone: AppIcons.rienAAfficher,
            )
          : null,
      formulaire: <Widget>[
        TitreChampGeste(titre: l.placer.champ, aide: l.placer.aide),
        ListeOptionsGeste(
          etat: lu,
          vide: l.placer.aucunTitre,
          onReessayer: () =>
              ref.invalidate(elevesConseillesClasseProvider(requete)),
          options: () => <Widget>[
            for (final EleveConseilleClasse e in lignes)
              OptionCarteGeste(
                cle: ValueKey<String>('eleve-${e.id}'),
                titre: e.complet.isEmpty ? l.placer.eleveMasque : e.complet,
                detail: <String>[
                  if (e.type == 'adulte')
                    l.placer.adulte
                  else if ((e.tranche ?? '').isNotEmpty)
                    e.tranche!,
                  if ((e.langue ?? '').isNotEmpty) e.langue!,
                ].join(' · '),
                raisons: e.raisons,
                bande: switch (e.bande) {
                  BandeConseil.conseille => l.conseille,
                  BandeConseil.possible => l.possible,
                  BandeConseil.neConvientPas => l.neConvientPasBande,
                },
                mention: e.prerequis.isEmpty
                    ? null
                    : e.prerequis
                          .map(
                            (String p) => phraseRaison(
                              RaisonConseil(code: p, sens: 'bloque'),
                            ),
                          )
                          .join(' · '),
                choisissable: e.placementPossible,
                retenue: _choix == e.id,
                onChoix: () => setState(() => _choix = e.id),
              ),
            if (lu.value?.tronque ?? false)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(l.placer.tronque),
              ),
          ],
        ),
      ],
      apercu: <LigneApercu>[
        LigneApercu(
          TonApercu.fait,
          l.placer.apercuEffectif(
            classe: nomDossier(d),
            n: '$apres',
            cap: '${d.classe.capacite}',
          ),
        ),
        LigneApercu(TonApercu.fait, l.placer.apercuFamille),
        LigneApercu(TonApercu.fait, l.placer.apercuEnseignant),
        LigneApercu(TonApercu.info, l.placer.apercuServeur),
      ],
      valider: () => _choix == null ? l.placer.choisir : null,
      appeler: (WidgetRef r, String motif, String cle) => r
          .read(portPlacementProvider)
          .placer(_choix!, id, motif: motif, cle: cle),
      apres: (BuildContext c, WidgetRef r, _) => versLeDossier(
        c,
        r,
        id,
        l.placer.fait(prenom: prenom, classe: nomDossier(d)),
      ),
    );
  }
}

/// Retirer un eleve de la classe, sans depart.
class GesteRetirerEleve extends ConsumerWidget {
  /// Cree la page.
  const GesteRetirerEleve({
    required this.dossier,
    required this.eleveId,
    super.key,
  });

  /// Le dossier de la classe.
  final DossierClasse dossier;

  /// L'eleve a retirer.
  final String eleveId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = t.ge.classes.geste;
    final DossierClasse d = dossier;
    final String id = d.classe.id;
    final EleveDossierClasse? e = d.eleves
        .where((EleveDossierClasse x) => x.id == eleveId)
        .firstOrNull;
    final String nom = e == null || e.complet.isEmpty
        ? l.placer.lEleve
        : e.complet;
    return PageGesteClasse(
      titre: l.retirer.titre,
      libelleRetour: l.classeNommee(nom: nomDossier(d)),
      adresseRetour: RoutesGestionEleves.classePour(id),
      contexte: _contexteClasse(d),
      numeroMotif: 2,
      motifs: MotifsProposes.retraitEleve(),
      libelleBouton: l.retirer.bouton,
      destructif: true,
      etat: e == null
          ? EmptyState(
              message: l.retirer.absent,
              icone: AppIcons.rienAAfficher,
              libelleAction: l.classeNommee(nom: nomDossier(d)),
              onAction: () => context.go(RoutesGestionEleves.classePour(id)),
            )
          : null,
      formulaire: <Widget>[
        TitreChampGeste(titre: l.retirer.champ),
        Text(nom, style: Theme.of(context).textTheme.titleMedium),
      ],
      apercu: <LigneApercu>[
        LigneApercu(TonApercu.attention, l.retirer.apercuSansClasse(nom: nom)),
        LigneApercu(TonApercu.fait, l.retirer.apercuFamille),
        LigneApercu(TonApercu.info, l.apercuJournal),
      ],
      valider: () => null,
      appeler: (WidgetRef r, String motif, String cle) => r
          .read(portPlacementProvider)
          .retirerDeClasse(eleveId, id, motif: motif, cle: cle),
      apres: (BuildContext c, WidgetRef r, _) => versLeDossier(
        c,
        r,
        id,
        l.retirer.fait(nom: nom, classe: nomDossier(d)),
      ),
    );
  }
}

/// Fermer la classe : sortie de la vie, avec une nature et un motif.
class GesteFermerClasse extends ConsumerStatefulWidget {
  /// Cree la page.
  const GesteFermerClasse({required this.dossier, super.key});

  /// Le dossier de la classe.
  final DossierClasse dossier;

  @override
  ConsumerState<GesteFermerClasse> createState() => _FermerEtat();
}

class _FermerEtat extends ConsumerState<GesteFermerClasse> {
  NatureFermeture? _nature;

  @override
  Widget build(BuildContext context) {
    final l = t.ge.classes.geste;
    final DossierClasse d = widget.dossier;
    final String id = d.classe.id;
    final int n = d.eleves.length;
    final String natureDite = _nature == null
        ? l.fermer.laNature
        : _libelleNature(_nature!);
    final List<(NatureFermeture, String, String)>
    natures = <(NatureFermeture, String, String)>[
      (
        NatureFermeture.fauteEleves,
        l.fermer.fauteEleves,
        l.fermer.fauteElevesDetail,
      ),
      (NatureFermeture.fusionnee, l.fermer.fusionnee, l.fermer.fusionneeDetail),
      (NatureFermeture.scindee, l.fermer.scindee, l.fermer.scindeeDetail),
      (NatureFermeture.fin, l.fermer.fin, l.fermer.finDetail),
      (NatureFermeture.erreur, l.fermer.parErreur, l.fermer.parErreurDetail),
    ];
    return PageGesteClasse(
      titre: l.fermer.titre,
      libelleRetour: l.classeNommee(nom: nomDossier(d)),
      adresseRetour: RoutesGestionEleves.classePour(id),
      contexte: <String>[
        _contexteClasse(d),
        l.fermer.contexteEleves(n: '$n'),
        l.fermer.contexteReports(n: '${d.aReprogrammer.length}'),
      ].join(' · '),
      numeroMotif: 2,
      motifs: MotifsProposes.clotureClasse(),
      confirmation: l.fermer.compris,
      destructif: true,
      libelleBouton: l.fermer.bouton,
      formulaire: <Widget>[
        TitreChampGeste(titre: l.fermer.champ),
        for (final (NatureFermeture, String, String) x in natures)
          OptionCarteGeste(
            cle: ValueKey<String>('nature-${x.$1.code}'),
            titre: x.$2,
            detail: x.$3,
            retenue: _nature == x.$1,
            onChoix: () => setState(() => _nature = x.$1),
          ),
      ],
      apercu: <LigneApercu>[
        LigneApercu(
          TonApercu.attention,
          l.fermer.apercuSeances(nature: natureDite),
        ),
        if (d.aReprogrammer.isNotEmpty)
          LigneApercu(
            TonApercu.attention,
            l.fermer.apercuReports(n: '${d.aReprogrammer.length}'),
          ),
        LigneApercu(
          TonApercu.fait,
          d.enseignant == null
              ? l.fermer.apercuSansEnseignant
              : l.fermer.apercuEnseignant(nom: _nomEnseignant(d.enseignant)),
        ),
        LigneApercu(
          TonApercu.info,
          n == 0 ? l.fermer.apercuAucunEleve : l.fermer.apercuEleves(n: '$n'),
        ),
        LigneApercu(TonApercu.attention, l.fermer.apercuDefinitif),
      ],
      valider: () => _nature == null ? l.fermer.choisir : null,
      appeler: (WidgetRef r, String motif, String cle) => r
          .read(portGestesClasseProvider)
          .fermer(id, _nature!, motif: motif, cle: cle),
      apres: (BuildContext c, WidgetRef r, _) =>
          versLeDossier(c, r, id, l.fermer.fait(classe: nomDossier(d))),
    );
  }

  String _libelleNature(NatureFermeture n) {
    final l = t.ge.classes.geste.fermer;
    return switch (n) {
      NatureFermeture.fauteEleves => l.fauteEleves,
      NatureFermeture.fusionnee => l.fusionnee,
      NatureFermeture.scindee => l.scindee,
      NatureFermeture.fin => l.fin,
      NatureFermeture.erreur => l.parErreur,
    }.toLowerCase();
  }
}
