// En salle, un verset choisi part avec la page qui le montre, et une page
// partagee dit le premier verset qu'elle montre (pilote, 25/12/2026 :
// « l'enseignant qui choisit 94:3 ouvre (ou partage) la page 596, ou ce verset
// n'est pas »). Le vrai service et les vrais fichiers du site : seuls la session
// et le moteur de la salle sont faux.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/reseau/service_reseau.dart';
import 'package:rewayah_academy/core/session/session_controleur.dart';
import 'package:rewayah_academy/core/session/session_state.dart';
import 'package:rewayah_academy/core/video/livekit_session_provider.dart';
import 'package:rewayah_academy/core/video/video_session_provider.dart';
import 'package:rewayah_academy/features/salle_enseignant/presentation_coran.dart';

import '../../support/livres_du_site.dart';
import '../../teaching_core/a/faux/faux_reseau.dart';
import '../../teaching_core/q/faux/faux_moteur_salle.dart';

class _Enseignant extends SessionControleur {
  @override
  SessionState build() =>
      const SessionState(resolue: true, profileId: 'enseignant');
}

void main() {
  servirLeTexteDuCoran();

  late FauxMoteurSalle moteur;
  late ProviderContainer salle;
  setUp(() {
    moteur = FauxMoteurSalle();
    salle = ProviderContainer(
      overrides: [
        serviceReseauProvider.overrideWithValue(const FauxServiceReseau()),
        sessionProvider.overrideWith(_Enseignant.new),
        moteurSalleProvider.overrideWithValue(moteur),
      ],
    );
  });
  tearDown(() => salle.dispose());

  /// Presente, puis lit ce qui est parti a la classe.
  Future<(int, int, int)> parti(
    Future<SortPresentation> Function(PresentateurCoran p) geste,
  ) async {
    final int avant = moteur.contenusEmis.length;
    expect(
      await geste(salle.read(presentateurCoranProvider)),
      SortPresentation.envoye,
    );
    expect(moteur.contenusEmis, hasLength(avant + 1));
    final ContenuPresente c = moteur.contenusEmis.last;
    return (c.page, c.sourate, c.verset);
  }

  // Sur ces six pages, une autre edition met ces versets sur la page d'a cote.
  test('le verset choisi part avec la page qui le montre', () async {
    for (final (int page, int sourate, int verset) in <(int, int, int)>[
      (120, 5, 77),
      (145, 6, 131),
      (583, 79, 16),
      (588, 83, 6),
      (597, 94, 3),
      (600, 100, 9),
    ]) {
      expect(
        await parti(
          (PresentateurCoran p) =>
              p.presenterVerset(sourate: sourate, verset: verset),
        ),
        (page, sourate, verset),
      );
    }
  });

  test(
    'la page partagee part avec le premier verset qu\'elle montre',
    () async {
      for (final (int page, int sourate, int verset) in <(int, int, int)>[
        (120, 5, 71),
        (145, 6, 131),
        (588, 83, 5),
        (597, 94, 3),
        (600, 100, 6),
      ]) {
        expect(await parti((PresentateurCoran p) => p.presenterPage(page)), (
          page,
          sourate,
          verset,
        ));
      }
    },
  );
}
