// Le volet d'apercu d'un eleve. Comprendre un eleve en 5 s : sa photo (en grand
// au toucher), sa ligne d'identite, sa situation, la phrase d'etat du serveur,
// sa famille et qui la suit, l'heure chez elle, et ce qui manque avec son
// geste.
//
// Regarder n'ecrit jamais : ouvrir le volet ne change rien. Chaque geste est un
// bouton qui porte son verbe, et le fait lui-meme : la photo, le placement et
// la relance s'ouvrent depuis le volet, sans passer par le dossier.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../core/gestion_eleves/modeles_personnes.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/photos/photo_personne.dart';
import '../../core/reseau/service_reseau.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/tc_horloge/creneau_chez_moi.dart' show fuseauVuProvider;
import '../../core/tc_horloge/fuseaux_interlocuteurs.dart' show FuseauVu;
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/avatar_tile.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_candidature/dossier_trois_etages.dart' show ouvrirPhotoEnGrand;
import '../admin_demandes_creneaux/ligne_creneau_choisi.dart';
import '../admin_personnes/dossier/corrections_eleve_dossier.dart'
    show RelancerFamille, ouvrirChangerPhoto;
import '../admin_personnes/dossier/ecrire_email_dossier.dart'
    show LienEcrireEmail;
import '../admin_personnes/dossier/menu_corrections_dossier.dart'
    show peutCorriger;
import '../admin_personnes/dossier/section_placement_dossier.dart'
    show ouvrirPlacementEleve;
import '../foyer/photo_eleve.dart';
import '../suivi_foyer/filtres_historique.dart' show heureMinute;
import 'libelles_eleves.dart';

/// Ouvre le volet d'apercu de [eleve] : a droite sur ordinateur, du bas au
/// telephone (`AppBottomSheet`, seul point d'entree d'une surface modale).
/// Rend vrai si la personne a quitte le volet vers une autre page (le
/// dossier, la famille, un geste du dossier).
Future<bool> ouvrirVoletEleve(
  BuildContext context,
  LigneEleve eleve, {
  ValueChanged<Route<Object?>>? surOuverture,
}) async =>
    await AppBottomSheet.ouvrir<bool>(
      context,
      titre: nomComplet(eleve.prenom, eleve.nom),
      libelleFermer: t.ge.eleves.volet.fermer,
      panneauLateral: true,
      constructeur: (BuildContext c) {
        // La page garde la route du volet pour le fermer quand l'adresse perd
        // `?volet=` (retour arriere du navigateur).
        if (surOuverture != null) {
          if (ModalRoute.of(c) case final Route<Object?> r) surOuverture(r);
        }
        return VoletEleve(eleve: eleve);
      },
      actions: (BuildContext c) => ActionPrincipale(
        key: VoletEleve.cleOuvrirDossier,
        libelle: t.ge.eleves.volet.ouvrirDossier,
        pleineLargeur: true,
        onPress: () {
          final GoRouter routeur = GoRouter.of(c);
          Navigator.of(c).pop(true);
          unawaited(routeur.push(RoutesGestionEleves.elevePour(eleve.id)));
        },
      ),
    ) ==
    true;

/// Le contenu du volet.
class VoletEleve extends ConsumerWidget {
  /// Cree le volet.
  const VoletEleve({required this.eleve, super.key, this.maintenant});

  /// La ligne lue dans la liste (aucune lecture de plus a l'ouverture).
  final LigneEleve eleve;

  /// L'instant de reference (tests).
  final DateTime? maintenant;

  /// La cle du volet.
  static const Key cle = ValueKey<String>('volet-eleve');

  /// La cle du bouton « Ouvrir le dossier ».
  static const Key cleOuvrirDossier = ValueKey<String>('volet-eleve-dossier');

  /// La cle de la photo (au toucher, en grand).
  static const Key clePhoto = ValueKey<String>('volet-eleve-photo');

  /// La cle de « Horaires envoyes le ... ».
  static const Key cleRelance = ValueKey<String>('volet-eleve-relance');

  /// La cle de la phrase d'etat.
  static const Key clePhrase = ValueKey<String>('volet-eleve-phrase');

  /// La cle de la liste de ce qui manque.
  static const Key cleManque = ValueKey<String>('volet-eleve-manque');

  /// La cle d'un manque.
  static Key cleManqueDe(String code) =>
      ValueKey<String>('volet-eleve-manque-$code');

