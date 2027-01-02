// Sous la photo et le nom : la phase, les signaux (plusieurs a la fois), le
// depart date ou prevu, « Fait partie de la famille X » avec les freres et
// soeurs cliquables, et ce qui manque. Tout vient du serveur (`dossier_eleve`,
// `lire_famille`) : rien n'est calcule ici. Si le dossier n'est pas lisible, la
// fiche reste exacte et un bandeau le dit.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/admin/fiche_eleve_direction.dart';
import '../../../core/admin/whatsapp_direction.dart';
import '../../../core/gestion_eleves/capacites_direction.dart';
import '../../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../../core/gestion_eleves/modeles_personnes.dart';
import '../../../core/gestion_eleves/port_corrections_comptes.dart'
    show PersonneFamille, elevesDeFamille;
import '../../../core/gestion_eleves/port_noms.dart';
import '../../../core/i18n/isolat_bidi.dart' show isolerSens;
import '../../../core/i18n/strings.g.dart';
import '../../../core/reseau/service_reseau.dart';
import '../../../core/router/routes_gestion_eleves.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/bandeau_attention.dart';
import '../../../core/widgets/lien_fleche.dart';
import '../../../core/widgets/pays_enseignant.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_pill.dart';
import '../../admin_admissions/ligne_whatsapp_direction.dart';
import '../../admin_demandes_creneaux/ligne_creneau_choisi.dart';
import '../../admin_eleves/bloc_nom_a_verifier.dart';
import '../../admin_eleves/libelles_eleves.dart'
    show
        choixAMontrer,
        dateInsecable,
        libelleSituation,
        nomLangueConnu,
        phraseSousPastille,
        situationOuPhase,
        tonSituation;
import '../../admin_eleves/noms_a_verifier_ui.dart';
import '../../foyer/fiche_eleve_page.dart' show SurfaceFiche;
import 'corrections_eleve_dossier.dart'
    show RelancerFamille, ouvrirChangerPhoto;
import 'depart_dossier.dart';
import 'fournisseurs_dossier.dart';
import 'libelles_dossier.dart';
import 'menu_corrections_dossier.dart' show peutCorriger;

/// La tete du dossier : phase, signaux, famille, ce qui manque.
class TeteDossier extends ConsumerWidget {
  /// Cree la tete.
  const TeteDossier({required this.fiche, super.key});

  /// La fiche de l'eleve (deja lue).
  final FicheEleveDirection fiche;

  /// La carte de la tete.
  static const Key cle = ValueKey<String>('dossier-tete');

  /// La ligne « Lien avec le titulaire ».
  static const Key cleLien = ValueKey<String>('dossier-lien');

  /// La phrase d'etat du serveur (LOT 3, ligne 16 : la meme que la liste, le
  /// volet et la famille).
  static const Key clePhrase = ValueKey<String>('dossier-phrase-etat');

  /// Le pays du fuseau de la famille, avec son drapeau.
  static const Key clePays = ValueKey<String>('dossier-pays');

  /// « Horaires envoyes le ... ».
  static const Key cleRelance = ValueKey<String>('dossier-relance');

  /// Le bandeau « phase et placement non disponibles ».
  static const Key cleIndisponible = ValueKey<String>('dossier-indisponible');

  /// La pastille de la situation, le meme mot que la liste.
  static const Key cleSituation = ValueKey<String>('dossier-situation');

  /// Le choix du cours.
  static const Key cleChoix = ValueKey<String>('dossier-choix-cours');

  /// La langue de cours en toutes lettres.
  static const Key cleLangue = ValueKey<String>('dossier-langue');

  /// Une ligne de « Ce qui manque » : `classe`, `photo`, `dossier`, `whatsapp`.
  static Key cleManque(String code) => ValueKey<String>('dossier-manque-$code');

  /// Le geste d'une ligne de « Ce qui manque ».
  static Key cleGeste(String code) =>
      ValueKey<String>('dossier-manque-geste-$code');

