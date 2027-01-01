import 'dart:async';

// L'acces, l'essai et l'impaye vus par chaque role.
//
// Trois lectures, trois copies :
// - l'enfant lit l'etat d'acces seul (`AccesBeneficiaire`, port de l'acces du
// foyer) : seances ouvertes ou non, essais. **Jamais une cause ni un montant**
// : ce port n'en porte pas (lecon 15), la copie est neutre (« Accès à cette
// classe temporairement indisponible ») ;
// - le tuteur et l'eleve adulte autonome lisent la finance du profil
// (`FinancesProfil`) : « Accès à régulariser », le manque exact
// (`FinancesProfil.manque`, mis en mots par `formaterMontant`) et le mois du
// debit attendu, la fin de conservation de la place ;
// - « Essai : n/2 » vient des compteurs rendus par le port de l'acces.
//
// Aucun etat serveur nouveau : « a regulariser » se lit dans
// `EtatFinancier.aRegulariser`, jamais dans `EtatAccesAffiche`. Aucun calcul
// d'argent (FI6) : le manque arrive arrete. Rejoindre depend de la periode
// financee, jamais du solde : aucune de ces lectures ne touche au solde.
//
// En production les ports sont neutres (`CapaciteIndisponible`) : ces lectures
// echouent et les ecrans gardent leur affichage d'avant, rien n'est invente.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show FutureProviderFamily, ProviderFamily;
import 'package:go_router/go_router.dart';

import '../../core/capacites/capacite_indisponible.dart';
import '../../core/capacites/port_acces_foyer.dart';
import '../../core/capacites/port_recharge_foyer.dart' show PaiementAVerifier;
import '../../core/communications/modeles_communication.dart' show TypeObjetLie;
import '../../core/finance/explication_recharge.dart' show phraseAVerifier;
import '../../core/finance/finances_profil.dart';
import '../../core/finance/format_montant.dart';
import '../../core/finance/montant.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/magasin/version_magasin.dart';
import '../../core/router/chemin_retour.dart';
import '../../core/router/routes.dart';
import '../../core/session/session_controleur.dart';
import '../../core/session/session_state.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/bandeau_attention.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/pastille_financiere.dart';
import '../../core/widgets/status_pill.dart';
import '../com_messages/entree_messages_contexte.dart';
import '../compte/donnees_compte.dart' show accesFoyerProvider, dateLongue;
import '../foyer/bandeau_a_verifier.dart' show paiementAVerifierDe;
import '../foyer/finances_foyer.dart' show financesFoyerProvider;

// Les finances du foyer ont une seule lecture, celle du Foyer : **jamais lue
// par un ecran d'enfant** (lecon 15).
export '../foyer/finances_foyer.dart' show financesFoyerProvider;

/// L'acces d'un eleve du foyer, `null` quand le port ne le rend pas. **Pour le
/// titulaire** (fiche eleve, Compte) : un ecran d'eleve lit
/// [accesAppelantProvider], borne a sa session.
///
/// Lu de l'etat de `accesFoyerProvider`, jamais de son `future` : Riverpod
/// relance une lecture en echec et son `future` reste alors en attente, ce qui
/// laisserait l'ecran croire a un chargement sans fin (port neutre en
/// production). Ici l'echec se dit tout de suite, la relance comprise.
final ProviderFamily<AsyncValue<AccesBeneficiaire?>, String>
accesEleveProvider = Provider.family<AsyncValue<AccesBeneficiaire?>, String>(
  (Ref ref, String eleveId) =>
      _accesDe(ref.watch(accesFoyerProvider), () => eleveId),
);

/// Vrai quand la place de [eleveId] est suspendue ou liberee : le Foyer et la
/// fiche le disent, jamais « Accès sans échéance » a cote d'un « Accès
/// suspendu » de l'Accueil.
bool accesSuspendu(WidgetRef ref, String eleveId) =>
    ref.watch(accesEleveProvider(eleveId)).value?.place?.ferme ?? false;

/// Ce que dit un acces suspendu, en deux mots ; la version des magasins, qui ne
/// parle pas de paiement, a les siens.
String get motAccesSuspendu => VersionMagasin.active
    ? t.magasin.acces.titre
    : t.argent.acces.suspenduTitre;

