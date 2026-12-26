// Echanges : la troisieme destination de la coquille controleur (C13). La liste
// des fils, un par mission (C17), puis le fil ouvert : contexte de la visite
// epingle en haut, messages, champ de reponse et envoi honnete (composant
// generique `FilDiscussion`).
//
// Aucun serveur (K-28) : le port par defaut echoue, la demonstration le
// remplace. Titre d'un fil : « {Classe} · {date de la mission} », jamais un nom
// de personne (UX_REVIEW_08 question 7).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/gestion_eleves/page_curseur.dart';
import '../../core/i18n/dates_appareil.dart';
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
import '../../core/router/retour_bureau.dart' show sansEntreeNouvelle;
import '../../core/router/routes.dart';
import '../../core/tc_horloge/mon_horloge.dart';
import '../../core/theme/app_delais.dart';
import '../../core/theme/app_gabarit.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/bloc_asynchrone.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/entete_page.dart' show EnteteCompact;
import '../../core/widgets/fil_discussion.dart';
import '../../core/widgets/groupe_reglages.dart';
import '../../core/widgets/ligne_cle_valeur.dart';
import '../../core/widgets/liste_par_pages.dart';
import '../../core/widgets/liste_sous_detail.dart';
import '../../core/widgets/marque_staff.dart';
import '../../core/widgets/page_conversation_plein_ecran.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../com_messages/fil_libre.dart';
import 'echanges_controleur.dart';

/// Le titre humain d'un fil : la Classe et la date de la mission.
String titreFilEchange(ResumeFilEchange fil) => t.controleur.echanges.titreFil(
  classe: fil.classe,
  date: dateAnneeAuBesoin(chezMoi(fil.debutMission)),
);

/// La page Echanges du controleur : la liste des fils, ou le fil ouvert.
class EchangesControleurPage extends ConsumerStatefulWidget {
  /// Cree la page ; [missionOuverte] ouvre directement le fil de cette mission.
  const EchangesControleurPage({super.key, this.missionOuverte});

  /// La mission dont le fil s'ouvre a l'arrivee, ou nulle pour la liste.
  final String? missionOuverte;

  /// Le contexte de la visite en une phrase.
  static const Key contexteCompactKey = ValueKey<String>(
    'echanges-contexte-compact',
  );

  @override
  ConsumerState<EchangesControleurPage> createState() =>
      _EchangesControleurPageState();
}

