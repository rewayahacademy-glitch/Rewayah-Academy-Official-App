import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/domain/enums.dart';
import '../../core/dossier/contenu_piece.dart';
import '../../core/dossier/phrase_echec_depot.dart';
import '../../core/dossier/selecteur_fichier.dart';
import '../../core/dossier/service_dossier.dart';
import '../../core/fichiers/formats_admis.dart';
import '../../core/fichiers/phrase_refus_fichier.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes.dart';
import '../../core/session/deconnexion.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/choice_card_group.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/status_pill.dart';

/// Le depot de la piece d'identite.
///
/// Le genre transmis avec la piece n'est pas une donnee d'etat civil : c'est ce
/// qui decide **quel membre du personnel pourra la regarder** (audit 1.3). Il
/// vient du profil renseigne a l'inscription, pas d'une saisie de plus.
///
/// Lot E7 (DECISION-ENTREE-2026-10-17, qui remplace ici BOUTONS-GRISES-1) :
/// un retour vers le portail d'attente et « Se deconnecter » ; chaque type de
/// piece est explique et se choisit dans une selection simple, jamais saisi ;
/// « Choisir la photo » parait une fois le type choisi et « Envoyer ma
/// piece », toujours visible, n'agit qu'une fois la photo choisie. Une phrase dit d'avance ce qui reste
/// a faire : aucun reproche apres coup.
class DepotPiecePage extends ConsumerStatefulWidget {
  /// Cree l'ecran de depot.
  const DepotPiecePage({super.key});

  /// La cle de la phrase des formats admis.
  static const Key cleFormats = ValueKey<String>('piece-formats');

  /// PE-B10 : la cle du bandeau « envoi en cours ».
  static const Key cleEnCours = ValueKey<String>('piece-en-cours');

  /// PE-B10 : la cle du bandeau d'echec.
  static const Key cleEchec = ValueKey<String>('piece-echec');

  @override
  ConsumerState<DepotPiecePage> createState() => _DepotPiecePageState();
}

class _DepotPiecePageState extends ConsumerState<DepotPiecePage> {
  TypePiece? _type;
  PieceAEnvoyer? _piece;
  bool _envoi = false;
  String? _erreur;

  Future<void> _choisir(TypePiece type) async {
    setState(() => _erreur = null);
    final PieceAEnvoyer? choisie;
    try {
      choisie = await ref.read(selecteurFichierProvider).choisirPiece(type);
    } on FichierRefuse catch (refus) {
      // COMPLEMENT-ET-FORMATS (directeur, 14/11/2026) : prevenir au depot
      // plutot que refuser des jours apres. Un format que la direction ne sait
      // pas afficher est refuse ici, avec la phrase qui dit quoi faire.
      if (mounted) {
        setState(() {
          _erreur = phraseRefusFichier(refus);
          _piece = null;
        });
      }
      return;
    }
    if (!mounted || choisie == null) {
      return;
    }

    // La borne est verifiee ici plutot qu'apres l'envoi : refuser une photo de
    // vingt mega-octets au bout de trois minutes de televersement sur un
    // reseau guineen serait une facon de perdre la famille.
    if (choisie.octets.lengthInBytes > ServiceDossier.tailleMaximaleOctets) {
      setState(
        () => _erreur = t.kyc.tropVolumineux(
          taille: (ServiceDossier.tailleMaximaleOctets / (1024 * 1024))
              .round()
              .toString(),
        ),
      );
      return;
    }
    // FN-101 : un fichier dont le contenu ne correspond pas a son type (un
    // texte renomme en `.pdf`) est refuse avant l'envoi, avec la raison.
    if (!contenuPieceConforme(choisie.extension, choisie.octets)) {
      setState(() => _erreur = t.kyc.contenuNonConforme);
      return;
    }
    setState(() => _piece = choisie);
  }