/// L'acces de [eleveId] dans une lecture des acces : en attente tant que
/// rien n'est rendu, en echec des que la lecture echoue. [eleveId] n'est
/// demande qu'une fois des acces rendus.
AsyncValue<AccesBeneficiaire?> _accesDe(
  AsyncValue<List<AccesBeneficiaire>> lecture,
  String? Function() eleveId,
) {
  final List<AccesBeneficiaire>? acces = lecture.value;
  if (acces == null) {
    final Object? erreur = lecture.error;
    return erreur == null
        ? const AsyncValue<AccesBeneficiaire?>.loading()
        : AsyncValue<AccesBeneficiaire?>.error(
            erreur,
            lecture.stackTrace ?? StackTrace.empty,
          );
  }
  if (acces.isEmpty) return const AsyncValue<AccesBeneficiaire?>.data(null);
  final String? id = eleveId();
  for (final AccesBeneficiaire a in acces) {
    if (a.eleveId == id) return AsyncValue<AccesBeneficiaire?>.data(a);
  }
  return const AsyncValue<AccesBeneficiaire?>.data(null);
}

/// La lecture de l'acces de la personne connectee, **bornee a sa session** :
/// jamais l'acces du foyer entier charge puis filtre sur l'appareil de
/// l'enfant.
///
/// Une capacite absente n'est jamais relancee : rien ne changera avant le
/// branchement, et une relance silencieuse ferait tourner des minuteries sur
/// chaque ecran d'eleve. Un autre echec garde la relance par defaut de
/// Riverpod.
///
/// Relue quand la personne connectee change : sur un appareil partage, la ligne
/// de la personne precedente ne survit jamais a sa deconnexion (meme precedent
/// que `identiteTitulaireProvider`).
final FutureProvider<AccesBeneficiaire?> monAccesProvider =
    FutureProvider<AccesBeneficiaire?>(
      (Ref ref) {
        ref.watch(
          sessionProvider.select((SessionState session) => session.profileId),
        );
        return ref.watch(portMonAccesProvider).monAcces();
      },
      retry: (int essai, Object erreur) => erreur is CapaciteIndisponible
          ? null
          : ProviderContainer.defaultRetry(essai, erreur),
    );

/// L'acces de l'eleve connecte (enfant ou adulte autonome), pour ses ecrans :
/// Accueil, Mes groupes, Espace groupe, Mon espace. `null` quand le port ne
/// rend pas de ligne : un tuteur ou un enseignant n'en a pas, son ecran ne
/// change donc pas (aucun role lu). Lu de l'etat de [monAccesProvider],
/// jamais de son `future` : un echec se dit tout de suite, la relance
/// comprise (port neutre en production).
final Provider<AsyncValue<AccesBeneficiaire?>> accesAppelantProvider =
    Provider<AsyncValue<AccesBeneficiaire?>>(
      (Ref ref) => ref.watch(monAccesProvider),
    );

/// Ce que l'eleve connecte peut faire de Rejoindre : la meme regle partout ou
/// une carte de seance propose d'entrer (Accueil, Mes groupes, Espace groupe,
/// accueils de demonstration). [ferme] : seances fermees, Rejoindre est retire
/// et la copie le dit ; [enLecture] : l'acces se lit encore, Rejoindre reste
/// present et inerte. Une lecture absente ou en echec ne change rien, et jamais
/// selon un solde.
({bool ferme, bool enLecture}) rejoindreSelonAcces(
  AsyncValue<AccesBeneficiaire?> acces,
) => (
  ferme: ouvertureSeances(acces.value) == OuvertureSeances.fermees,
  enLecture: accesEnAttente(acces),
);

/// Le tuteur ne propose alors pas « Rejoindre » pour cet enfant ; le serveur
/// refuse de toute facon (porte `acces_paye`). Une lecture absente ou en echec
/// ne ferme rien.
bool seancesFermeesPour(WidgetRef ref, String eleveId) =>
    ouvertureSeances(ref.watch(accesEleveProvider(eleveId)).value) ==
    OuvertureSeances.fermees;