class _EchangesControleurPageState
    extends ConsumerState<EchangesControleurPage> {
  String? _mission;
  AsyncValue<FilEchange> _fil = const AsyncValue<FilEchange>.loading();

  PortEchanges get _port => ref.read(portEchangesProvider);

  @override
  void initState() {
    super.initState();
    if (widget.missionOuverte case final String m) unawaited(_ouvrir(m));
  }

  /// L'onglet garde cette page : une autre adresse ouvre son fil, et une adresse
  /// sans fil referme celui de l'adresse d'avant.
  @override
  void didUpdateWidget(EchangesControleurPage ancienne) {
    super.didUpdateWidget(ancienne);
    final String? mission = widget.missionOuverte;
    if (mission == ancienne.missionOuverte) return;
    if (mission != null) {
      unawaited(_ouvrir(mission));
    } else if (_mission == ancienne.missionOuverte) {
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (mounted) _fermer();
      });
    }
  }

  Future<void> _ouvrir(String missionId) async {
    setState(() {
      _mission = missionId;
      _fil = const AsyncValue<FilEchange>.loading();
    });
    final AsyncValue<FilEchange> v = await AsyncValue.guard(
      () => _port.filDeMission(missionId),
    );
    if (mounted && _mission == missionId) setState(() => _fil = v);
  }

  /// Un message envoye change l'etat du fil et sa place : la liste se relit.
  /// L'adresse qui disait ce fil ne le dit plus.
  void _fermer() {
    setState(() => _mission = null);
    ref.invalidate(filsControleurProvider);
    if (widget.missionOuverte == null) return;
    sansEntreeNouvelle(
      context,
      () => GoRouter.maybeOf(context)?.go(Routes.controleurEchanges),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(monHorlogeProvider);
    final String? mission = _mission;
    return ListeSousDetail(
      onRetour: _fermer,
      liste: _vueListe(),
      detail: mission == null ? null : _vueFil(mission),
      detailParAdresse: mission == widget.missionOuverte,
    );
  }

  Widget _vueListe() {
    final e = t.controleur.echanges;
    return PageShell(
      titre: e.titre,
      child: _borne(
        ListeParPages<PageCurseur<ResumeFilEchange>>(
          lecture: filsControleurProvider.call,
          squelette: const Skeleton.liste(),
          titreEchec: e.echecListe,
          vide: EmptyState(
            message: e.vide,
            icone: AppIcons.discussion,
            registre: RegistreVide.subi,
          ),
          construire: (PageCurseur<ResumeFilEchange> page) => GroupeReglages(
            lignes: <LigneRubrique>[
              for (final ResumeFilEchange f in page.lignes)
                LigneRubrique(
                  icone: AppIcons.discussion,
                  libelle: titreFilEchange(f),
                  legende: e.derniereActivite(
                    date: dateAnneeAuBesoin(chezMoi(f.derniereActivite)),
                  ),
                  marque: _pastille(f.etat),
                  onPress: () => _ouvrir(f.missionId),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _vueFil(String mission) {
    final e = t.controleur.echanges;
    final FilEchange? fil = _fil.value;
    // Au telephone, la conversation est une page a elle (la barre compacte et
    // le fil du composant partage, comme Messages).
    final bool pleinEcran =
        fil != null && AppGabarit.de(context) == Gabarit.mobile;
    final Widget corps = _borne(
      BlocAsynchrone<FilEchange>(
        valeur: _fil,
        squelette: const Skeleton.texte(),
        onReessayer: () => _ouvrir(mission),
        construire: (FilEchange f) => FilLibre(
          cleFil: ValueKey<String>('fil-${f.id}'),
          avecBarre: pleinEcran,
          titre: titreFilEchange(f),
          ligne: e.contexteCompact(heure: heureChezMoi(f.debutMission)),
          onRetour: _fermer,
          messages: <MessageFil>[
            for (final MessageEchange m in f.messages)
              MessageFil(
                id: m.id,
                auteur: switch (m.auteur) {
                  AuteurEchange.controleur => e.auteurVous,
                  // #Ra_staff.
                  AuteurEchange.administration => MarqueStaff.designation,
                },
                texte: m.texte,
                // Meme cle que l'Historique (revue CT-R m9).
                horodatage: t.controleur.historique.dateHeure(
                  date: dateAnneeAuBesoin(chezMoi(m.date)),
                  heure: heureChezMoi(m.date),
                ),
                deSoi: m.auteur == AuteurEchange.controleur,
              ),
          ],
          textes: TextesFilDiscussion(
            aideChamp: e.champ,
            libelleChamp: e.champLibelle,
            envoyer: e.envoyer,
            champVide: e.champVide,
            enCours: e.enCours,
            envoye: e.envoye,
            echec: e.echec,
            reessayer: e.reessayer,
            auteurSoi: e.auteurVous,
            annonce: (String auteur, String texte) =>
                e.nouveauMessage(deAuteur: deDevant(auteur), texte: texte),
          ),
          // Serveur muet : le message passe « non envoye », avec un nouvel
          // essai, au lieu de rester « en cours ».
          onEnvoyer: (String texte) =>
              _port.envoyer(f.id, texte).timeout(AppDelais.requeteMax),
        ),
      ),
    );
    if (pleinEcran) return PageConversationPleinEcran(child: corps);
    return PageShell(
      titre: fil == null ? e.titre : titreFilEchange(fil),
      onRetour: _fermer,
      defilante: false,
      entete: fil == null ? null : _borne(_ContexteEpingle(fil: fil)),
      child: corps,
    );
  }

  /// Largeur de lecture sur ordinateur : un fil ne s'etire pas (K-42).
  static Widget _borne(Widget enfant) => Align(
    alignment: AlignmentDirectional.topStart,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppPage.largeurLecture),
      child: enfant,
    ),
  );

  static Widget _pastille(EtatFilEchange etat) => switch (etat) {
    EtatFilEchange.reponseRecue => StatusPill(
      libelle: t.controleur.echanges.reponseRecue,
      // Couleur neutre.
      ton: TonEtat.neutre,
    ),
    EtatFilEchange.enAttente => StatusPill(
      libelle: t.controleur.echanges.enAttente,
      ton: TonEtat.neutre,
    ),
  };
}

/// Le contexte de la visite, joint automatiquement et non modifiable : Classe,
/// date, heure.
class _ContexteEpingle extends StatelessWidget {
  const _ContexteEpingle({required this.fil});

  final FilEchange fil;

  @override
  Widget build(BuildContext context) {
    final e = t.controleur.echanges;
    final AppPalette palette = AppPalette.of(context);
    final TextTheme textes = Theme.of(context).textTheme;
    final Widget titre = Text(
      e.contexte,
      style: palette.inkMuted.applyTo(textes.labelLarge ?? const TextStyle()),
    );
    // En-tete compact (`EnteteCompact`, meme seuil que le titre). A texte
    // agrandi ou sur une vue basse, les trois lignes cle / valeur poussaient le
    // fil et sa saisie hors de l'ecran (320 en texte double : la page entiere
    // n'etait qu'en-tete). Le titre du fil dit deja la Classe et la date : le
    // contexte ne les redit pas, il tient en une phrase qui dit ce qu'il ajoute
    // (l'heure) et qu'il est joint.
    if (EnteteCompact.actif(context)) {
      return Semantics(
        key: EchangesControleurPage.contexteCompactKey,
        container: true,
        child: Text(
          e.contexteCompact(heure: heureChezMoi(fil.debutMission)),
          style: palette.inkMuted.applyTo(
            textes.bodyMedium ?? const TextStyle(),
          ),
        ),
      );
    }
    return Semantics(
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          titre,
          Ecart.vSm,
          LigneCleValeur(cle: e.cleClasse, valeur: fil.classe),
          LigneCleValeur(
            cle: e.cleDate,
            valeur: dateAnneeAuBesoin(chezMoi(fil.debutMission)),
          ),
          LigneCleValeur(
            cle: e.cleHeure,
            valeur: heureChezMoi(fil.debutMission),
            chiffres: true,
          ),
        ],
      ),
    );
  }
}
