// La page d'une famille (GESTION-ELEVES, V1-E-ELEVES-FAMILLES) : l'etat, le
// contact, le responsable du dossier, l'arbre des liens (titulaire, second
// adulte, enfants, adulte qui apprend), ce que les enseignants ont echange
// (nombre et date, jamais le texte : decision C1) et le journal de la famille.
//
// V1-FAMILLE-GESTES (29/11/2026) : chaque carte de l'arbre porte son menu
// « Corriger » ; le menu des trois points de l'en-tete propose « Ajouter un
// enfant a cette famille » a cote de « Supprimer ce compte » ; les profils
// retires comme doubles se lisent sous l'arbre, avec « Retablir le profil
// retire ». Une seule feuille pour tous ces gestes (`FeuilleCorrection`).
//
// V1-GESTES-SUITE (29/11/2026) : apres un geste qui retire le profil d'eleve,
// fait depuis le dossier de l'eleve, l'ecran arrive ici ; la page dit la phrase
// de confirmation laissee par le geste (`retourGesteProvider`) et se relit.
//
// Rien n'est calcule ici : le serveur rend l'etat, l'arbre et le journal. Les
// contacts arrivent vides pour une personne qui n'a pas le droit de les voir ;
// la page le dit au lieu de les inventer.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/domain/enums.dart';
import '../../core/gestion_eleves/capacites_direction.dart';
import '../../core/gestion_eleves/modeles_eleves_familles.dart';
import '../../core/gestion_eleves/port_corrections_comptes.dart';
import '../../core/gestion_eleves/port_noms.dart';
import '../../core/gestion_eleves/retour_geste.dart';
import '../../core/i18n/isolat_bidi.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/router/retour_bureau.dart';
import '../../core/router/routes_gestion_eleves.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/lien_fleche.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/local_feedback.dart';
import '../../core/widgets/menu_actions.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/pile_cartes.dart';
import '../../core/widgets/section_header.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../admin_admissions/ligne_whatsapp_direction.dart';
import '../admin_comptes/gestes_compte.dart'
    show BilanSuppression, VueBilanSuppression;
import '../admin_eleves/bloc_nom_a_verifier.dart';
import '../admin_eleves/libelles_eleves.dart';
import '../admin_eleves/suppression_compte.dart';
import '../admin_personnes/dossier/libelles_dossier.dart' show libelleGeste;
import '../admin_personnes/dossier/menu_corrections_dossier.dart'
    show FeuilleCorrection, peutCorriger;
import '../carte_membre/ligne_carte_membre.dart';
import '../suivi_foyer/filtres_historique.dart' show dateCourte, heureMinute;
import 'arbre_famille.dart';
import 'familles_donnees.dart';
import 'feuille_ecrire_famille.dart';

/// La page d'une famille.
class FamillePage extends ConsumerStatefulWidget {
  /// Cree la page du foyer [foyerId].
  const FamillePage({required this.foyerId, super.key});

  /// Le foyer demande par l'adresse : une demande, le serveur decide.
  final String foyerId;

  /// La cle de la page.
  static const Key clePage = ValueKey<String>('famille-page');

  /// La cle de la carte de l'etat.
  static const Key cleEtat = ValueKey<String>('famille-etat');

  /// La cle de la carte « Nom a verifier » du titulaire.
  static const Key cleNomTitulaire = ValueKey<String>('famille-nom-a-verifier');

  /// La cle de la carte du contact.
  static const Key cleContact = ValueKey<String>('famille-contact');

  /// La cle de la section de l'arbre.
  static const Key cleArbre = ValueKey<String>('famille-arbre');

  /// La cle du journal.
  static const Key cleJournal = ValueKey<String>('famille-journal');

  /// La cle du lien « Copier l'e-mail ».
  static const Key cleEcrire = ValueKey<String>('famille-ecrire-courriel');

  /// La cle du lien « Copier l'adresse ».
  static const Key cleCopier = ValueKey<String>('famille-copier-courriel');

  /// La cle du menu des trois points de l'en-tete.
  static const Key cleMenuEntete = ValueKey<String>('famille-menu-entete');

  /// La cle de la ligne d'un profil retire comme double.
  static Key cleDouble(String id) => ValueKey<String>('famille-double-$id');

  /// La cle du lien « Retablir le profil retire » d'un double.
  static Key cleRetablirDouble(String id) =>
      ValueKey<String>('famille-double-retablir-$id');

