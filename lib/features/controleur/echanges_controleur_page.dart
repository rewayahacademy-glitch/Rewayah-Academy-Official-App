// Echanges (CTR-04, CT-6) : la troisieme destination de la coquille
// controleur (C13). La liste des fils, un par mission (C17), puis le fil
// ouvert : contexte de la visite epingle en haut, messages, champ de reponse
// et envoi honnete (composant generique `FilDiscussion`).
//
// Aucun serveur (K-28) : le port par defaut echoue, la demonstration le
// remplace. Titre d'un fil : « {Classe} · {date de la mission} », jamais un
// nom de personne (UX_REVIEW_08 question 7).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/fraicheur/lectures_vivantes.dart' show RelitAuTirage;
import '../../core/i18n/elision.dart';
import '../../core/i18n/strings.g.dart';
import '../../core/icons/app_icons.dart';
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
import '../../core/widgets/marque_staff.dart';
import '../../core/widgets/page_conversation_plein_ecran.dart';
import '../../core/widgets/page_shell.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/status_pill.dart';
import '../accueil_famille/bloc_seance.dart' show dateDeLAppareil;
import '../com_messages/fil_libre.dart';
import 'echanges_controleur.dart';

/// Le titre humain d'un fil : la Classe et la date de la mission.
String titreFilEchange(FilEchange fil) => t.controleur.echanges.titreFil(
  classe: fil.classe,
  date: dateDeLAppareil(chezMoi(fil.debutMission)),
);

/// La page Echanges du controleur : la liste des fils, ou le fil ouvert.
class EchangesControleurPage extends ConsumerStatefulWidget {
  /// Cree la page ; [missionOuverte] ouvre directement le fil de cette
  /// mission (« Ecrire a l'administration », P-CTR-06).
  const EchangesControleurPage({super.key, this.missionOuverte});

  /// La mission dont le fil s'ouvre a l'arrivee, ou nulle pour la liste.
  final String? missionOuverte;

  /// Le contexte de la visite en une phrase (en-tete compact, SUPERPOS-1).
  static const Key contexteCompactKey = ValueKey<String>(
    'echanges-contexte-compact',
  );

  @override
  ConsumerState<EchangesControleurPage> createState() =>
      _EchangesControleurPageState();
}

class _EchangesControleurPageState extends ConsumerState<EchangesControleurPage>
    with RelitAuTirage {
  String? _mission;
  AsyncValue<List<FilEchange>> _liste =
      const AsyncValue<List<FilEchange>>.loading();
  AsyncValue<FilEchange> _fil = const AsyncValue<FilEchange>.loading();

  PortEchanges get _port => ref.read(portEchangesProvider);

  @override
  void initState() {
    super.initState();
    final String? m = widget.missionOuverte;
    if (m != null) {
      _ouvrir(m);
    } else {
      _chargerListe();
    }
  }

  @override
  void relireAuTirage() {
    if (_mission == null) unawaited(_chargerListe(silencieux: true));
  }

  /// [silencieux] : la liste deja lue reste affichee, un echec la garde.
  Future<void> _chargerListe({bool silencieux = false}) async {
    if (!silencieux) {
      setState(() => _liste = const AsyncValue<List<FilEchange>>.loading());
    }
    final AsyncValue<List<FilEchange>> v = await AsyncValue.guard(_port.fils);
    if (!mounted || (silencieux && v.hasError && _liste.hasValue)) return;
    setState(() => _liste = v);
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

  void _fermer() {
    setState(() => _mission = null);
    _chargerListe();
  }

  @override
  Widget build(BuildContext context) {
    // HEURES-PROFIL H2 (12/11/2026) : la page ecoute le fuseau du profil ;
    // quand il arrive apres son premier rendu, ses heures se redessinent.
    ref.watch(monHorlogeProvider);
    final String? mission = _mission;
    return mission == null ? _vueListe() : _vueFil(mission);
  }

  Widget _vueListe() {
    final e = t.controleur.echanges;
    return PageShell(
      titre: e.titre,
      child: _borne(
        BlocAsynchrone<List<FilEchange>>(
          valeur: _liste,
          squelette: const Skeleton.liste(),
          onReessayer: _chargerListe,
          estVide: (List<FilEchange> fils) => fils.isEmpty,
          vide: EmptyState(
            message: e.vide,
            icone: AppIcons.discussion,
            registre: RegistreVide.subi,
          ),
          construire: (List<FilEchange> fils) => GroupeReglages(
            lignes: <LigneRubrique>[
              for (final FilEchange f in fils)
                LigneRubrique(
                  icone: AppIcons.discussion,
                  libelle: titreFilEchange(f),
                  legende: e.derniereActivite(
                    date: dateDeLAppareil(chezMoi(f.derniereActivite)),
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
    // CONVERSATIONS-PARTOUT : au telephone, la conversation est une page a elle
    // (la barre compacte et le fil du composant partage, comme Messages).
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
                  // #Ra_staff (directeur, 14/11/2026).
                  AuteurEchange.administration => MarqueStaff.designation,
                },
                texte: m.texte,
                // Meme cle que l'Historique (revue CT-R m9).
                horodatage: t.controleur.historique.dateHeure(
                  date: dateDeLAppareil(chezMoi(m.date)),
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
          // Serveur muet : le message passe « non envoye », avec un
          // nouvel essai, au lieu de rester « en cours » (CTRL-DELAI-1).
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
      // Couleur neutre (decision du directeur C8 = a, 27/09).
      ton: TonEtat.neutre,
    ),
    EtatFilEchange.enAttente => StatusPill(
      libelle: t.controleur.echanges.enAttente,
      ton: TonEtat.neutre,
    ),
  };
}

/// Le contexte de la visite, joint automatiquement et non modifiable
/// (P-CTR-06, W-337) : Classe, date, heure.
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
    // SUPERPOS-1 : en-tete compact (`EnteteCompact`, meme seuil que le
    // titre). A texte agrandi ou sur une vue basse, les trois lignes cle /
    // valeur poussaient le fil et sa saisie hors de l'ecran (320 en texte
    // double : la page entiere n'etait qu'en-tete). Le titre du fil dit deja
    // la Classe et la date : le contexte ne les redit pas, il tient en une
    // phrase qui dit ce qu'il ajoute (l'heure) et qu'il est joint.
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
            valeur: dateDeLAppareil(chezMoi(fil.debutMission)),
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
