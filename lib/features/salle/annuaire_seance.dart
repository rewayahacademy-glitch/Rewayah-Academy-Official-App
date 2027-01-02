// L'annuaire de la seance (directeur, test en production du 26/10/2026,
// 09:15) : les participants s'affichaient sous une chaine technique, parce
// que le jeton LiveKit ne porte qu'une identite (le profil) et un role,
// aucun nom. L'annuaire associe cette identite a la personne que
// l'application connait deja, et donne le nom a afficher et la photo :
//
// - l'enseignant de la seance ([FicheEnseignantSeance] : profil, prenom,
//   titre, cle de photo), lue la ou le role de l'appelant le permet (sa
//   propre fiche pour l'enseignant, la fiche lue par la direction, la Classe
//   de la famille pour l'eleve et le tuteur) : « Sayyid Prenom » ou
//   « Sayyida Prenom », le prenom seul sans titre connu ;
// - les autres, par la presence de la seance (`PresenceParticipant` : profil,
//   prenom, role) : « Prenom » ;
// - les camarades de tout eleve, enfant compris, par sa Classe
//   (`camarades_classe_eleve`, et `participants_classe_eleve_adulte` pour
//   l'eleve adulte) : « Prenom », le prenom seul, jamais le nom de famille.
//   La decision est prise : directeur, 12/11/2026 (CAMARADES, journal
//   D-040) : « il faut que les autres eleves voient celui qui recite, au
//   moins une partie du nom, la photo, car ils partagent une salle ». Elle
//   remplace la regle du pilote du 04/11/2026 (PHOTOS-2b : un enfant ne
//   lisait aucun prenom de camarade). Deux camarades du meme prenom ne sont
//   pas departages ;
// - personne de connu : « Participant » chez l'enseignant et le controleur,
//   qui lisent la liste ; **aucun nom** chez l'eleve et le tuteur : la
//   vignette garde la photo ouverte par K-44 ou un cercle neutre ; jamais
//   l'identite. Le parent qui a ouvert la salle pour son enfant lit « Eleve »
//   sous un camarade : le serveur ne lui donne pas les prenoms.
//
// Pur : il ne lit que ce que `SallePage` a deja lu, n'ouvre aucun appel.

import '../../core/i18n/strings.g.dart';
import '../../core/presence/service_presence.dart';
import '../../core/tc_groupe/group_summary_vm.dart';
import '../../core/video/video_session_provider.dart';
import 'vue_salle.dart' show RoleSalle, estDirection, estStaff;

/// Une personne connue de la seance.
/// [nom] peut porter un titre, [prenom] jamais.
typedef PersonneSeance = ({
  String nom,
  String prenom,
  String? clePhotoEnseignant,
});

/// Un camarade de Classe connu par son identifiant de profil et son prenom.
typedef CamaradeSeance = ({String id, String prenom});

/// L'enseignant de la seance, tel que l'appelant peut le lire ; [titre] `null`
/// quand il n'est pas renseigne (jamais devine). [pays] : le pays de
/// l'enseignant, nul s'il n'est pas lisible ou si l'identite est masquee.
typedef FicheEnseignantSeance = ({
  String id,
  String prenom,
  TitreEnseignant? titre,
  String? clePhoto,
  String? pays,
});

/// L'annuaire d'une seance : l'identite LiveKit vers la personne.
class AnnuaireSeance {
  /// Compose l'annuaire depuis la presence lue et l'enseignant de la Classe.
  ///
  /// [camarades] : les prenoms de la Classe que l'appelant a le droit de lire ;
  /// la presence passe devant. [nommerLesInconnus] : vrai chez qui lit la liste
  /// des participants (enseignant, controleur), qui garde « Participant » ;
  /// faux ailleurs, ou l'inconnu reste sans nom. [nommerLesEleves] : vrai chez
  /// le parent qui a ouvert la salle, ou un eleve inconnu se lit « Eleve ».
  factory AnnuaireSeance({
    List<PresenceParticipant>? presence,
    FicheEnseignantSeance? enseignant,
    List<CamaradeSeance> camarades = const <CamaradeSeance>[],
    bool nommerLesInconnus = true,
    bool nommerLesEleves = false,
  }) {
    final Map<String, PersonneSeance> personnes = <String, PersonneSeance>{
      for (final CamaradeSeance c in camarades)
        if (c.id.isNotEmpty && c.prenom.trim().isNotEmpty)
          c.id: (
            nom: c.prenom.trim(),
            prenom: c.prenom.trim(),
            clePhotoEnseignant: null,
          ),
    };
    final Map<String, String> prenoms = <String, String>{};
    String? nomDeLEnseignant;
    String? prenomDeLEnseignant;
    String? paysDeLEnseignant;
    for (final PresenceParticipant ligne
        in presence ?? const <PresenceParticipant>[]) {
      if (ligne.profilId.isEmpty || ligne.prenom.isEmpty) continue;
      final bool estEnseignant =
          RoleSalle.depuis(ligne.role) == RoleSalle.enseignant;
      prenoms[ligne.profilId] = ligne.prenom;
      personnes[ligne.profilId] = (
        nom: estEnseignant
            ? nomEnseignant(ligne.prenom, enseignant?.titre)
            : ligne.prenom,
        prenom: ligne.prenom,
        clePhotoEnseignant: null,
      );
      if (estEnseignant) {
        nomDeLEnseignant = personnes[ligne.profilId]!.nom;
        prenomDeLEnseignant = ligne.prenom;
      }
    }
    final FicheEnseignantSeance? e = enseignant;
    if (e != null && e.id.isNotEmpty) {
      final String prenom = e.prenom.isNotEmpty
          ? e.prenom
          : (prenoms[e.id] ?? '');
      if (prenom.isNotEmpty) {
        personnes[e.id] = (
          nom: nomEnseignant(prenom, e.titre),
          prenom: prenom,
          clePhotoEnseignant: e.clePhoto,
        );
        nomDeLEnseignant = personnes[e.id]!.nom;
        prenomDeLEnseignant = prenom;
        paysDeLEnseignant = e.pays;
      }
    }
    return AnnuaireSeance._(
      personnes,
      nomDeLEnseignant,
      prenomDeLEnseignant,
      paysDeLEnseignant,
      nommerLesInconnus,
      nommerLesEleves,
    );
  }

