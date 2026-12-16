// ECRAN-CHARGEMENT-LOGO (directeur, 16/12/2026 : « j'ai bien dit RIEN SUR LE
// LOGO, oui, rien ») : la vraie page (web/index.html) dans Chromium, de 360 x
// 640 a 1440 x 900, en francais et en arabe, etats `premiere` et `meme` :
// Praxis et sa lumiere entierement sous le logo, 64 points au moins, la barre
// sous Praxis, la phrase sous la barre (test/web/ouverture_logo_seul_harnais.mjs).
// Saute sans Node 18 ou sans Playwright.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('la page : rien sur le logo, Praxis dessous (Chromium)', () async {
    ProcessResult version;
    try {
      version = await Process.run('node', <String>['--version']);
    } on ProcessException {
      markTestSkipped('Node absent : harnais non rejoue ici.');
      return;
    }
    final int majeure =
        int.tryParse(
          RegExp(r'v(\d+)').firstMatch('${version.stdout}')?.group(1) ?? '',
        ) ??
        0;
    if (majeure < 18) {
      markTestSkipped('Node $majeure : il faut 18 ou plus.');
      return;
    }
    final ProcessResult r = await Process.run('node', <String>[
      'test/web/ouverture_logo_seul_harnais.mjs',
    ]);
    expect(r.exitCode, 0, reason: '${r.stdout}\n${r.stderr}');
    if ('${r.stdout}'.contains('SANS PLAYWRIGHT')) {
      markTestSkipped('Playwright absent : harnais non rejoue ici.');
      return;
    }
    expect('${r.stdout}', contains('TOUT VERT'));
  }, timeout: const Timeout(Duration(minutes: 4)));
}