  /// « Ce geste n'est pas ouvert a votre compte. »
  static const Key cleSansGeste = ValueKey<String>('dossier-manque-sans-geste');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<DossierEleve?> lecture = ref.watch(
      dossierEleveProvider(fiche.id),
    );
    final k = t.ge.eleves.dossier;
    if (lecture.hasError || (lecture.hasValue && lecture.value == null)) {
      return BandeauAttention(
        key: cleIndisponible,
        titre: k.indisponible.titre,
        message: k.indisponible.phrase,
        action: LienFleche(
          libelle: k.indisponible.action,
          fleche: false,
          onPress: () => ref.invalidate(dossierEleveProvider(fiche.id)),
        ),
      );
    }
    final DossierEleve? d = lecture.value;
    if (d == null) return const Skeleton.texte(lignes: 2);
    return KeyedSubtree(
      key: cle,
      child: SurfaceFiche(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _Pastilles(dossier: d),
            // La phrase d'etat du serveur, la meme que la liste, le volet et
            // la famille ; tue quand elle ne redirait que la pastille.
            if (phraseSousPastille(d.etat, phase: d.phase)
                case final String phrase) ...<Widget>[
              Ecart.vSm,
              Text(
                phrase,
                key: clePhrase,
                style: AppPalette.of(context).inkStrong.applyTo(
                  Theme.of(context).textTheme.bodyLarge ?? const TextStyle(),
                ),
              ),
            ],
            // En classe, cours individuel, ou pas encore choisi : la phrase de
            // la liste.
            if (choixAMontrer(d.choixCours, d.phase)
                case final String choix) ...<Widget>[
              Ecart.vXs,
              Text(
                choix,
                key: cleChoix,
                style: AppPalette.of(context).inkStrong.applyTo(
                  Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
                ),
              ),
              LigneCreneauChoisi(
                eleveId: fiche.id,
                haut: AppSpacing.xs,
                style: AppPalette.of(context).inkStrong.applyTo(
                  Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
                ),
              ),
            ],
            // Ligne 9 : l'identite aussi dans le dossier. L'age est dans la
            // tete de la fiche, le pays sous le drapeau : ici la langue de
            // cours, en toutes lettres (un code inconnu est tu).
            if (nomLangueConnu(d.langue) case final String langue) ...<Widget>[
              Ecart.vXs,
              Text(
                t.ge.eleves.dossier.langueCours(langue: langue),
                key: cleLangue,
                style: AppPalette.of(context).inkMuted.applyTo(
                  Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
                ),
              ),
            ],
            // La relance, ecrite sur l'objet.
            if (d.relanceLe case final DateTime le
                when d.phase == PhaseEleve.accepteSansClasse) ...<Widget>[
              Ecart.vXs,
              Text(
                t.ge.eleves.relance.envoyesLe(date: dateInsecable(le)),
                key: cleRelance,
                style: AppPalette.of(context).inkMuted.applyTo(
                  Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
                ),
              ),
            ],
            // Le pays du fuseau de la famille, en toutes lettres avec son
            // drapeau, dans ce detail seulement, et seulement quand le fuseau
            // est confirme : un fuseau par defaut ne dit pas ou vit la famille.
            if (d.fuseau case final String fuseau
                when !d.fuseauAConfirmer) ...<Widget>[
              Ecart.vSm,
              PaysEnseignant.duFuseau(
                key: clePays,
                fuseau: fuseau,
                style: AppPalette.of(context).inkMuted.applyTo(
                  Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
                ),
              ),
            ],
            if (d.famille case final MarqueFamille f) ...<Widget>[
              Ecart.vLg,
              _Famille(
                marque: f,
                eleveId: fiche.id,
                matricule: fiche.tuteur?.matricule,
              ),
            ],
            if (phraseLien(d.lien) case final String lien) ...<Widget>[
              Ecart.vSm,
              Text(
                lien,
                key: cleLien,
                style: AppPalette.of(context).inkStrong.applyTo(
                  Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
                ),
              ),
            ],
            if (ref.watch(nomsAVerifierParIdProvider).value?[fiche.id]
                case final LigneNomAVerifier nom) ...<Widget>[
              Ecart.vLg,
              BlocNomAVerifier(
                ligne: nom,
                surFait: () {
                  ref
                    ..invalidate(ficheEleveDirectionProvider(fiche.id))
                    ..invalidate(dossierEleveProvider(fiche.id));
                },
              ),
            ],
            Ecart.vLg,
            _Manque(dossier: d, fiche: fiche),
            // Le dernier geste de la carte, jamais le premier.
            LienDepart(
              eleveId: fiche.id,
              prenom: fiche.prenom ?? '',
              depart: d.depart,
            ),
          ],
        ),
      ),
    );
  }
}