  const AnnuaireSeance._(
    this._personnes,
    this.enseignant,
    this.prenomEnseignant,
    this.paysEnseignant,
    this._nommerLesInconnus,
    this._nommerLesEleves,
  );

  final bool _nommerLesInconnus;
  final bool _nommerLesEleves;

  /// Le pays de l'enseignant de la seance (DRAPEAUX), seulement quand son nom
  /// est connu ; `null` sinon.
  final String? paysEnseignant;

  final Map<String, PersonneSeance> _personnes;

  /// Le nom de l'enseignant de la seance (« Sayyida Amina »), meme avant
  /// son entree (« En attente de Sayyida Amina »), ou `null`.
  final String? enseignant;

  /// Son prenom seul, sans titre : la source de son initiale.
  final String? prenomEnseignant;

  /// « Sayyid Prenom » ou « Sayyida Prenom » ; le prenom seul sans titre.
  static String nomEnseignant(String prenom, TitreEnseignant? titre) =>
      switch (titre) {
        TitreEnseignant.sayyid => t.salle.seance.enseignantTitre(
          titre: t.tc.groupe.enseignant.sayyid,
          prenom: prenom,
        ),
        TitreEnseignant.sayyida => t.salle.seance.enseignantTitre(
          titre: t.tc.groupe.enseignant.sayyida,
          prenom: prenom,
        ),
        TitreEnseignant.direction => t.coursDirect.direction,
        null => prenom,
      };

  /// La personne derriere [identite], ou `null`.
  PersonneSeance? personne(String identite) => _personnes[identite];

  /// Le participant nomme : le nom de l'annuaire, sinon celui du jeton s'il
  /// en porte un qui n'est pas l'identite, sinon « Participant » chez qui
  /// lit la liste, et aucun nom ailleurs (PHOTOS-2b).
  ///
  /// RA-STAFF (14/11/2026) : une personne de la direction ([estStaff]) ne
  /// porte jamais son nom dans la salle, seulement [designationStaff]
  /// (« #Ra_staff », decision du pilote du 14/11 : aucun prenom). `null` :
  /// la designation n'est pas encore branchee, rien ne change.
  ParticipantSalle nommer(ParticipantSalle p, {String? designationStaff}) {
    // COURS EN DIRECT (directeur, 01/01/2027) : dans un cours, la direction
    // porte « Direction », qu'elle soit entree ou qu'elle le donne elle-meme.
    if (estDirection(p)) {
      final String nom = t.coursDirect.direction;
      return p.nomme(nom: nom, prenom: nom);
    }
    final String? staff = designationStaff;
    if (staff != null && estStaff(p.role)) {
      return p.nomme(nom: staff);
    }
    final PersonneSeance? connue = _personnes[p.identite];
    if (connue != null) {
      return p.nomme(
        nom: connue.nom,
        prenom: connue.prenom,
        clePhotoEnseignant: connue.clePhotoEnseignant,
      );
    }
    final bool nomDuJeton = p.nom.isNotEmpty && p.nom != p.identite;
    if (!nomDuJeton &&
        _nommerLesEleves &&
        RoleSalle.depuis(p.role) == RoleSalle.eleve) {
      // Aucun prenom : le cercle reste neutre.
      return p.nomme(nom: t.salle.roleEleve, prenom: '');
    }
    return p.nomme(
      nom: nomDuJeton
          ? p.nom
          : _nommerLesInconnus
          ? t.salle.participant
          : '',
    );
  }
}
