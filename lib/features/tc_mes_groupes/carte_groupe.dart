import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibilite/signaler_manque.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/salle_attente/ligne_enseignant_en_classe.dart'
    show enseignantLuEnClasse;
import '../../core/tc_groupe/group_summary_vm.dart';
import '../../core/tc_groupe/libelles_tc_groupe.dart';
import '../../core/tc_groupe/pastille_groupe.dart';
import '../../core/tc_horloge/heure_double.dart';
import '../../core/tc_horloge/session_clock_vm.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/video/pre_vol.dart' show seuleAvantSalleOuverte;
import '../../core/widgets/action_principale.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/avatar_nom.dart';
import '../../core/widgets/pastille_etat_seance.dart';
import '../../core/widgets/status_pill.dart';
import 'photo_enseignant.dart';

/// La carte du Groupe dans « Mes groupes ».
///
/// **Toute la carte ouvre l'Espace Groupe** ; le bouton « Rejoindre »
/// n'apparait que lorsque la fenetre d'acces est ouverte, et cette decision
/// vient de l'horloge, jamais de l'ecran.
///
/// Ce que la carte montre, et pourquoi :
///
/// - une pastille de couleur **et** le nom du groupe, jamais la couleur seule ;
/// - la photo de l'enseignant, obligatoire, dont l'absence est **dite** ;
/// - le titre Sayyid ou Sayyida, jamais Ustaz (decision `D-02`) ;
/// - le cours et le niveau en langage humain, jamais un code interne ;
/// - la capacite reelle, `4 / 5` ou `3 / 4`, **lue de la donnee serveur** ;
/// - la prochaine seance, sa duree et un compte a rebours.
///
/// Elle reste une carte, pas un tableau de bord : tout le detail vit dans
/// l'Espace Groupe, a un tap.
class CarteGroupe extends StatelessWidget {
  /// Cree une carte de groupe.
  const CarteGroupe({
    required this.groupe,
    super.key,
    this.onOuvrir,
    this.onRejoindre,
    this.urlPhotoEnseignant,
    this.rejoindreRetire = false,
    this.attenteEntree,
    this.refusEntree,
    this.dominante = false,
    this.onRelireSeance,
  });

  /// Relit la prochaine seance. Non nul : elle n'a pas pu etre lue, la carte le
  /// dit au lieu de « aucune seance ».
  final VoidCallback? onRelireSeance;

  /// La Classe en cours ou la plus proche de la liste : la seule carte mise en
  /// avant.
  final bool dominante;

  /// La phrase dite sous « Rejoindre » apres un appui qui n'a pas pu entrer
  /// (le concierge n'a rendu aucune seance, ou l'a refusee, B2.2 bis (b)).
  /// Le bouton reste actif : un nouvel appui redemande.
  final String? refusEntree;

  /// L'entree ne peut pas encore aboutir (hors ligne, acces qui se lit encore)
  /// : « Rejoindre » reste present et actif, jamais grise ; l'appui dit cette
  /// phrase sous le bouton et l'annonce, sans entrer. Nulle, l'appui entre.
  final String? attenteEntree;

  /// Le groupe montre.
  final GroupSummaryVM groupe;

  /// La cle de la phrase de refus (tests).
  static const Key cleRefus = ValueKey<String>('carte-groupe-refus-entree');

  /// Ce que fait un tap sur la carte.
  final VoidCallback? onOuvrir;

  /// Ce que fait le bouton « Rejoindre ». Nul (rien de branche), le bouton
  /// n'est pas rendu : jamais grise.
  final VoidCallback? onRejoindre;

  /// L'URL signee de la photo, quand l'hote sait la resoudre.
  final String? urlPhotoEnseignant;

  /// Vrai quand les seances de l'eleve sont fermees : une limite de droit, pas
  /// une panne. Le bouton est alors absent, jamais grise ; l'hote dit l'etat
  /// avec la copie neutre, sans cause. La carte garde son geste d'ouverture :
  /// l'Espace Groupe reste lisible.
  final bool rejoindreRetire;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final SessionClockVM? horloge = groupe.horloge;

