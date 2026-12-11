// INSCRIPTION-MESURE : « connexion reussie » est notee quand une personne sans
// session en ouvre une (ou arrive sans profil apres le rechargement du lien du
// courriel), jamais quand un compte etabli rouvre l'application.

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/domain/enums.dart';
import 'package:rewayah_academy/core/mesure/entonnoir.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/session/source_session.dart';

class _Source implements SourceSession {
  _Source(this.flux);

  final StreamController<SessionState> flux;

  @override
  Stream<SessionState> etats() => flux.stream;

  @override
  Future<void> rafraichir() async {}
}

class _Note implements PortEntonnoir {
  final List<String> etapes = <String>[];

  @override
  void noter(String etape) => etapes.add(etape);
}

const SessionState _sansProfil = SessionState(
  resolue: true,
  profileId: 'compte-1',
  lectureProfil: LectureProfil.absente,
);

const SessionState _etabli = SessionState(
  resolue: true,
  profileId: 'compte-2',
  role: AppRole.guardian,
  accountStatus: AccountStatus.active,
  lectureProfil: LectureProfil.presente,
);

void main() {
  late StreamController<SessionState> flux;
  late ProviderContainer conteneur;
  late _Note note;

  Future<void> emettre(SessionState e) async {
    flux.add(e);
    await pumpEventQueue();
  }

  setUp(() {
    flux = StreamController<SessionState>.broadcast();
    note = _Note();
    conteneur = ProviderContainer(
      overrides: [
        sourceSessionProvider.overrideWithValue(_Source(flux)),
        portEntonnoirProvider.overrideWithValue(note),
      ],
    )..listen(sessionProvider, (_, _) {});
  });

  tearDown(() async {
    conteneur.dispose();
    await flux.close();
  });

  test('visiteur qui se connecte : la connexion est notee', () async {
    await emettre(const SessionState.deconnecte());
    expect(note.etapes, isEmpty);
    await emettre(_sansProfil);
    expect(note.etapes, <String>[EtapesEntonnoir.connexionReussie]);
  });

  test('arrivee sans profil apres rechargement : notee aussi', () async {
    await emettre(_sansProfil);
    expect(note.etapes, <String>[EtapesEntonnoir.connexionReussie]);
  });

  test('compte etabli qui rouvre l\'application : rien', () async {
    await emettre(_etabli);
    expect(note.etapes, isEmpty);
  });

  test('visiteur sans session : rien', () async {
    await emettre(const SessionState.deconnecte());
    expect(note.etapes, isEmpty);
  });
}
