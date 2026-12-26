// Une image comme un navigateur la rend. Le moteur web enchaine la mise en page
// aux animations sans laisser passer ce qu'elles viennent d'annoncer : une
// animation achevee ne le dit qu'une fois l'image finie. `tester.pump` imite
// l'application native, ou elle le dit avant la mise en page ; il ne voit donc
// pas ce qui se perd entre les deux.

import 'package:flutter_test/flutter_test.dart';

/// Attend [duree], puis rend l'image demandee, s'il y en a une.
Future<void> imageDuNavigateur(WidgetTester tester, Duration duree) async {
  final TestWidgetsFlutterBinding moteur = tester.binding;
  await moteur.delayed(duree);
  if (moteur.hasScheduledFrame) {
    moteur
      ..handleBeginFrame(
        Duration(microseconds: moteur.clock.now().microsecondsSinceEpoch),
      )
      ..handleDrawFrame();
  }
  await tester.idle();
}