/// La finance d'un profil, `null` quand la source ne la rend pas.
final FutureProviderFamily<FinancesProfil?, String> financesProfilProvider =
    FutureProvider.family<FinancesProfil?, String>((
      Ref ref,
      String profilId,
    ) async {
      final FinancesFoyer foyer = await ref.watch(financesFoyerProvider.future);
      for (final FinancesProfil p in foyer.profils) {
        if (p.profilId == profilId) return p;
      }
      return null;
    });

/// Ce qu'un eleve peut faire de sa prochaine seance.
enum OuvertureSeances {
  /// La periode est financee : les seances payantes sont ouvertes.
  ouvertes,

  /// Une seance d'essai reste : la prochaine seance est ouverte.
  essai,

  /// Ni periode financee ni essai restant : Rejoindre est indisponible,
  /// l'enfant lit la copie neutre.
  fermees,

  /// La source ne dit rien : l'ecran garde son affichage d'avant.
  inconnue,
}

/// L'ouverture des seances d'apres l'acces rendu. Pure, sans solde : seuls la
/// periode financee (`seancesPayantesOuvertes`) et les compteurs d'essai rendus
/// comptent.
OuvertureSeances ouvertureSeances(AccesBeneficiaire? acces) {
  if (acces == null) return OuvertureSeances.inconnue;
  if (acces.seancesPayantesOuvertes ?? false) return OuvertureSeances.ouvertes;
  final int? utilises = acces.essaisUtilises;
  final int? max = acces.essaisMax;
  if (utilises != null && max != null && utilises < max) {
    return OuvertureSeances.essai;
  }
  return acces.seancesPayantesOuvertes == false
      ? OuvertureSeances.fermees
      : OuvertureSeances.inconnue;
}

/// Vrai tant que la lecture de l'acces n'a rendu ni valeur ni echec : Rejoindre
/// reste alors present et inerte, comme hors ligne, au lieu d'etre actif puis
/// de disparaitre. Une relance apres echec garde son erreur et n'est pas une
/// attente : l'ecran garde son affichage d'avant.
bool accesEnAttente(AsyncValue<Object?> lecture) =>
    lecture.isLoading && !lecture.hasValue && !lecture.hasError;

/// « Essai : n/2 », `null` hors essai. Les deux nombres sont rendus par la
/// source, jamais supposes.
String? libelleEssai(AccesBeneficiaire? acces) {
  final int? utilises = acces?.essaisUtilises;
  final int? max = acces?.essaisMax;
  if (utilises == null || max == null) return null;
  return PastilleFinanciere.libelleEssai(utilises: utilises, max: max);
}

/// Vrai quand la finance du profil dit « a regulariser » (FI11).
bool aRegulariser(FinancesProfil? finances) =>
    finances?.etat == EtatFinancier.aRegulariser;

/// La cause utile, pour le tuteur et l'adulte autonome seulement : « Il
/// manque 8 $ pour financer octobre. ». Le mois est celui du debit attendu
/// (`prochainDebit`), le montant est le manque rendu, mis en mots par le seul
/// formateur : rien n'est calcule.
String messageRegularisation(FinancesProfil finances) {
  final Montant? manque = finances.manque;
  if (manque == null) return t.argent.acces.regulariserSansManque;
  final String montant = formaterMontant(manque);
  final DateTime? debit = finances.prochainDebit?.date;
  if (debit == null) {
    return t.argent.acces.regulariserManqueNouvellePeriode(montant: montant);
  }
  return t.argent.acces.regulariserManque(
    montant: montant,
    mois: t.commun.dates.mois[debit.month - 1],
  );
}

/// « Place conservée jusqu'au 8 octobre 2026. », `null` sans fin de
/// conservation rendue (guide §1.7 : 7 jours au lancement, decides par la
/// politique, jamais par l'ecran).
String? phraseConservation(FinancesProfil finances) {
  final DateTime? fin = finances.finConservation;
  return fin == null
      ? null
      : t.argent.acces.placeConservee(date: dateLongue(fin));
}

