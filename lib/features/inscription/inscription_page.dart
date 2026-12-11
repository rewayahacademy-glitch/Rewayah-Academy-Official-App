import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/accessibilite/texte_sans_coupure.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/import_inscriptions/accueil_inscrits.dart';
import '../../core/import_inscriptions/port_reclamation_preinscription.dart';
import '../../core/mesure/entonnoir.dart';
import '../../core/router/etat_routeur_sur.dart';
import '../../core/router/routes.dart';
import '../../core/session/deconnexion.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/page_etape.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../accueil_inscrits/accueil_inscrits_page.dart';
import 'brouillon_inscription.dart';
import 'brouillon_persistant.dart';
import 'etapes/usage_etape.dart';
import 'invitation_en_cours.dart';
import 'questionnaire/questionnaire_inscription.dart';

/// PE-A9 : la cle du squelette garde tant que la destination du parcours est
/// ailleurs que « Pour qui creez-vous ce compte ? ».
const Key cleAttenteDestination = Key('inscription-attente-destination');

/// `TUT-00c` : creer son profil, en pages courtes.
///
/// Atteignable seulement par la porte `inscription`, donc avec une session
/// valide et aucune ligne `profiles`. `/inscription` n'est plus qu'une entree :
/// au depart elle montre directement l'etape d'usage (le routeur y envoie la
/// porte `inscription`, sans qu'on le touche) ; un brouillon deja commence
/// renvoie a la premiere etape sans reponse.
class InscriptionPage extends ConsumerStatefulWidget {
  /// Cree l'entree du parcours d'inscription.
  const InscriptionPage({super.key});

  @override
  ConsumerState<InscriptionPage> createState() => _InscriptionPageState();
}

class _InscriptionPageState extends ConsumerState<InscriptionPage> {
  bool _parcoursOuvert = false;

  /// PE-A9 (20/11/2026) : la destination du parcours, calculee une seule
  /// fois, avant la premiere image du parcours. `null` : « Pour qui creez-vous
  /// ce compte ? » est vraiment la destination.
  String? _destination;
  bool _destinationConnue = false;