  @override
  ConsumerState<FamillePage> createState() => _FamillePageState();
}

class _FamillePageState extends ConsumerState<FamillePage> {
  String? _retour;
  bool _suppressionEnCours = false;
  BilanSuppression? _bilan;

  @override
  void initState() {
    super.initState();
    // Une phrase laissee par un geste fait ailleurs (le dossier d'un eleve
    // dont le profil vient d'etre retire) : dite ici, une fois.
    WidgetsBinding.instance.addPostFrameCallback(
      (Duration _) => _prendreRetour(),
    );
  }

  /// Prend la phrase de confirmation qui attend cette page : la page la dit
  /// et relit la famille (l'arbre et le journal ont change).
  void _prendreRetour() {
    if (!mounted) return;
    final String? phrase = ref
        .read(retourGesteProvider.notifier)
        .prendre(RoutesGestionEleves.famillePour(widget.foyerId));
    if (phrase == null) return;
    ref.invalidate(familleProvider(widget.foyerId));
    setState(() => _retour = phrase);
  }

  // H19-G (direction S2-1) : le retour commun.
  void _retourListe() =>
      retourBureau(context, repli: RoutesGestionEleves.familles);

  Future<void> _ecrire(String foyer) async {
    final bool? envoye = await ouvrirFeuilleEcrireFamille(
      context,
      foyer: foyer,
    );
    if (envoye == true && mounted) {
      setState(() => _retour = t.ge.familles.ecrire.envoye);
    }
  }

  /// « Supprimer ce compte » : le compte du titulaire (le geste de l'ancienne
  /// page Comptes, avec sa confirmation et sa double verification).
  Future<void> _supprimer(Famille f) async {
    if (_suppressionEnCours) return;
    final NoeudAdulte t0 = f.titulaire;
    final BilanSuppression? bilan = await supprimerUnCompte(
      context,
      ref,
      compteASupprimer(
        profilId: t0.id,
        identifiant: t0.matricule ?? '',
        prenom: t0.prenom,
        nom: t0.nom,
        role: AppRole.guardian,
      ),
      onDebut: () => setState(() {
        _suppressionEnCours = true;
        _bilan = null;
      }),
    );
    if (bilan == null || !mounted) return;
    ref.invalidate(familleProvider(widget.foyerId));
    setState(() {
      _suppressionEnCours = false;
      _bilan = bilan;
    });
  }

  /// Apres une correction : la famille est relue (l'arbre, le journal).
  void _relire() => ref.invalidate(familleProvider(widget.foyerId));

  /// « Ajouter un enfant a cette famille » (K4 a), depuis l'en-tete.
  void _ajouterEnfant(Famille f) => FeuilleCorrection.ouvrir(
    context,
    geste: GesteCorrection.ajouterEnfant,
    cible: CibleCorrection.adulte(f.titulaire, f, titulaire: true),
    surFait: _relire,
  );

  /// « Retablir le profil retire » d'un double.
  void _retablirDouble(Famille f, DoubleRetire d) => FeuilleCorrection.ouvrir(
    context,
    geste: GesteCorrection.retablirProfilDouble,
    cible: CibleCorrection(
      id: d.id,
      prenom: d.prenom,
      nom: d.nom,
      mineur: false,
      apprend: false,
      foyerId: f.id,
    ),
    surFait: _relire,
  );

  Future<void> _copier(String courriel) async {
    await Clipboard.setData(ClipboardData(text: courriel));
    if (mounted) setState(() => _retour = t.ge.familles.page.courrielCopie);
  }