  /// La cle du geste d'un manque.
  static Key cleGeste(String code) =>
      ValueKey<String>('volet-eleve-geste-$code');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme texte = Theme.of(context).textTheme;
    final k = t.ge.eleves.volet;
    final String nom = nomComplet(eleve.prenom, eleve.nom);
    final String? url = ref.watch(photoPersonneProvider(eleve.id)).value;
    final SituationEleve situation = situationDe(eleve);
    final String identite = ligneIdentite(eleve, maintenant: maintenant);
    final List<_Manque> manques = _manques(context, ref, url);
    final MarqueFamille? famille = eleve.famille;
    final Widget photo = PhotoEleve(
      prenom: eleve.prenom,
      cleAvatar: null,
      personneId: eleve.id,
      diametre: AppAvatar.grand,
    );
    return Column(
      key: cle,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            // Sans photo, l'avatar n'est pas un bouton (rien a agrandir).
            if (url == null)
              KeyedSubtree(key: clePhoto, child: photo)
            else
              Pressable(
                key: clePhoto,
                onPress: () => unawaited(
                  ouvrirPhotoEnGrand(context, ref, url: url, nom: nom),
                ),
                libelleSemantique: k.photoEnGrand(deNom: deDevant(nom)),
                child: photo,
              ),
            Ecart.hMd,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (identite.isNotEmpty)
                    Text(identite, style: texte.bodyMedium),
                  Ecart.vXs,
                  StatusPill(
                    libelle: libelleSituation(situation),
                    ton: tonSituation(situation),
                  ),
                ],
              ),
            ),
          ],
        ),
        // La phrase d'etat du serveur, la meme que la ligne, le dossier et la
        // famille ; tue quand elle ne redirait que la pastille.
        if (phraseSousPastille(
              eleve.etat,
              phase: eleve.phase,
              classe: eleve.classe?.libelle,
            )
            case final String phrase) ...<Widget>[
          Ecart.vMd,
          Text(phrase, key: clePhrase, style: texte.bodyLarge),
        ],
        if (choixAMontrer(eleve.choixCours, eleve.phase)
            case final String choix) ...<Widget>[
          Ecart.vXs,
          Text(choix, style: texte.bodyMedium),
          LigneCreneauChoisi(
            eleveId: eleve.id,
            haut: AppSpacing.xs,
            style: texte.bodyMedium,
          ),
        ],
        if (eleve.demandeLe case final DateTime d) ...<Widget>[
          Ecart.vXs,
          Text(k.demandeLe(date: dateInsecable(d)), style: texte.bodyMedium),
        ],
        // La relance ecrite sur l'objet.
        if (eleve.relanceLe case final DateTime d
            when situationDe(eleve) == SituationEleve.aPlacer) ...<Widget>[
          Ecart.vXs,
          Text(
            t.ge.eleves.relance.envoyesLe(date: dateInsecable(d)),
            key: cleRelance,
            style: texte.bodyMedium,
          ),
        ],
        if (eleve.signaux.isNotEmpty) ...<Widget>[
          Ecart.vSm,
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              for (final SignalEleve s in eleve.signaux)
                StatusPill(libelle: libelleSignal(s), ton: tonSignal(s)),
            ],
          ),
        ],
        Ecart.vLg,
        Text(k.famille, style: texte.titleSmall),
        Ecart.vSm,
        if (famille == null)
          Text(t.ge.eleves.sansFamille, style: texte.bodyMedium)
        else
          MarqueFamilleChip(
            marque: famille,
            onOuvrir: () {
              final GoRouter routeur = GoRouter.of(context);
              Navigator.of(context).pop(true);
              unawaited(
                routeur.push(RoutesGestionEleves.famillePour(famille.id)),
              );
            },
          ),
        Ecart.vXs,
        Text(
          eleve.responsable == null
              ? k.personneNeSuit
              : k.suiviPar(nom: eleve.responsable!),
          style: texte.bodyMedium,
        ),
        if (!eleve.fuseauAConfirmer && eleve.fuseau != null)
          _HeureChezFamille(fuseau: eleve.fuseau!),
        Ecart.vLg,
        Text(k.manque, style: texte.titleSmall),
        Ecart.vSm,
        if (manques.isEmpty)
          Text(k.rienNeManque, style: texte.bodyMedium)
        else
          Column(
            key: cleManque,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final _Manque m in manques) ...<Widget>[
                Text(
                  m.phrase,
                  key: cleManqueDe(m.code),
                  style: texte.bodyMedium,
                ),
                m.geste,
                Ecart.vSm,
              ],
            ],
          ),
      ],
    );
  }

  /// Ce qui manque, chaque manque avec son geste reel (ligne 17 ;
  /// MANQUES-GESTES, 14/12/2026 : aucun bouton n'ouvre plus le dossier a la
  /// place de son geste). La photo ouvre la feuille de la photo, la classe
  /// ouvre le placement, la fiche d'inscription relance la famille. Une
  /// ligne sans geste possible le dit, sans bouton factice.
  List<_Manque> _manques(BuildContext context, WidgetRef ref, String? url) {
    final k = t.ge.eleves.volet;
    final CapacitesDirection caps =
        ref.watch(capacitesDirectionProvider).value ??
        CapacitesDirection.aucune;
    final bool horsLigne = ref.watch(horsLigneProvider).value ?? false;
    // Hors connexion, la ligne le dit, jamais « pas ouvert a votre compte » ;
    // mais seulement pour un compte qui a le droit du geste : sans ce droit, le
    // retour du reseau n'y changerait rien (FINITIONS2).
    Widget sansGeste(String code, {required bool aLeDroit}) => Text(
      horsLigne && aLeDroit
          ? t.ge.eleves.relanceFamille.sansReseau
          : t.ge.eleves.relanceFamille.sansGeste,
      key: ValueKey<String>('volet-eleve-sans-geste-$code'),
      style: Theme.of(context).textTheme.bodySmall,
    );
    LienFleche geste(String code, String libelle, VoidCallback onPress) =>
        LienFleche(
          key: cleGeste(code),
          libelle: libelle,
          fleche: false,
          alignerEnDebut: true,
          onPress: onPress,
        );
    final SituationEleve s = situationDe(eleve);
    final String nomFamille = eleve.famille?.nom ?? eleve.nom;
    // « Ajouter » tant qu'il n'y a aucune photo, « Changer » sinon.
    final bool aPhoto = url != null || eleve.photo;
    return <_Manque>[
      if (s == SituationEleve.aPlacer)
        _Manque(
          'classe',
          k.manqueClasse,
          caps.a(CapaciteDirection.classesPlacer) && !horsLigne
              ? geste(
                  'classe',
                  k.gestePlacer,
                  () => unawaited(
                    ouvrirPlacementEleve(context, eleveId: eleve.id),
                  ),
                )
              : sansGeste(
                  'classe',
                  aLeDroit: caps.a(CapaciteDirection.classesPlacer),
                ),
        ),
      if (eleve.signaux.contains(SignalEleve.photoManquante) || !eleve.photo)
        _Manque(
          'photo',
          k.manquePhoto,
          peutCorriger(ref)
              ? geste(
                  'photo',
                  aPhoto
                      ? t.ge.eleves.dossier.corrections.photo.changer
                      : k.gestePhoto,
                  () => unawaited(
                    ouvrirChangerPhoto(context, ref, eleve.id, ajout: !aPhoto),
                  ),
                )
              : sansGeste(
                  'photo',
                  aLeDroit: caps.a(CapaciteDirection.comptesCorriger),
                ),
        ),
      if (eleve.signaux.contains(SignalEleve.dossierIncomplet))
        _Manque(
          'dossier',
          k.manqueDossier,
          RelancerFamille(key: cleGeste('dossier'), eleveId: eleve.id),
        ),
      if (eleve.fuseauAConfirmer)
        _Manque(
          'fuseau',
          k.manqueFuseau,
          LienEcrireEmail(foyerId: eleve.famille?.id, nomFamille: nomFamille),
        ),
    ];
  }
}

class _Manque {
  const _Manque(this.code, this.phrase, this.geste);

  final String code;
  final String phrase;
  final Widget geste;
}

/// L'heure chez la famille (ligne 12 : Paris n'est plus la reference
/// affichee). Le decalage vient du serveur (`fuseau_vue`) : sans lui, rien.
class _HeureChezFamille extends ConsumerWidget {
  const _HeureChezFamille({required this.fuseau});

  final String fuseau;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FuseauVu? vu = ref.watch(fuseauVuProvider(fuseau)).value;
    final String? pays = paysEnLettres(fuseau);
    if (vu == null) return const SizedBox.shrink();
    final DateTime ici = DateTime.now().toUtc().add(vu.decalage);
    final String heure = heureMinute(ici);
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.xs),
      child: Text(
        pays == null
            ? t.ge.eleves.volet.heure(heure: heure)
            : t.ge.eleves.volet.heurePays(heure: heure, pays: pays),
        key: const ValueKey<String>('volet-eleve-heure'),
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }
}