  @override
  void initState() {
    super.initState();
    // POSTULER-ICI (16/11/2026) : le lien de connexion ouvert dans un autre
    // navigateur n'a pas la memoire de l'appareil ; la marque du candidat
    // (`candidature=1`, l'invitation) revient dans l'adresse de retour. Lue
    // avant toute image (PE-A9), pour que la destination la connaisse.
    retenirInvitationDepuisAdresse(Uri.base);
    // Apres la premiere image : modifier un provider pendant la construction
    // est refuse.
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (!mounted) {
        return;
      }
      // IMM-ACCUEIL-FRONT : une famille deja inscrite par la direction est
      // reconnue avant toute question (une seule fois par compte ; le
      // serveur ne regarde l'import qu'apres la preuve de l'adresse). Sans
      // pre-inscription, le parcours habituel s'ouvre, inchange.
      if (!ref.read(portReclamationPreinscriptionProvider).disponible) {
        _ouvrirParcours();
        return;
      }
      ref.listenManual<EtatAccueilInscrits>(accueilInscritsProvider, (
        EtatAccueilInscrits? _,
        EtatAccueilInscrits etat,
      ) {
        if (_parcoursLibre(etat)) {
          _ouvrirParcours();
        }
      }, fireImmediately: true);
      unawaited(ref.read(accueilInscritsProvider.notifier).reclamerSiBesoin());
    });
  }

  /// Vrai quand rien ne retient plus le parcours habituel.
  static bool _parcoursLibre(EtatAccueilInscrits etat) =>
      etat is AccueilSansInscription || (etat is AccueilConnu && etat.vu);

  /// PE-A9 : ou mene le parcours, sans rien modifier. Une invitation en
  /// cours mene a son code ; une reponse deja donnee (brouillon, ou « Pour
  /// qui » du questionnaire) mene a la premiere etape sans reponse ; sinon,
  /// `null` : « Pour qui creez-vous ce compte ? ».
  String? _destinationCalculee() {
    if (_destinationConnue) return _destination;
    final BrouillonInscription brouillon = ref.read(
      brouillonInscriptionProvider,
    );
    final UsageInscription? usageQuestionnaire = ref
        .read(questionnaireInscriptionProvider)
        .usage;
    final BrouillonInscription effectif =
        usageQuestionnaire != null && brouillon.usage == null
        ? brouillon.copier(usage: usageQuestionnaire)
        : brouillon;
    final String manquante = effectif.premiereEtapeManquante;
    _destination =
        routeInvitationEnCours(brouillon) ??
        (manquante == Routes.inscriptionUsage ? null : manquante);
    _destinationConnue = true;
    return _destination;
  }

  /// PE-A9 : « Pour qui » ne se construit que s'il est la destination ;
  /// sinon le squelette reste jusqu'au depart (aucune image intermediaire).
  Widget _vueParcours() => _destinationCalculee() == null
      ? const UsageEtape()
      : const PageShell(child: Skeleton.liste(key: cleAttenteDestination));

  void _ouvrirParcours() {
    if (_parcoursOuvert || !mounted) {
      return;
    }
    _parcoursOuvert = true;
    // I1 (UX-013) : au retour du lien de connexion, une invitation
    // d'enseignant en cours reprend sur son code, pas sur « Pour qui ».
    final String? invitation = routeInvitationEnCours(
      ref.read(brouillonInscriptionProvider),
    );
    if (invitation != null) {
      context.go(invitation);
      return;
    }
    // Admission, lot B : « Pour qui » a sa reponse dans le questionnaire
    // pose avant le compte ; l'inscription la reprend.
    final UsageInscription? usageQuestionnaire = ref
        .read(questionnaireInscriptionProvider)
        .usage;
    if (usageQuestionnaire != null &&
        ref.read(brouillonInscriptionProvider).usage == null) {
      ref
          .read(brouillonInscriptionProvider.notifier)
          .choisirUsage(usageQuestionnaire);
    }
    final BrouillonInscription brouillon = ref.read(
      brouillonInscriptionProvider,
    );
    // Un titulaire dont le questionnaire n'est pas fini le reprend d'abord.
    // ONBOARDING-BOUCLE (14/11/2026) : sans reponses ici (le lien s'est ouvert
    // dans un autre navigateur que celui du questionnaire), le questionnaire
    // le dira quand elle y sera menee (bandeau).
    final bool reponsesAbsentes =
        brouillon.titulaire &&
        !brouillon.profilCree &&
        !ref.read(questionnaireInscriptionProvider).complet;
    if (reponsesAbsentes) {
      ref.read(reponsesResteesAilleursProvider.notifier).signaler();
    }
    // Demande du pilote (14/11/2026) : la personne connectee continue dans
    // l'inscription, elle n'est plus renvoyee au debut ; les reponses
    // manquantes lui sont demandees au recapitulatif, qui la mene alors aux
    // questions (bandeau ci-dessus).
    final String manquante = brouillon.premiereEtapeManquante;
    if (manquante != Routes.inscriptionUsage) {
      context.go(manquante);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Sans serveur de reclamation (tests, demonstration) : le parcours
    // habituel, sans attente.
    if (!ref.watch(portReclamationPreinscriptionProvider).disponible) {
      return _vueParcours();
    }
    final EtatAccueilInscrits etat = ref.watch(accueilInscritsProvider);
    if (_parcoursLibre(etat)) {
      return _vueParcours();
    }
    // La reprise n'a pas cree de profil (porte toujours `inscription`) : le
    // mot de la direction, puis les questions habituelles.
    if (etat is AccueilConnu && etat.pret) {
      return VueAccueilInscrits(
        reclamation: etat.reclamation,
        onContinuer: ref.read(accueilInscritsProvider.notifier).marquerVu,
      );
    }
    // Aucun titre tant qu'on ne sait pas : rien ne dit a une personne
    // inconnue qu'on la connait (§5.2).
    return PageShell(child: EtatReclamationVue(etat: etat));
  }
}

/// Renvoie a la premiere etape sans reponse quand une etape est ouverte trop
/// tot (lien direct, rechargement) : jamais d'etape sans ses prealables. Une
/// etape que l'usage retenu n'a pas (le telephone d'un tuteur) renvoie de meme.
void exigerEtapesPrecedentes(
  BuildContext context,
  BrouillonInscription brouillon,
  String route,
) {
  final String premiere = brouillon.premiereEtapeManquante;
  if (rangEtape(brouillon, premiere) < rangEtape(brouillon, route)) {
    // I1 (UX-017) : apres un rechargement au milieu de l'inscription d'un
    // enseignant invite, on reprend sur le code (relu et reverifie), pas sur
    // « Pour qui creez-vous ce compte ? ».
    final String manquante = premiere == Routes.inscriptionUsage
        ? routeInvitationEnCours(brouillon) ?? premiere
        : premiere;
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      if (context.mounted) {
        context.go(manquante);
      }
    });
  }
}