class _Pastilles extends StatelessWidget {
  const _Pastilles({required this.dossier});

  final DossierEleve dossier;

  @override
  Widget build(BuildContext context) {
    final k = t.ge.eleves.dossier.depart;
    final DepartEleve? depart = dossier.depart;
    final TextTheme textes = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: <Widget>[
            // Le meme mot que la liste (« A placer », « Demandes ») : la
            // situation, jamais la phase.
            StatusPill(
              key: TeteDossier.cleSituation,
              libelle: libelleSituation(
                situationOuPhase(dossier.situation, dossier.phase),
              ),
              ton: tonSituation(
                situationOuPhase(dossier.situation, dossier.phase),
              ),
            ),
            for (final SignalEleve s in dossier.signaux)
              if (libelleSignal(s) case final String l)
                StatusPill(
                  libelle: l,
                  ton: s == SignalEleve.paiementRetard
                      ? TonEtat.alerte
                      : TonEtat.avertissement,
                ),
          ],
        ),
        if (depart != null && depart.le.isNotEmpty) ...<Widget>[
          Ecart.vSm,
          Text(
            dossier.phase == PhaseEleve.parti
                ? k.parti(date: isolerSens(depart.le))
                : k.prevu(date: isolerSens(depart.le)),
            style: AppPalette.of(context).inkMuted
                .applyTo(textes.bodyMedium ?? const TextStyle()),
          ),
        ],
      ],
    );
  }
}

class _Famille extends ConsumerWidget {
  const _Famille({
    required this.marque,
    required this.eleveId,
    required this.matricule,
  });

  final MarqueFamille marque;
  final String eleveId;

  /// Le matricule du tuteur (affiche ailleurs ; la famille s'ouvre par son identifiant).
  final String? matricule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = t.ge.eleves.dossier.famille;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final AsyncValue<Famille?> arbre = ref.watch(
      familleDossierProvider(marque.id),
    );
    final Famille? famille = arbre.value;
    // Les autres eleves de la famille, nommes.
    final List<PersonneFamille> autres = <PersonneFamille>[
      if (famille != null)
        for (final PersonneFamille p in elevesDeFamille(famille))
          if (p.id != eleveId) p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Wrap(
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text(
              k.fait(nom: isolerSens(marque.nom)),
              style: palette.inkStrong.applyTo(
                textes.titleSmall ?? const TextStyle(),
              ),
            ),
            Text(
              k.membres(n: marque.membres),
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
            // La famille elle-meme, par son identifiant (directeur, 29/11/2026 : « quand je clique sur ouvrir la
            // famille, ça doit ouvrir la famille, pas la liste des autres familles »). L'ancienne adresse
            // (/admin/personnes?onglet=familles&element=<matricule>) est redirigee vers la liste par la refonte et
            // perdait la famille.
            LienFleche(
              libelle: k.ouvrir,
              onPress: () =>
                  context.push(RoutesGestionEleves.famillePour(marque.id)),
            ),
          ],
        ),
        if (famille != null) ...<Widget>[
          Ecart.vSm,
          if (autres.isEmpty)
            Text(
              k.aucunAutre,
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            )
          else
            Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(
                  k.fratrie,
                  style: palette.inkMuted.applyTo(
                    textes.bodyMedium ?? const TextStyle(),
                  ),
                ),
                for (final PersonneFamille e in autres)
                  LienFleche(
                    libelle: e.prenom.isEmpty
                        ? isolerSens(e.matricule ?? '')
                        : e.prenom,
                    libelleSemantique: k.ouvrirEleve(
                      prenom: e.prenom.isEmpty ? (e.matricule ?? '') : e.prenom,
                    ),
                    // H19-G (direction S2-12) : le frere ou la soeur
                    // s'empile ; le retour rend ce dossier.
                    onPress: () => unawaited(
                      context.push<void>(RoutesGestionEleves.elevePour(e.id)),
                    ),
                  ),
              ],
            ),
        ],
      ],
    );
  }
}