    return AppCard(
      dominante: dominante,
      onPress: onOuvrir,
      libelleSemantique: LibellesGroupe.ouvrirGroupe(groupe.libelle),
      entete: _Entete(groupe: groupe),
      actions: switch (onRejoindre) {
        _ when onRelireSeance != null => ActionPrincipale(
          libelle: LibellesGroupe.reessayer,
          niveau: NiveauAction.tertiaire,
          pleineLargeur: false,
          onPress: onRelireSeance,
        ),
        final VoidCallback rejoindre
            when groupe.rejoindreOuvert && !rejoindreRetire =>
          _Rejoindre(
            onRejoindre: rejoindre,
            attente: attenteEntree,
            refus: refusEntree,
            // De T-20 a T-5, le bouton dit ce qu'il fait (essai de la camera et
            // du micro).
            essai:
                horloge != null &&
                horloge.phase == PhaseSeance.salleOuverte &&
                seuleAvantSalleOuverte(horloge.restant),
          ),
        _ => null,
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _Enseignant(groupe: groupe, urlPhotoEnseignant: urlPhotoEnseignant),
          Ecart.vLg,
          if (onRelireSeance != null)
            Text(
              t.classe.entree.indisponibleCourt,
              style: palette.inkMuted.applyTo(
                textes.bodyMedium ?? const TextStyle(),
              ),
            )
          else if (horloge == null || groupe.prochaineSeance == null)
            // L'etat reel de la base aujourd'hui, dit sans detour : un groupe
            // existe sans qu'aucune occurrence ait ete materialisee.
            MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    LibellesGroupe.aucuneSeance,
                    style: textes.titleSmall ?? const TextStyle(),
                  ),
                  Ecart.vXs,
                  Text(
                    LibellesGroupe.aucuneSeanceDetail,
                    style: palette.inkMuted.applyTo(
                      textes.bodySmall ?? const TextStyle(),
                    ),
                  ),
                ],
              ),
            )
          else
            _ProchaineSeance(groupe: groupe, horloge: horloge),
        ],
      ),
    );
  }
}

/// « Rejoindre », jamais grise. Tant que [attente] est posee, l'appui n'entre
/// pas : il dit la phrase sous le bouton (region live) et l'annonce au lecteur
/// d'ecran.
class _Rejoindre extends StatefulWidget {
  const _Rejoindre({
    required this.onRejoindre,
    this.attente,
    this.refus,
    this.essai = false,
  });

  final VoidCallback onRejoindre;
  final bool essai;
  final String? attente;
  final String? refus;

  @override
  State<_Rejoindre> createState() => _RejoindreEtat();
}

class _RejoindreEtat extends State<_Rejoindre> {
  bool _attenteDite = false;

  @override
  void didUpdateWidget(_Rejoindre ancien) {
    super.didUpdateWidget(ancien);
    if (widget.attente == null) _attenteDite = false;
  }

  void _appui() {
    final String? attente = widget.attente;
    if (attente == null) {
      widget.onRejoindre();
      return;
    }
    setState(() => _attenteDite = true);
    signalerManque(context, attente);
  }

  @override
  Widget build(BuildContext context) {
    final String? attente = widget.attente;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ActionPrincipale(
          libelle: widget.essai
              ? t.avantSalle.essayerBouton
              : LibellesGroupe.rejoindre,
          onPress: _appui,
        ),
        if (_attenteDite && attente != null) ...<Widget>[
          Ecart.vSm,
          Semantics(
            liveRegion: true,
            child: Text(
              attente,
              key: const ValueKey<String>('carte-groupe-attente-entree'),
              style: AppPalette.of(context).inkMuted.applyTo(
                Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
        if (widget.refus case final String refus
            when attente == null) ...<Widget>[
          Ecart.vSm,
          Semantics(
            liveRegion: true,
            child: Text(
              refus,
              key: CarteGroupe.cleRefus,
              style: AppPalette.of(context).inkAlert.applyTo(
                Theme.of(context).textTheme.bodyMedium ?? const TextStyle(),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Le nom du groupe, son repere de couleur et sa capacite reelle.
class _Entete extends StatelessWidget {
  const _Entete({required this.groupe});

  final GroupSummaryVM groupe;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final TextStyle styleNom = textes.titleMedium ?? const TextStyle();
    final TextStyle styleCapacite = textes.labelLarge ?? const TextStyle();
    final String capacite = LibellesGroupe.capacite(
      membres: groupe.nombreMembres,
      seuil: groupe.seuilMax,
    );

    final Widget nom = Text(groupe.libelle, style: styleNom);
    // `4 / 5` ou `3 / 4` : jamais un plafond ecrit dans cet ecran. La
    // phrase complete est reservee aux technologies d'assistance, qui
    // liraient « quatre barre oblique cinq » sans elle.
    final Widget valeur = Semantics(
      label: LibellesGroupe.capacitePhrase(
        membres: groupe.nombreMembres,
        seuil: groupe.seuilMax,
      ),
      child: ExcludeSemantics(child: Text(capacite, style: styleCapacite)),
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints contraintes) {
        // La capacite reste a cote du nom tant que le mot le plus long du nom y
        // tient entier ; sinon (320 px, texte x2, « 4 من 5 ») elle passe sous
        // le nom, et aucun mot n'est coupe.
        final TextScaler echelle = MediaQuery.textScalerOf(context);
        final TextDirection sens = Directionality.of(context);
        double largeur(String texte, TextStyle style) {
          final TextPainter mesure = TextPainter(
            text: TextSpan(text: texte, style: style),
            textDirection: sens,
            textScaler: echelle,
            maxLines: 1,
          )..layout();
          final double l = mesure.width;
          mesure.dispose();
          return l;
        }

        final double motLePlusLong = groupe.libelle
            .split(RegExp(r'\s+'))
            .map((String mot) => largeur(mot, styleNom))
            .fold(0, (double a, double b) => a > b ? a : b);
        final bool aCote =
            AppSpacing.xs +
                2 * AppSpacing.md +
                motLePlusLong +
                largeur(capacite, styleCapacite) <=
            contraintes.maxWidth;

        final Widget ligneNom = Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            // Pastille ronde de 8 (jamais une barre) ; 8 + 8 = 16, la place
            // de l'ancien liseré : le nom ne bouge pas.
            PastilleGroupe(jeton: groupe.couleurJeton),
            Ecart.hSm,
            Expanded(child: nom),
            if (aCote) ...<Widget>[Ecart.hMd, valeur],
          ],
        );
        if (aCote) return ligneNom;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ligneNom,
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.xs + AppSpacing.md,
              ),
              child: valeur,
            ),
          ],
        );
      },
    );
  }
}

/// La photo, le titre, le nom, le cours et le niveau.
class _Enseignant extends StatelessWidget {
  const _Enseignant({required this.groupe, this.urlPhotoEnseignant});

  final GroupSummaryVM groupe;
  final String? urlPhotoEnseignant;

  @override
  Widget build(BuildContext context) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final EnseignantVM enseignant = groupe.enseignant;
    final String coursEtNiveau = LibellesGroupe.coursEtNiveau(
      cours: groupe.nomCours,
      niveau: groupe.niveauHumain,
    );

    // Couple avatar + nom du composant partage, nom et une ligne de role (cours
    // et niveau) ; les etats se lisent dessous.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AvatarNom.enLigne(
          prenom: enseignant.nomAffichage,
          nom: LibellesGroupe.enseignantNomme(enseignant),
          role: coursEtNiveau.isEmpty ? null : coursEtNiveau,
          ecart: AppSpacing.lg,
          styleNom: textes.titleSmall,
          styleRole: palette.inkMuted.applyTo(
            textes.bodySmall ?? const TextStyle(),
          ),
          // L'image et « Photo a fournir » viennent de la source unique, par
          // l'id de l'enseignant ; aucune URL copiee.
          avatar: PhotoEnseignant(enseignant: enseignant),
        ),
        pastillePhotoAFournir(enseignant, avant: Ecart.vSm),
        if (groupe.complet) ...<Widget>[
          Ecart.vSm,
          StatusPill(libelle: LibellesGroupe.complet, ton: TonEtat.neutre),
        ],
      ],
    );
  }
}