/// La phrase du tuteur (avec [prenom]) ou de l'adulte autonome (sans) sur la
/// place rendue par la source : place liberee, acces suspendu, ou acces
/// reactive. `null` sans etat de place rendu. **Jamais pour l'enfant** : sa
/// copie reste neutre, sans cause.
String? phrasePlace(AccesBeneficiaire? acces, {String? prenom}) {
  final EtatPlace? place = acces?.place;
  if (place == null) return null;
  // La version des magasins dit la suspension, jamais sa cause ni quoi payer.
  if (VersionMagasin.active && place.ferme) return phraseAccesSuspendu(prenom);
  final DateTime? jour = acces?.datePlace;
  final String? date = jour == null ? null : dateLongue(jour);
  return switch ((place, prenom, date)) {
    (EtatPlace.liberee, final String p, final String d) =>
      t.argent.acces.suspenduTuteur(prenom: p, date: d),
    (EtatPlace.liberee, final String p, null) =>
      t.argent.acces.suspenduTuteurSansDate(prenom: p),
    (EtatPlace.liberee, null, final String d) => t.argent.acces.suspenduAdulte(
      date: d,
    ),
    (EtatPlace.liberee, null, null) => t.argent.acces.suspenduAdulteSansDate,
    (EtatPlace.suspenduPaiement, final String p, _) =>
      t.argent.acces.suspenduPaiementTuteur(prenom: p),
    (EtatPlace.suspenduPaiement, null, _) =>
      t.argent.acces.suspenduPaiementAdulte,
    (EtatPlace.reactivee, final String p, final String d) =>
      t.argent.acces.reactiveTuteur(prenom: p, date: d),
    (EtatPlace.reactivee, final String p, null) =>
      t.argent.acces.reactiveTuteurSansDate(prenom: p),
    (EtatPlace.reactivee, null, final String d) =>
      t.argent.acces.reactiveAdulte(date: d),
    (EtatPlace.reactivee, null, null) => t.argent.acces.reactiveAdulteSansDate,
  };
}

/// Ce que la version des magasins dit d'un acces ferme, a la place de la cause
/// et du paiement : l'acces de [prenom] (ou le sien) est suspendu, un message a
/// ete envoye.
String phraseAccesSuspendu(String? prenom) => prenom == null
    ? t.magasin.acces.soi
    : t.magasin.acces.tuteur(dePrenom: deDevant(prenom));

/// Le bandeau de la place pour le tuteur ou l'adulte autonome : « Accès
/// suspendu » (place liberee) ou « Accès réactivé ». Rien sans etat de place
/// rendu. Le compte reste navigable : le bandeau s'ajoute, il ne ferme rien.
class BandeauPlace extends StatelessWidget {
  /// Cree le bandeau ; [prenom] nul pour l'adulte autonome (« Votre place »).
  const BandeauPlace({
    required this.acces,
    super.key,
    this.prenom,
    this.aVerifier,
    this.livres = false,
  });

  /// Vrai a la Bibliotheque : un acces suspendu pour paiement y ferme les
  /// livres, le bandeau le dit a la place des seances.
  final bool livres;

  /// L'acces rendu, avec son etat de place.
  final AccesBeneficiaire acces;

  /// Le prenom de l'eleve, pour le tuteur.
  final String? prenom;

  /// Le paiement que la direction verifie, ou `null` : une place suspendue
  /// pour paiement ne propose alors pas de payer une seconde fois.
  final PaiementAVerifier? aVerifier;

  /// La cle du bandeau « Accès suspendu ».
  static const Key suspenduKey = Key('acces.place.suspendu');

  /// La cle du bandeau « Accès réactivé ».
  static const Key reactiveKey = Key('acces.place.reactive');

  /// La cle du lien « Payer » d'un acces suspendu pour paiement.
  static const Key payerKey = Key('acces.place.payer');

  /// Le bandeau de [acces], `null` sans etat de place rendu.
  static BandeauPlace? pour(
    AccesBeneficiaire? acces, {
    String? prenom,
    PaiementAVerifier? aVerifier,
    bool livres = false,
  }) => acces?.place == null
      ? null
      : BandeauPlace(
          acces: acces!,
          prenom: prenom,
          aVerifier: aVerifier,
          livres: livres,
        );