/// I1 (UX-013, UX-017) : l'ecran du code quand une invitation d'enseignant
/// est en cours sur cet appareil et que le profil n'est pas encore cree ;
/// `null` sinon (le parcours habituel). Un brouillon d'une autre sorte
/// (famille, adulte, comptable) n'est jamais detourne.
String? routeInvitationEnCours(BrouillonInscription brouillon) {
  if (brouillon.profilCree) return null;
  final UsageInscription? usage = brouillon.usage;
  if (usage != null && usage != UsageInscription.enseignant) return null;
  return lireInvitationEnCours()?.route;
}

/// Va a l'etape suivante, ou revient au recapitulatif apres « Modifier ».
void avancerDepuis(
  BuildContext context,
  BrouillonInscription brouillon,
  String route,
) {
  final bool modifier =
      adresseRouteurSur(context)?.queryParameters
          .containsKey(parametreModifier) ??
      false;
  final List<String> etapes = etapesPour(brouillon);
  final int rang = rangEtape(brouillon, route);
  context.go(
    modifier || rang == 0 || rang >= etapes.length
        ? Routes.inscriptionRecapitulatif
        : etapes[rang],
  );
}

/// Revient a l'etape precedente (ou au recapitulatif apres « Modifier ») ;
/// `null` quand il n'y en a pas.
VoidCallback? reculerDepuis(
  BuildContext context,
  BrouillonInscription brouillon,
  String route,
) {
  final bool modifier =
      adresseRouteurSur(context)?.queryParameters
          .containsKey(parametreModifier) ??
      false;
  final int rang = rangEtape(brouillon, route);
  if (!modifier && rang < 2) {
    return null;
  }
  return () => context.go(
    modifier
        ? Routes.inscriptionRecapitulatif
        : etapesPour(brouillon)[rang - 2],
  );
}

/// La coquille commune des quatre etapes, posee sur le gabarit partage
/// [PageEtape] (demandes B-3 et A-2) : rangee d'etape (disque retour de 48,
/// progression, « n sur N » calcule depuis [etapesPour]) sans actions
/// de coquille ; en bas, CTA en pilule, une ligne d'erreur au besoin, et la
/// deconnexion toujours possible.
class CoquilleEtape extends ConsumerWidget {
  /// Cree la coquille d'une etape.
  const CoquilleEtape({
    required this.route,
    required this.question,
    required this.enfant,
    required this.onAction,
    super.key,
    this.libelleAction,
    this.explication,
    this.onRetour,
    this.enCours = false,
    this.souscription,
    this.complement,
    this.choix = false,
    this.espace,
  });

  /// PE-A3 : le nom de l'espace, en haut de l'ecran (« Candidature
  /// d'enseignant », « Inscription d'un eleve »). `null` : deduit de l'usage
  /// du brouillon, sauf sur l'etape d'usage (les deux portes n'ont pas
  /// d'espace).
  final String? espace;

  /// La cle du nom de l'espace.
  static const Key espaceKey = Key('inscription-espace');

  /// Vrai quand l'etape est un choix entre des cartes (usage, genre) : la
  /// colonne large de [PageEtape.colonneLarge], ou les cartes passent en
  /// bento sur grand ecran.
  final bool choix;

  /// La route de l'etape (sert au rang).
  final String route;

  /// La question, en une phrase.
  final String question;

  /// L'explication, quand la question en a besoin.
  final String? explication;

  /// Le corps de l'etape.
  final Widget enfant;

  /// Le libelle du CTA. `null` : l'etape n'a **aucun** bouton plein (un
  /// bouton qui ne peut pas aboutir n'est pas rendu, il n'est pas grise ; la
  /// phrase et les liens de l'etape disent quoi faire).
  final String? libelleAction;

  /// Le CTA ; `null` tant qu'on ne peut pas avancer.
  final VoidCallback? onAction;

  /// Le retour a l'etape precedente ; `null` quand il n'y en a pas (premiere
  /// etape, profil deja cree, envoi en cours). [PageEtape] ne montre alors
  /// aucun disque (demande A-5.1) : la sortie du parcours reste le lien
  /// « Se deconnecter », jamais un retour vers une etape qui recreerait un
  /// profil.
  final VoidCallback? onRetour;

