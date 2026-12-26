// La page Messages des trois roles qui l'ouvrent sur tablette et sur ordinateur
// (famille, enseignant, direction), dans la vraie coquille et par le vrai
// routeur, avec les memes conversations : un nom long, un document, un document
// qui n'existe plus, une reponse. Personnes et textes inventes.

import 'dart:ui' show Size, TextDirection;

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/router/routes.dart';
import 'package:rewayah_academy/features/com_messages/port_messages_metier.dart';

import '../features/com_messages/support_messages.dart';
import '../router/support_routeur.dart';
import 'harnais.dart';

/// Les trois roles de la page Messages.
enum RoleMessages {
  /// Le parent d'un eleve.
  famille,

  /// L'enseignant d'une Classe.
  enseignant,

  /// La direction.
  direction;

  /// Le role de la session.
  AppRole get role => switch (this) {
    famille => AppRole.guardian,
    enseignant => AppRole.teacher,
    direction => AppRole.admin,
  };

  /// L'adresse de la liste.
  String get liste => switch (this) {
    famille => Routes.tuteurMessages,
    enseignant => Routes.enseignantMessages,
    direction => Routes.adminCommunicationsMessages,
  };

  /// L'adresse de la conversation [filMessagesParRole].
  String get fil => '$liste/$filMessagesParRole';

  /// Le nom qui s'affiche au-dessus de la conversation.
  Participant get interlocuteur => switch (this) {
    famille => const Participant(
      id: 'p-mariam',
      nomAffiche: 'Sayyida Mariam',
      fonction: 'Enseignante de la Classe',
    ),
    enseignant => const Participant(
      id: 'p-fatima',
      nomAffiche: 'Fatima',
      fonction: 'Parent de Yasmine',
    ),
    direction => const Participant(
      id: 'p-omar',
      nomAffiche: 'Omar Exemple',
      fonction: "Enseignant en cours d'inscription",
    ),
  };
}

/// La conversation ouverte.
const String filMessagesParRole = 'fil-1';

/// Le nom du document qui n'existe plus, dans la conversation ouverte.
const String documentDisparu = 'Fiche_ancienne.pdf';

/// Les noms des autres conversations de la liste.
const List<String> autresConversations = <String>[
  'Bilal Test',
  'Mariam-Yasmine Essai',
  'Amina Exemple',
];

/// Les enfants des familles de la liste ([messagesParRole]) : le serveur nomme une
/// famille par eux.
const List<String> enfantsDesFamilles = <String>[
  'Adam',
  'Abdurrahman, Mohamed-Amine, Yasmine',
  'Adam, Yasmine, Ilyes, Maryam, Omar',
];

const Participant _soi = Participant(
  id: 'soi',
  nomAffiche: 'Vous',
  estSoi: true,
);

PieceJointe _document(String nom, EtatPieceJointe etat) => PieceJointe(
  reference: ReferencePieceJointe('ref-$nom'),
  nom: nom,
  nature: NaturePieceJointe.document,
  typeLisible: 'PDF',
  tailleOctets: 245760,
  etat: etat,
  peutOuvrir: etat == EtatPieceJointe.envoyee,
);

FilMetier _conversation(RoleMessages role, {int anciens = 0}) {
  final Participant autre = role.interlocuteur;
  MessageCommunication message(
    int rang,
    Participant auteur,
    String texte, [
    List<PieceJointe> pieces = const <PieceJointe>[],
  ]) => MessageCommunication(
    id: 'm-$rang',
    auteur: auteur,
    texte: texte,
    envoyeLe: maintenantTest.subtract(Duration(minutes: 60 - rang * 5)),
    piecesJointes: pieces,
  );
  return FilMetier(
    id: filMessagesParRole,
    contexte: <ElementContexteFil>[
      ElementContexteFil(
        objet: ObjetLie(
          type: TypeObjetLie.classe,
          id: 'classe-1',
          libelle: 'Classe An-Nour',
        ),
        accessible: true,
      ),
    ],
    participants: <Participant>[_soi, autre],
    messages: <MessageCommunication>[
      for (int i = 1; i <= anciens; i++)
        message(
          i - anciens,
          i.isEven ? _soi : autre,
          'Message plus ancien, numéro $i.',
        ),
      message(1, autre, 'Bonjour, voici la fiche pour la séance de jeudi.', [
        _document('Lecture_page_3.pdf', EtatPieceJointe.envoyee),
      ]),
      message(2, _soi, 'Merci, nous la relisons ce soir.'),
      message(3, autre, "L'ancienne fiche ne sert plus.", [
        _document(documentDisparu, EtatPieceJointe.indisponible),
      ]),
    ],
    attention: IndicateurAttention.aucun,
    capacites: const <CapaciteFil>{CapaciteFil.ecrire},
  );
}

/// Les conversations de la liste, celle qui s'ouvre d'abord : trois messages,
/// et [anciens] avant eux. Avec [familles], celles d'[enfantsDesFamilles] la
/// suivent.
FauxMessagesMetier messagesParRole(
  RoleMessages role, {
  int anciens = 0,
  bool familles = false,
}) => FauxMessagesMetier(
  fils: <FilMetier>[
    _conversation(role, anciens: anciens),
    if (familles)
      for (final (int i, String enfants) in enfantsDesFamilles.indexed)
        filAvec(
          id: 'famille-$i',
          autre: Participant(
            id: 'foyer-$i',
            nomAffiche: 'Famille',
            fonction: enfants,
          ),
          objets: <ObjetLie>[
            ObjetLie(
              type: TypeObjetLie.classe,
              id: 'classe-famille-$i',
              libelle: 'Classe Al-Fajr',
            ),
          ],
          attention: IndicateurAttention(nonLus: i),
        ),
    for (final (int i, String nom) in autresConversations.indexed)
      filAvec(
        id: 'fil-${i + 2}',
        autre: Participant(id: 'p-$i', nomAffiche: nom),
        objets: <ObjetLie>[
          ObjetLie(
            type: TypeObjetLie.classe,
            id: 'classe-${i + 2}',
            libelle: 'Classe Al-Fajr',
          ),
        ],
        attention: IndicateurAttention(nonLus: i),
      ),
  ],
);

/// Monte la page Messages de [role] : la liste, ou la conversation si [ouverte].
Future<GoRouter> monterMessagesPour(
  WidgetTester tester,
  RoleMessages role, {
  required Size taille,
  bool ouverte = true,
  double echelle = 1,
  bool arabe = false,
  ThemeMode themeMode = ThemeMode.light,
  int anciens = 0,
  bool familles = false,
  InterfaceMode interface = InterfaceMode.standard,
  List<Override> surcharges = const <Override>[],
}) => monterRouteur(
  tester,
  ouverte ? role.fil : role.liste,
  source: FausseSourceSession(sessionActive(role.role)),
  taille: taille,
  echelle: echelle,
  direction: arabe ? TextDirection.rtl : null,
  themeMode: themeMode,
  interface: interface,
  surcharges: <Override>[
    portMessagesMetierProvider.overrideWithValue(
      messagesParRole(role, anciens: anciens, familles: familles),
    ),
    capaciteEcrireOuverteTest,
    ...surcharges,
  ],
);