  /// Vrai : la page pose sous ce bandeau de quoi ecrire a l'academie
  /// ([AvecEcrireAcademie]). La page, pas le bandeau : la lumiere de l'accueil
  /// entoure le bandeau seul.
  bool get avecEcrire => VersionMagasin.active && acces.place.ferme;

  @override
  Widget build(BuildContext context) {
    final bool suspendu = acces.place.ferme;
    // Le paiement du mois manque : le tuteur (ou l'adulte autonome) peut le
    // regler d'ici, vers la recharge existante. Jamais montre a l'enfant.
    final bool pourPaiement =
        acces.place == EtatPlace.suspenduPaiement && !VersionMagasin.active;
    final PaiementAVerifier? verifie = pourPaiement ? aVerifier : null;
    final bool livresFermes = livres && pourPaiement;
    final l = t.argent.acces.livresFermes;
    final Widget? payer = pourPaiement && verifie == null
        ? LienFleche(
            key: payerKey,
            libelle: t.adulte.recharge.payerSeul,
            libelleSemantique: prenom == null
                ? null
                : t.foyer.finances.rechargerPour(prenom: prenom!),
            alignerEnDebut: true,
            // H19-G (famille S2-08) : la recharge sait d'ou elle part.
            onPress: () {
              final GoRouter routeur = GoRouter.of(context);
              unawaited(
                routeur.push<void>(
                  Routes.avecRetour(
                    Routes.rechargePour(<String>[acces.eleveId]),
                    cheminCourant(routeur),
                  ),
                ),
              );
            },
          )
        : null;
    return BandeauAttention(
      key: suspendu ? suspenduKey : reactiveKey,
      titre: livresFermes
          ? switch (prenom) {
              final String p => l.tuteurTitre(prenom: p),
              null => l.adulteTitre,
            }
          : suspendu
          ? (VersionMagasin.active
                ? t.magasin.acces.titre
                : t.argent.acces.suspenduTitre)
          : t.argent.acces.reactiveTitre,
      message: verifie != null
          ? phraseAVerifier(verifie)
          : livresFermes
          ? l.message
          : phrasePlace(acces, prenom: prenom) ?? '',
      ton: suspendu ? TonEtat.avertissement : TonEtat.succes,
      action: payer,
    );
  }
}

/// Un acces en pause dans la version des magasins : le [bandeau], puis de quoi
/// ecrire a l'academie, par la conversation que le serveur ouvre deja sur le
/// dossier de la personne. Rien ne dit d'aller payer ailleurs.
///
/// Sans conversation possible (le serveur n'en rend pas), le bandeau reste
/// seul. Jamais montre a un enfant.
class AvecEcrireAcademie extends ConsumerWidget {
  /// Cree le bloc.
  const AvecEcrireAcademie({required this.bandeau, super.key});

  /// Le bandeau de la pause.
  final Widget bandeau;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? moi = ref.watch(
      sessionProvider.select((SessionState s) => s.profileId),
    );
    if (moi == null) return bandeau;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        bandeau,
        EntreeMessagesContexte(
          type: TypeObjetLie.dossier,
          objetId: moi,
          liste: Routes.tuteurMessages,
          ecartAvant: Ecart.vLg,
        ),
      ],
    );
  }
}

/// La copie des seances fermees d'un ecran d'eleve que lisent l'enfant et
/// l'adulte autonome : celle de l'adulte quand la ligne d'acces dit qu'il gere
/// lui-meme son acces ([AccesBeneficiaire.gereSonAcces]), celle de l'enfant
/// sinon, et toujours quand l'hote tutoie (mineur, MA4). Aucun role lu :
/// l'adulte autonome ne lit jamais une copie qui parle d'un tuteur qu'il n'a
/// pas.
class BandeauAccesFerme extends StatelessWidget {
  /// Cree le bandeau.
  const BandeauAccesFerme({this.acces, this.tutoiement = false, super.key});

  /// La ligne d'acces de la personne connectee.
  final AccesBeneficiaire? acces;