  /// Vrai pendant un envoi.
  final bool enCours;

  /// Une ligne sous le CTA (erreur, precision).
  final Widget? souscription;

  /// Un lien discret sous le CTA (par exemple « J'ai un code d'invitation »).
  final Widget? complement;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    // INSCRIPTION-MESURE : cet ecran de l'inscription est vu (son nom seul ;
    // le port ne note qu'une fois par ecran et ignore ce qu'il ne connait pas).
    ref
        .read(portEntonnoirProvider)
        .noter(EtapesEntonnoir.inscription(route.split('/').last));
    // I1 : une deconnexion efface aussi l'invitation en cours sur l'appareil.
    void deconnecter() => unawaited(
      seDeconnecter(context, ref).then((bool sortie) {
        if (sortie) {
          oublierInvitationEnCours();
          // Defaut 1.8 : le brouillon garde sur l'appareil part aussi.
          oublierBrouillonInscription();
        }
      }),
    );

    final BrouillonInscription brouillon = ref.watch(
      brouillonInscriptionProvider,
    );
    final String? nomEspace =
        espace ??
        (route == Routes.inscriptionUsage
            ? null
            : switch (brouillon.usage) {
                UsageInscription.enseignant =>
                  t.inscription.porte.espaceEnseignant,
                UsageInscription.moi ||
                UsageInscription.famille => t.inscription.porte.espaceEleve,
                _ => null,
              });
    return PageEtape(
      // L'etape d'usage d'un titulaire n'est plus dans sa liste (il a
      // repondu dans le questionnaire) : elle reste la premiere.
      numero: rangEtape(brouillon, route).clamp(1, 99),
      total: etapesPour(brouillon).length,
      onRetour: onRetour,
      colonneLarge: choix,
      action: Column(
        crossAxisAlignment: AppGabarit.de(context) == Gabarit.mobile
            ? CrossAxisAlignment.stretch
            : CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (souscription != null) ...<Widget>[souscription!, Ecart.vMd],
          if (libelleAction case final String libelle)
            ActionPrincipale(
              libelle: libelle,
              onPress: enCours ? null : onAction,
              enCours: enCours,
              pilule: true,
              fleche: true,
            ),
          if (complement != null) ...<Widget>[Ecart.vSm, complement!],
          Ecart.vXs,
          Center(
            child: ActionPrincipale(
              key: const Key('inscription-deconnexion'),
              libelle: t.inscription.seDeconnecter,
              niveau: NiveauAction.tertiaire,
              pleineLargeur: false,
              onPress: deconnecter,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (nomEspace != null) ...<Widget>[NomEspace(nomEspace), Ecart.vXs],
          // COUPE-MOTS-4 : « souhaitez-vous » reduit son echelle plutot que
          // de se couper en Interface guidee a 320 px texte x2.
          TexteSansCoupure(
            question,
            style: textes.headlineSmall ?? const TextStyle(),
          ),
          if (explication != null) ...<Widget>[
            Ecart.vSm,
            TexteSansCoupure(
              explication!,
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            ),
          ],
          Ecart.vXl,
          enfant,
        ],
      ),
    );
  }
}

/// PE-A3 : le nom de l'espace, en haut de chaque ecran du parcours
/// (« Candidature d'enseignant », « Inscription d'un eleve ») : le meme
/// composant pour les etapes et l'ecran du code.
class NomEspace extends StatelessWidget {
  /// Cree le nom.
  const NomEspace(this.nom, {super.key});

  /// Le nom de l'espace.
  final String nom;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    // Le nom reduit son echelle plutot que de se couper (320 px, texte x2).
    child: TexteSansCoupure(
      nom,
      key: CoquilleEtape.espaceKey,
      style: AppPalette.of(context).inkMuted
          .applyTo(Theme.of(context).textTheme.labelLarge ?? const TextStyle()),
    ),
  );
}

/// Une ligne d'erreur, dite en une phrase et annoncee.
class ErreurEtape extends StatelessWidget {
  /// Cree la ligne.
  const ErreurEtape({required this.message, super.key});

  /// Le message.
  final String message;

  @override
  Widget build(BuildContext context) {
    final AppPalette palette = AppPalette.of(context);
    return Semantics(
      liveRegion: true,
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: palette.inkAlert.applyTo(
          Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
        ),
      ),
    );
  }
}