  @override
  Widget build(BuildContext context) {
    // La page deja ouverte sous le dossier (le meme ecran garde) : la phrase
    // arrive pendant qu'elle vit.
    ref.listen<RetourGeste?>(retourGesteProvider, (
      RetourGeste? _,
      RetourGeste? r,
    ) {
      if (r != null) {
        WidgetsBinding.instance.addPostFrameCallback(
          (Duration _) => _prendreRetour(),
        );
      }
    });
    final AsyncValue<Famille?> lue = ref.watch(familleProvider(widget.foyerId));
    final Famille? famille = lue.value;
    final bool corriger = peutCorriger(ref);
    return PageShell(
      key: FamillePage.clePage,
      titre: famille == null
          ? t.ge.familles.titre
          : t.ge.familles.page.titre(nom: famille.nom),
      onRetour: _retourListe,
      actionsEntete: <Widget>[
        if (famille != null)
          MenuActions(
            key: FamillePage.cleMenuEntete,
            points: true,
            objet: nomComplet(famille.titulaire.prenom, famille.titulaire.nom),
            actions: <EntreeAction>[
              if (corriger)
                EntreeAction(
                  libelle: t.ge.comptes.gestes.k4a.titre,
                  onChoix: () => _ajouterEnfant(famille),
                ),
              entreeSupprimerCompte(() => unawaited(_supprimer(famille))),
            ],
          ),
      ],
      child: BlocAsynchrone<Famille?>(
        valeur: lue,
        squelette: const Skeleton.liste(lignes: 4),
        titreEchec: t.ge.familles.page.erreur,
        onReessayer: () => ref.invalidate(familleProvider(widget.foyerId)),
        construire: (Famille? f) {
          if (f == null) {
            return EmptyState(
              key: const ValueKey<String>('famille-introuvable'),
              message: t.ge.familles.page.introuvable,
              libelleAction: t.ge.familles.page.retour,
              onAction: _retourListe,
              registre: RegistreVide.subi,
            );
          }
          return _contenu(f);
        },
      ),
    );
  }