/// Ce qui manque, chaque manque avec son geste reel : la photo (la feuille de
/// la photo), la classe (le placement), la fiche d'inscription (« Relancer la
/// famille »), le numero WhatsApp (le composant WhatsApp unique). Une ligne
/// sans geste possible le dit, sans bouton factice.
class _Manque extends ConsumerWidget {
  const _Manque({required this.dossier, required this.fiche});

  final DossierEleve dossier;
  final FicheEleveDirection fiche;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = t.ge.eleves.dossier.manque;
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final CapacitesDirection caps =
        ref.watch(capacitesDirectionProvider).value ??
        CapacitesDirection.aucune;
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    final TextStyle muet = palette.inkMuted.applyTo(
      textes.bodySmall ?? const TextStyle(),
    );
    // Hors connexion, la ligne le dit, jamais « pas ouvert a votre compte » ;
    // mais seulement pour un compte qui a le droit du geste : sans ce droit, le
    // retour du reseau n'y changerait rien (FINITIONS2).
    Widget sansGeste({required bool aLeDroit}) => Text(
      horsLigne && aLeDroit
          ? t.ge.eleves.relanceFamille.sansReseau
          : t.ge.eleves.relanceFamille.sansGeste,
      key: TeteDossier.cleSansGeste,
      style: muet,
    );
    // Le numero WhatsApp du titulaire : une ligne seulement si le serveur
    // dit qu'il manque et ne le masque pas.
    final CibleWhatsapp? cible = fiche.tuteur == null
        ? null
        : (candidatureId: null, profilId: fiche.tuteur!.id);
    final FicheWhatsapp? whatsapp = cible == null
        ? null
        : ref.watch(whatsappDirectionProvider(cible)).value;
    final List<(String, String, Widget)> lignes = <(String, String, Widget)>[
      if (situationOuPhase(dossier.situation, dossier.phase) ==
          SituationEleve.aPlacer)
        (
          'classe',
          t.ge.eleves.volet.manqueClasse,
          caps.a(CapaciteDirection.classesPlacer) && !horsLigne
              ? LienFleche(
                  key: TeteDossier.cleGeste('classe'),
                  libelle: t.ge.eleves.volet.gestePlacer,
                  fleche: false,
                  alignerEnDebut: true,
                  onPress: () => unawaited(
                    context.push<void>(
                      RoutesGestionEleves.placerPour(fiche.id),
                    ),
                  ),
                )
              : sansGeste(aLeDroit: caps.a(CapaciteDirection.classesPlacer)),
        ),
      if (dossier.signaux.contains(SignalEleve.photoManquante))
        (
          'photo',
          k.photo,
          peutCorriger(ref)
              ? LienFleche(
                  key: TeteDossier.cleGeste('photo'),
                  libelle: t.ge.eleves.dossier.corrections.photo.ajouter,
                  fleche: false,
                  alignerEnDebut: true,
                  onPress: () =>
                      ouvrirChangerPhoto(context, ref, fiche.id, ajout: true),
                )
              : sansGeste(aLeDroit: caps.a(CapaciteDirection.comptesCorriger)),
        ),
      if (dossier.signaux.contains(SignalEleve.dossierIncomplet))
        (
          'dossier',
          k.dossier,
          RelancerFamille(
            key: TeteDossier.cleGeste('dossier'),
            eleveId: fiche.id,
          ),
        ),
      if (cible != null &&
          whatsapp != null &&
          !whatsapp.masque &&
          whatsapp.numero == null)
        (
          'whatsapp',
          k.whatsapp,
          LigneWhatsappDirection(
            key: TeteDossier.cleGeste('whatsapp'),
            cible: cible,
            retrait: false,
            eleveId: fiche.id,
          ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          k.titre,
          style: palette.inkStrong.applyTo(
            textes.titleSmall ?? const TextStyle(),
          ),
        ),
        Ecart.vXs,
        if (lignes.isEmpty)
          Text(
            k.rien,
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          )
        else
          for (final (String code, String phrase, Widget geste) in lignes)
            Padding(
              key: TeteDossier.cleManque(code),
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    phrase,
                    style: palette.inkStrong.applyTo(
                      textes.bodyMedium ?? const TextStyle(),
                    ),
                  ),
                  geste,
                ],
              ),
            ),
      ],
    );
  }
}
