// C6-CHARGEMENT, revue finale du 04/12/2026 (arbitrage du pilote, point 3) :
// l'ouverture HTML ne dit « erreur au demarrage » que si aucune image
// n'arrive ATTENTE_ERREUR_CODE apres `runApp` (signale par Dart), ou, sans ce
// signal, apres un plafond strictement superieur a AppDelais.demarrageMax ;
// et « Reessayer » ou « Recharger » ne rechargent jamais une adresse qui porte
// un lien de connexion deja consomme.
//
// Le vrai code de `web/index.html` est extrait et rejoue sous Node, avec une
// horloge et une adresse simulees, quand Node 18 ou plus est present.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rewayah_academy/core/theme/app_delais.dart';

String _bloc(String page, String debut, String fin) {
  final int i = page.indexOf(debut);
  expect(i, greaterThanOrEqualTo(0), reason: debut);
  final int j = page.indexOf(fin, i);
  expect(j, greaterThan(i), reason: fin);
  return page.substring(i, j + fin.length);
}

Future<bool> _nodePresent() async {
  try {
    final ProcessResult v = await Process.run('node', <String>['--version']);
    final int majeure =
        int.tryParse(
          RegExp(r'v(\d+)').firstMatch('${v.stdout}')?.group(1) ?? '',
        ) ??
        0;
    return majeure >= 18;
  } on ProcessException {
    return false;
  }
}

Future<Map<String, Object?>> _rejouer(String script) async {
  final Directory dossier = await Directory.systemTemp.createTemp('ouv');
  addTearDown(() => dossier.delete(recursive: true));
  final File f = File('${dossier.path}/s.js')..writeAsStringSync(script);
  final ProcessResult r = await Process.run('node', <String>[f.path]);
  expect(r.exitCode, 0, reason: '${r.stdout}\n${r.stderr}');
  return jsonDecode('${r.stdout}'.trim().split('\n').last)
      as Map<String, Object?>;
}