  Future<void> _envoyer(PieceAEnvoyer piece) async {
    setState(() {
      _envoi = true;
      _erreur = null;
    });
    try {
      // PE-B10 : l'adaptateur reessaie seul une panne passagere, etape par
      // etape ; ce qui arrive ici est la cause du dernier essai.
      await ref.read(serviceDossierProvider).deposerPiece(piece);
      ref.invalidate(etatDossierProvider);
      // Reussi : le portail dit « Piece recue » a la ligne de la piece ; on y
      // revient tout de suite (un second appui enverrait la meme piece).
      // H19-G (enseignant S2-1) : a la place de la page du depot dans
      // l'historique ; le retour du navigateur ne rouvre pas la piece envoyee.
      if (mounted) {
        sansEntreeNouvelle(
          context,
          () => GoRouter.of(context).go(Routes.attente),
        );
      }
    } on Object catch (erreur) {
      if (mounted) {
        // La photo reste choisie : « Envoyer ma piece » la renvoie sans
        // rouvrir le selecteur.
        setState(
          () => _erreur = phraseEchecDepot(erreur, sorte: SorteFichier.piece),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _envoi = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final TypePiece? type = _type;
    final PieceAEnvoyer? piece = _piece;

    // Ce qui reste a faire, dit d'avance et sans encre d'alerte : le bouton
    // qui attend ne reproche rien quand on l'atteint.
    // SALLE-1-TOUT-ICI : une fois la piece choisie, le lien « Choisir la
    // photo » dit lui-meme ce qui reste ; la phrase ne le repete plus (elle
    // poussait l'action hors du premier ecran a 390 x 844).
    final String? aFaire = type == null ? t.kyc.manqueType : null;

    return PageShell(
      titre: t.kyc.titre,
      // Le depot s'ouvre depuis le portail d'attente : on y revient sans
      // rien perdre du dossier.
      onRetour: _envoi
          ? null
          : () => retourBureau(context, repli: Routes.attente),
      // SALLE-1-TOUT-ICI (arbitrage du garde-cap du 07/11, option c) : la
      // piece ne conclut pas une lecture ; « Envoyer ma piece » se voit donc
      // sans defiler a 390 x 844. Le choix de la piece, puis les gestes, puis
      // les explications (conservation, confidentialite) SOUS l'action. Seul
      // « Se deconnecter » reste dans la zone d'action, en fin de page.
      actions: Center(
        child: ActionPrincipale(
          key: const Key('piece-deconnexion'),
          libelle: t.attente.seDeconnecter,
          niveau: NiveauAction.tertiaire,
          pleineLargeur: false,
          onPress: () => unawaited(seDeconnecter(context, ref)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TexteSansCoupure(t.kyc.typeQuestion, style: textes.titleMedium),
          Ecart.vMd,
          // Les cartes de choix posees a meme la page, jamais dans une autre
          // carte (audit d'entree E14).
          ChoiceCardGroup(
            options: <OptionChoix>[
              OptionChoix(
                valeur: TypePiece.carteIdentite.valeurSql,
                libelle: t.kyc.carteIdentite,
                explication: t.kyc.explicationCarteIdentite,
              ),
              OptionChoix(
                valeur: TypePiece.passeport.valeurSql,
                libelle: t.kyc.passeport,
                explication: t.kyc.explicationPasseport,
              ),
              OptionChoix(
                valeur: TypePiece.titreSejour.valeurSql,
                libelle: t.kyc.titreSejour,
                explication: t.kyc.explicationTitreSejour,
              ),
              // `other` existe en base : « Autre » est un type choisi comme
              // les trois autres, jamais un champ libre (FORM-L11).
              OptionChoix(
                valeur: TypePiece.autre.valeurSql,
                libelle: t.kyc.autrePiece,
                explication: t.kyc.explicationAutre,
                exemple: t.kyc.exempleAutre,
              ),
            ],
            autoriserSaisieLibre: false,
            onChange: (ReponseChoix reponse) => setState(() {
              final String? valeur = reponse.valeurs.isEmpty
                  ? null
                  : reponse.valeurs.first;
              _type = TypePiece.depuisSql(valeur);
              _piece = null;
              _erreur = null;
            }),
          ),
          Ecart.vLg,
          // PE-B10 : trois etats visibles, jamais par la couleur seule
          // (`BandeauAttention` : icone, titre, phrase, annonce aux lecteurs
          // d'ecran). Echoue : la cause vraie et le geste utile.
          if (_erreur != null) ...<Widget>[
            BandeauAttention(
              key: DepotPiecePage.cleEchec,
              titre: t.kyc.echecTitre,
              message: _erreur!,
              ton: TonEtat.alerte,
            ),
            Ecart.vMd,
          ] else if (aFaire != null) ...<Widget>[
            Text(
              aFaire,
              textAlign: TextAlign.center,
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
            Ecart.vMd,
          ],
          // Choisir un fichier est une action secondaire : une ligne de lien,
          // jamais un bouton plein (K-56, PHOTO-LIEN-1). Sans type, le
          // selecteur ne saurait pas quelle piece il recoit : le lien n'est
          // pas rendu et la phrase au-dessus dit de choisir la piece d'abord.
          if (type != null) ...<Widget>[
            LienFleche(
              libelle: piece == null
                  ? t.kyc.choisirFichier
                  : t.kyc.fichierChoisi,
              onPress: () => unawaited(_choisir(type)),
            ),
            // COMPLEMENT-ET-FORMATS : les formats admis, dits avant le choix
            // (ecarts serres : « Envoyer ma piece » reste au premier ecran a
            // 390 x 844, SALLE-1-TOUT-ICI).
            TexteSansCoupure(
              t.fichiers.formatsPiece(
                taille: '${SorteFichier.piece.tailleMaxMo}',
              ),
              key: DepotPiecePage.cleFormats,
              textAlign: TextAlign.center,
              style: palette.inkMuted.applyTo(
                textes.bodySmall ?? const TextStyle(),
              ),
            ),
            Ecart.vSm,
          ],
          // DECISION-ENTREE-2026-10-17 : inactif tant qu'aucune photo n'est
          // choisie, comme dans les autres apps.
          // En cours : la phrase dit de garder la page ouverte, et que les
          // nouveaux essais se font seuls.
          if (_envoi) ...<Widget>[
            BandeauAttention(
              key: DepotPiecePage.cleEnCours,
              titre: t.kyc.enCoursTitre,
              message: t.kyc.enCours,
              ton: TonEtat.accent,
            ),
            Ecart.vMd,
          ],
          ActionPrincipale(
            libelle: t.kyc.envoyer,
            enCours: _envoi,
            onPress: piece == null ? null : () => unawaited(_envoyer(piece)),
          ),
          Ecart.vXl,
          // Les explications, sous l'action (KYC-PHOTO-1 : jamais publique,
          // la direction seule).
          // NOM-PROPRE (INCIDENT-CANDIDATS, 14/11/2026) : la piece porte le
          // nom du compte ; sous l'action, comme les autres explications,
          // pour que « Envoyer ma piece » reste sur le premier ecran.
          TexteSansCoupure(
            t.kyc.memeNom,
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
          Ecart.vSm,
          TexteSansCoupure(
            t.kyc.intro,
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
          Ecart.vSm,
          TexteSansCoupure(
            t.kyc.confidentialite,
            style: palette.inkMuted.applyTo(
              textes.bodyMedium ?? const TextStyle(),
            ),
          ),
        ],
      ),
    );
  }
}