  Widget _contenu(Famille f) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final NoeudAdulte tit = f.titulaire;
    final bool peutEcrire =
        ref
            .watch(capacitesDirectionProvider)
            .value
            ?.a(CapaciteDirection.messagesEcrireFamilles) ??
        false;
    final List<String> contacts = <String>[?tit.courriel, ?tit.whatsapp];
    final Map<String, LigneNomAVerifier> noms =
        ref.watch(nomsAVerifierParIdProvider).value ??
        const <String, LigneNomAVerifier>{};
    final LigneNomAVerifier? nomTitulaire = noms[tit.id];
    // L'arbre n'est pas dans une carte : chaque personne a la sienne, et la
    // place compte sur un petit ecran.
    final Widget arbre = Column(
      key: FamillePage.cleArbre,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeader(titre: t.ge.familles.page.arbre),
        Text(
          t.ge.familles.page.arbreAide,
          style: palette.inkMuted.applyTo(textes.bodyMedium!),
        ),
        Ecart.vMd,
        ArbreFamille(
          famille: f,
          noms: noms,
          surCorrection: _relire,
          onOuvrirEleve: (String id) =>
              context.push(RoutesGestionEleves.elevePour(id)),
        ),
        if (f.doublesRetires.isNotEmpty) ...<Widget>[
          Ecart.vLg,
          Text(t.ge.familles.page.doublesTitre, style: textes.titleSmall),
          Ecart.vSm,
          PileCartes(
            children: <Widget>[
              for (final DoubleRetire d in f.doublesRetires)
                AppCard(
                  key: FamillePage.cleDouble(d.id),
                  largeurMax: ArbreFamille.largeurCarte,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        t.ge.familles.page.doubleLigne(
                          nom: isolerSens(nomComplet(d.prenom, d.nom)),
                          garde: isolerSens(
                            nomComplet(d.gardePrenom, d.gardeNom),
                          ),
                        ),
                        style: textes.bodyMedium,
                      ),
                      if (peutCorriger(ref)) ...<Widget>[
                        Ecart.vSm,
                        LienFleche(
                          key: FamillePage.cleRetablirDouble(d.id),
                          libelle: t.ge.comptes.gestes.retablirDouble.titre,
                          onPress: () => _retablirDouble(f, d),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ],
      ],
    );
    // Le retour d'un geste (courriel copie, message envoye, correction faite
    // depuis le dossier d'un eleve) : en tete de ce qu'on voit en arrivant.
    final Widget retour = LocalFeedback(
      message: _retour,
      nature: NatureAvis.reussite,
    );
    final Widget fiches = PileCartes(
      children: <Widget>[
        if (_bilan case final BilanSuppression bilan)
          VueBilanSuppression(
            bilan: bilan,
            onFermer: () => setState(() => _bilan = null),
          ),
        if (nomTitulaire != null)
          AppCard(
            key: FamillePage.cleNomTitulaire,
            child: BlocNomAVerifier(
              ligne: nomTitulaire,
              surFait: () => ref.invalidate(familleProvider(widget.foyerId)),
            ),
          ),
        AppCard(
          key: FamillePage.cleEtat,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              StatusPill(
                libelle: libelleEtatFamille(f.etat),
                ton: tonEtatFamille(f.etat),
              ),
              Ecart.vMd,
              LigneCleValeur(
                cle: t.ge.familles.page.responsable,
                valeur: f.responsable ?? t.ge.familles.sansResponsable,
              ),
              if (f.langue != null)
                LigneCleValeur(
                  cle: t.ge.familles.page.langue,
                  valeur: f.langue!,
                ),
              if (f.fuseau != null)
                LigneCleValeur(
                  cle: t.ge.familles.page.fuseau,
                  valeur: f.fuseau!,
                ),
              if (f.demandeReference != null)
                LigneCleValeur(
                  cle: t.ge.familles.page.demandeCle,
                  valeur: enTeteArabe(f.demandeReference!),
                ),
            ],
          ),
        ),
        AppCard(
          key: FamillePage.cleContact,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SectionHeader(titre: t.ge.familles.page.contact),
              Ecart.vSm,
              if (tit.courriel != null)
                LigneCleValeur(
                  cle: t.ge.familles.page.courriel,
                  valeur: enTeteArabe(tit.courriel!),
                ),
              // LOT 5A (lignes 41 et 42, revue du 14/12) : le composant
              // WhatsApp unique, toujours pose, meme sans courriel ni numero :
              // il porte ses gestes (« Demander le numero » si le serveur le
              // permet) ; seul le serveur dit si le contact est masque.
              LigneWhatsappDirection(
                cible: (candidatureId: null, profilId: tit.id),
                retrait: false,
                siMasque: contacts.isEmpty
                    ? Text(
                        t.ge.familles.page.contactMasque,
                        style: palette.inkMuted.applyTo(textes.bodyMedium!),
                      )
                    : null,
              ),
              if (peutEcrire) ...<Widget>[
                Ecart.vSm,
                LienFleche(
                  key: FamillePage.cleEcrire,
                  libelle: t.ge.familles.ecrire.bouton,
                  onPress: () => _ecrire(f.id),
                ),
              ],
              if (tit.courriel != null) ...<Widget>[
                Ecart.vSm,
                LienFleche(
                  key: FamillePage.cleCopier,
                  libelle: t.ge.familles.page.copierCourriel,
                  onPress: () => _copier(tit.courriel!),
                ),
              ],
              LienCarteMembre(
                personneId: tit.id,
                onPress: () =>
                    context.push(RoutesGestionEleves.carteMembrePour(tit.id)),
              ),
            ],
          ),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SectionHeader(titre: t.ge.familles.page.echanges),
              Ecart.vSm,
              Text(
                f.echanges.nombre == 0
                    ? t.ge.familles.page.echangesAucun
                    : t.ge.familles.page.echangesNombre(
                        n: '${f.echanges.nombre}',
                        date: f.echanges.dernierLe == null
                            ? ''
                            : dateCourte(f.echanges.dernierLe!.toLocal()),
                      ),
                style: textes.bodyMedium,
              ),
            ],
          ),
        ),
        AppCard(
          key: FamillePage.cleJournal,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SectionHeader(titre: t.ge.familles.page.journal),
              Ecart.vSm,
              if (f.journal.isEmpty)
                Text(
                  t.ge.familles.page.journalVide,
                  style: palette.inkMuted.applyTo(textes.bodyMedium!),
                )
              else
                for (final LigneJournal l in f.journal)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    child: Text(
                      '${l.le == null ? '' : '${dateCourte(l.le!.toLocal())} ${heureMinute(l.le!.toLocal())} · '}'
                      '${t.ge.familles.page.journalLigne(geste: libelleGeste(l.geste), par: l.parAgent ? t.ge.familles.page.journalAgent : l.par)}',
                      style: textes.bodyMedium,
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
    // Ordinateur : l'arbre a gauche, la fiche de la famille sur le cote ;
    // jamais une colonne de telephone etiree. Etroit : l'arbre, puis la fiche.
    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints c) {
        if (c.maxWidth < _largeurDeuxColonnes) {
          return PileCartes(
            children: <Widget>[if (_retour != null) retour, arbre, fiches],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(child: arbre),
            Ecart.hXl,
            SizedBox(
              width: AppPage.largeurVolet,
              child: PileCartes(
                children: <Widget>[if (_retour != null) retour, fiches],
              ),
            ),
          ],
        );
      },
    );
  }

  /// En deca, une seule colonne.
  static const double _largeurDeuxColonnes = 900;
}