  /// Vrai quand l'hote sait le lecteur mineur.
  final bool tutoiement;

  @override
  Widget build(BuildContext context) =>
      !tutoiement && (acces?.gereSonAcces ?? false)
      ? const BandeauAccesAdulte()
      : const BandeauAccesEnfant();
}

/// La copie de l'eleve adulte autonome quand ses seances sont fermees, sans
/// etat de place ni manque rendus : neutre, au vouvoiement, sans cause
/// inventee. La cause utile vit dans Mon espace > Paiements.
class BandeauAccesAdulte extends StatelessWidget {
  /// Cree le bandeau.
  const BandeauAccesAdulte({super.key});

  /// La cle du bandeau.
  static const Key cle = Key('acces.adulte.ferme');

  @override
  Widget build(BuildContext context) => VersionMagasin.active
      ? AvecEcrireAcademie(
          bandeau: BandeauAttention(
            key: cle,
            titre: t.magasin.acces.titre,
            message: phraseAccesSuspendu(null),
            ton: TonEtat.accent,
          ),
        )
      : BandeauAttention(
          key: cle,
          titre: t.argent.acces.seancesFermeesTitre,
          message: t.argent.acces.adulteSeancesFermees,
          ton: TonEtat.accent,
        );
}

/// La copie de l'enfant quand ses seances sont fermees : neutre, sans cause,
/// sans montant, sans action. Le ton « accent » dit une attente, jamais une
/// faute.
class BandeauAccesEnfant extends StatelessWidget {
  /// Cree le bandeau.
  const BandeauAccesEnfant({super.key});

  /// La cle du bandeau.
  static const Key cle = Key('acces.enfant.bandeau');

  @override
  Widget build(BuildContext context) => BandeauAttention(
    key: cle,
    titre: t.argent.acces.enfantTitre,
    message: t.argent.acces.enfantMessage,
    ton: TonEtat.accent,
  );
}

/// Les livres fermes de l'eleve connecte, au-dessus de sa Bibliotheque : elle en
/// montre alors deux au lieu de six, et le dit. L'adulte autonome lit la raison
/// et paie d'ici ; l'enfant, jamais un mot d'argent. Rien quand l'acces est
/// ouvert, ou pas lu.
class LivresFermesEleve extends ConsumerWidget {
  /// Cree le bandeau.
  const LivresFermesEleve({super.key});

  /// La cle de la phrase de l'enfant.
  static const Key enfantKey = Key('acces.livres.enfant');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AccesBeneficiaire? acces = ref.watch(accesAppelantProvider).value;
    if (ouvertureSeances(acces) != OuvertureSeances.fermees) {
      return const SizedBox.shrink();
    }
    final BandeauPlace? place = acces!.gereSonAcces ?? false
        ? BandeauPlace.pour(
            acces,
            livres: true,
            aVerifier: paiementAVerifierDe(ref, acces.eleveId),
          )
        : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child:
          place ??
          BandeauAttention(
            key: enfantKey,
            titre: t.argent.acces.livresFermes.enfantTitre,
            message: t.argent.acces.livresFermes.enfantMessage,
            ton: TonEtat.accent,
          ),
    );
  }
}

/// Les livres fermes des enfants du foyer, au-dessus de la Bibliotheque du
/// tuteur : la sienne reste entiere des qu'un seul est paye, il ne verrait donc
/// rien. Un bandeau par enfant concerne, avec « Payer ».
class LivresFermesFoyer extends ConsumerWidget {
  /// Cree les bandeaux.
  const LivresFermesFoyer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String? moi = ref.watch(
      sessionProvider.select((SessionState s) => s.profileId),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.lg,
      children: <Widget>[
        for (final AccesBeneficiaire a
            in ref.watch(accesFoyerProvider).value ??
                const <AccesBeneficiaire>[])
          if (a.place.ferme)
            BandeauPlace(
              acces: a,
              prenom: a.eleveId == moi ? null : a.prenom,
              livres: true,
              aVerifier: paiementAVerifierDe(ref, a.eleveId),
            ),
      ],
    );
  }
}