/// Le jour, la date, l'heure, la duree et le compte a rebours.
class _ProchaineSeance extends ConsumerWidget {
  const _ProchaineSeance({required this.groupe, required this.horloge});

  final GroupSummaryVM groupe;
  final SessionClockVM horloge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TextTheme textes = Theme.of(context).textTheme;
    final AppPalette palette = AppPalette.of(context);
    final OccurrenceSeance occurrence = groupe.prochaineSeance!;
    // La meme verite que l'accueil : « En direct » quand le serveur dit
    // l'enseignant en classe, sinon « C'est l'heure ».
    final bool enseignantEnClasse = enseignantLuEnClasse(
      ref,
      horloge.phase == PhaseSeance.enCours ? occurrence.sessionId : null,
    );
    final HorlogeAffichee mienne = horloge.horlogeUtilisateur;

    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Une seance en cours se reconnait au premier coup d'oeil ; la ligne
          // d'etat garde le temps restant.
          if (horloge.enDirect) ...<Widget>[
            PastilleEtatSeance(
              etat: EtatPastilleSeance.enDirect,
              libelle:
                  horloge.phase == PhaseSeance.enCours && !enseignantEnClasse
                  ? t.etat.cestLHeure
                  : null,
            ),
            Ecart.vSm,
          ],
          Text(
            LibellesGroupe.prochainCours,
            style: palette.inkMuted.applyTo(
              textes.labelSmall ?? const TextStyle(),
            ),
          ),
          Ecart.vXs,
          // La date et l'heure arrivent **deja rendues** : aucun widget du
          // Teaching Core ne convertit un fuseau.
          Text(
            mienne.dateLocaleRendue,
            style: textes.titleSmall ?? const TextStyle(),
          ),
          Ecart.vXs,
          // FUSEAUX : la sienne, puis celle de chaque interlocuteur (une
          // lecture par classe).
          HeureDouble(
            groupeId: groupe.groupeId,
            instantUtc: horloge.debutUtc,
            moi: mienne,
            classe: horloge.horlogeContrepartie,
          ),
          Ecart.vXs,
          Text(
            LibellesGroupe.joindre(
              LibellesGroupe.dureeCarte(occurrence.duree),
              LibellesGroupe.ligneEtat(
                horloge,
                enseignantEnClasse: enseignantEnClasse,
              ),
            ),
            style: palette.inkMuted.applyTo(
              textes.bodySmall ?? const TextStyle(),
            ),
          ),
        ],
      ),
    );
  }
}