void main() {
  final String page = File('web/index.html').readAsStringSync();

  test('les constantes : 8 s apres runApp, un plafond au-dela de '
      'demarrageMax avec sa marge ; le meme nom de rappel des deux cotes', () {
    final int attente = int.parse(
      RegExp(r'var ATTENTE_ERREUR_CODE = (\d+);').firstMatch(page)!.group(1)!,
    );
    final int plafond = int.parse(
      RegExp(r'var PLAFOND_ERREUR_CODE = (\d+);').firstMatch(page)!.group(1)!,
    );
    expect(attente, 8000);
    // Au moins 10 s de marge au-dela du plus long appel du demarrage.
    expect(
      plafond,
      greaterThanOrEqualTo(AppDelais.demarrageMax.inMilliseconds + 10000),
    );
    expect(
      File('lib/core/vivant/entree/signal_lancement_web.dart')
          .readAsStringSync(),
      contains("@JS('window.rewayahLancement')"),
    );
    expect(page, contains('window.rewayahLancement = function () {'));
    // Chaque `runApp` du demarrage passe par le signal.
    final String main = File('lib/main.dart').readAsStringSync();
    expect(
      RegExp(r'^\s+runApp\(', multiLine: true).allMatches(main).length,
      1,
      reason: 'un seul runApp, dans _lancer',
    );
    expect(main, contains('signalerLancement();\n  runApp(app);'));
    // Les deux boutons de l'ouverture retirent le lien avant de recharger.
    expect(
      page,
      contains(
        "getElementById('ouverture-reessayer').addEventListener('click', "
        'rechargerSansLien);',
      ),
    );
    expect(
      page,
      contains(
        "getElementById('ouverture-recharger').addEventListener('click', "
        'rechargerSansLien);',
      ),
    );
  });

  test(
    'erreur du code pendant l attente de Supabase : aucun echec avant '
    'runApp ; echec 8 s apres runApp sans image ; plafond sans runApp',
    () async {
      if (!await _nodePresent()) {
        markTestSkipped('Node absent : harnais non rejoue ici.');
        return;
      }
      final String bloc = _bloc(page, 'var ATTENTE_ERREUR_CODE', '}, true);');
      final String script =
          '''
let maintenant = 0;
let minuteries = [];
function setTimeout(f, ms) { minuteries.push({ t: maintenant + ms, f }); }
function avancer(ms) {
  const fin = maintenant + ms;
  for (;;) {
    minuteries.sort((a, b) => a.t - b.t);
    const m = minuteries[0];
    if (!m || m.t > fin) break;
    minuteries.shift();
    maintenant = m.t;
    m.f();
  }
  maintenant = fin;
}
function scenario(lancement, image) {
  maintenant = 0; minuteries = [];
  const ecoute = {};
  const window = { addEventListener(n, f) { ecoute[n] = f; } };
  const etat = { echec: false, premiereImage: false, cause: null,
    echouer(c) { if (etat.echec || etat.premiereImage) return;
      etat.echec = true; etat.cause = c; etat.quand = maintenant; } };
  $bloc
  ecoute.error({ filename: 'https://app.example/main.dart.js' });
  const res = {};
  if (lancement !== null) { avancer(lancement); window.rewayahLancement(); }
  if (image !== null) { avancer(image - maintenant); etat.premiereImage = true; }
  avancer(60000);
  return { echec: etat.echec, quand: etat.quand ?? null };
}
console.log(JSON.stringify({
  // L'echange du code dure 9,5 s, puis runApp et l'image : aucun echec.
  lent: scenario(9500, 9600),
  // runApp a 9,5 s, aucune image : echec 8 s apres runApp.
  sansImage: scenario(9500, null),
  // Le code s'arrete avant runApp : echec au plafond.
  sansLancement: scenario(null, null),
}));
''';
      final Map<String, Object?> r = await _rejouer(script);
      expect(r['lent'], <String, Object?>{'echec': false, 'quand': null});
      expect(r['sansImage'], <String, Object?>{'echec': true, 'quand': 17500});
      final Map<String, Object?> sans =
          r['sansLancement']! as Map<String, Object?>;
      expect(sans['echec'], isTrue);
      expect(
        sans['quand']! as int,
        greaterThan(AppDelais.demarrageMax.inMilliseconds),
      );
    },
  );

  test('« Reessayer » : le lien de connexion consomme est retire de '
      'l adresse, l invitation garde son code', () async {
    if (!await _nodePresent()) {
      markTestSkipped('Node absent : harnais non rejoue ici.');
      return;
    }
    final String fonction = _bloc(
      page,
      'function rechargerSansLien() {',
      '        location.reload();\n      }',
    );
    final String script =
        '''
function essai(href) {
  let adresse = href; let recharge = false;
  const window = {
    get location() { return { href: adresse }; },
    history: { state: null, replaceState(_, __, u) { adresse = u; } },
  };
  const location = { reload() { recharge = true; } };
  $fonction
  rechargerSansLien();
  return { adresse, recharge };
}
console.log(JSON.stringify({
  pkce: essai('https://app.example/connexion?code=abc&mode=connexion'),
  jeton: essai('https://app.example/connexion?token_hash=x&type=magiclink'),
  implicite: essai('https://app.example/accueil#access_token=x&refresh_token=y'),
  echec: essai('https://app.example/connexion?error=a&error_code=b&error_description=c'),
  invitation: essai('https://app.example/connexion?mode=creer&invitation=1&code=INV'),
  simple: essai('https://app.example/accueil'),
}));
''';
    final Map<String, Object?> r = await _rejouer(script);
    Map<String, Object?> v(String k) => r[k]! as Map<String, Object?>;
    for (final String k in r.keys) {
      expect(v(k)['recharge'], isTrue, reason: k);
    }
    expect(
      v('pkce')['adresse'],
      'https://app.example/connexion?mode=connexion',
    );
    expect(v('jeton')['adresse'], 'https://app.example/connexion');
    expect(v('implicite')['adresse'], 'https://app.example/accueil');
    expect(v('echec')['adresse'], 'https://app.example/connexion');
    expect(
      v('invitation')['adresse'],
      'https://app.example/connexion?mode=creer&invitation=1&code=INV',
    );
    expect(v('simple')['adresse'], 'https://app.example/accueil');
  });

  test('attente longue (30 s) : « Verifiez votre connexion » seulement '
      'hors ligne, sinon une phrase neutre, en fr, en et ar', () async {
    if (!await _nodePresent()) {
      markTestSkipped('Node absent : harnais non rejoue ici.');
      return;
    }
    final String bloc = _bloc(page, '      var L = arabe ? {', '      };\n');
    final String fonction = _bloc(
      page,
      'function direLent() {',
      'L.horsLigne : L.neutre;\n      }',
    );
    final String script =
        '''
function essai(langue, enLigne) {
  const arabe = langue === 'ar';
  const span = { textContent: '' };
  const document = { getElementById() { return span; } };
  const navigator = { onLine: enLigne };
  $bloc
  $fonction
  direLent();
  return span.textContent;
}
const r = {};
for (const l of ['fr', 'en', 'ar']) {
  r[l + '-en-ligne'] = essai(l, true);
  r[l + '-hors-ligne'] = essai(l, false);
}
console.log(JSON.stringify(r));
''';
    final Map<String, Object?> r = await _rejouer(script);
    expect(r['fr-en-ligne'], 'Rechargez la page pour relancer le chargement.');
    expect(
      r['fr-hors-ligne'],
      'Vérifiez votre connexion, puis rechargez la page.',
    );
    expect(r['en-en-ligne'], 'Reload the page to start loading again.');
    expect(r['en-hors-ligne'], 'Check your connection, then reload the page.');
    expect(r['ar-en-ligne'], 'أعد تحميل الصفحة ليبدأ التحميل من جديد.');
    expect(r['ar-hors-ligne'], 'تحقّق من اتصالك ثم أعد تحميل الصفحة.');
    // Avant tout script, le HTML porte deja la phrase neutre.
    expect(
      page,
      contains(
        'id="ouverture-lent-phrase" data-ar="أعد تحميل الصفحة ليبدأ '
        'التحميل من جديد." data-en="Reload the page to start loading again.">'
        'Rechargez la page pour relancer le chargement.</span>',
      ),
    );
    expect(
      page,
      contains(
        "          direLent();\n          ouverture.classList.add('lent');",
      ),
    );
  });
}
