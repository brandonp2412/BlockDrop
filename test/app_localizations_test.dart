import 'package:block_drop/constants/game_constants.dart';
import 'package:block_drop/l10n/app_localizations.dart';
import 'package:block_drop/l10n/translations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Brazilian Portuguese uses the pt-BR locale', () {
    expect(
      AppLocalizations.supportedLocales,
      contains(const Locale('pt', 'BR')),
    );
  });

  test('European Portuguese uses the pt-PT locale and translations', () {
    expect(
      AppLocalizations.supportedLocales,
      contains(const Locale('pt', 'PT')),
    );

    const portuguese = AppLocalizations(Locale('pt', 'PT'));
    expect(portuguese.text('Settings'), 'Definições');
    expect(portuguese.text('Save'), 'Guardar');
    expect(
      AppLocalizations.resolveLocale(const [Locale('pt', 'PT')]),
      const Locale('pt', 'PT'),
    );
    expect(
      AppLocalizations.resolveLocale(const [Locale('pt', 'BR')]),
      const Locale('pt', 'BR'),
    );
  });

  test('every supported non-English locale has the same translation keys', () {
    final supportedLanguages = AppLocalizations.supportedLocales
        .where((locale) => locale.languageCode != 'en')
        .map((locale) {
      if (locale.languageCode == 'pt' && locale.countryCode == 'PT') {
        return 'pt-PT';
      }
      return locale.languageCode == 'zh' && locale.scriptCode == 'Hant'
          ? 'zh-Hant'
          : locale.languageCode;
    }).toSet();

    expect(appTranslations.keys.toSet(), supportedLanguages);

    final referenceKeys = appTranslations['de']!.keys.toSet();
    expect(referenceKeys, hasLength(192));

    for (final entry in appTranslations.entries) {
      expect(
        entry.value.keys.toSet(),
        referenceKeys,
        reason: '${entry.key} must have the complete translation key set',
      );
    }
  });

  test('Polish locale is supported and translated', () {
    expect(AppLocalizations.supportedLocales, contains(const Locale('pl')));

    const polish = AppLocalizations(Locale('pl'));
    expect(polish.text('Settings'), 'Ustawienia');
    expect(polish.text('Game Over'), 'Koniec gry');
  });

  test('Dutch locale is supported and translated', () {
    expect(AppLocalizations.supportedLocales, contains(const Locale('nl')));

    const dutch = AppLocalizations(Locale('nl'));
    expect(dutch.text('Settings'), 'Instellingen');
    expect(dutch.text('Game Over'), 'Spel voorbij');
  });

  test('Italian locale is supported and translated', () {
    expect(AppLocalizations.supportedLocales, contains(const Locale('it')));

    const italian = AppLocalizations(Locale('it'));
    expect(italian.text('Settings'), 'Impostazioni');
    expect(italian.text('Game Over'), 'Partita finita');
  });

  test('Bengali locale is supported and translated', () {
    expect(AppLocalizations.supportedLocales, contains(const Locale('bn')));

    const bengali = AppLocalizations(Locale('bn'));
    expect(bengali.text('Settings'), 'সেটিংস');
    expect(bengali.text('Game Over'), 'খেলা শেষ');
  });

  test('Urdu locale is supported and translated', () {
    expect(AppLocalizations.supportedLocales, contains(const Locale('ur')));

    const urdu = AppLocalizations(Locale('ur'));
    expect(urdu.text('Settings'), 'ترتیبات');
    expect(urdu.text('Game Over'), 'کھیل ختم');
  });

  test('Persian locale is supported and translated', () {
    expect(AppLocalizations.supportedLocales, contains(const Locale('fa')));

    const persian = AppLocalizations(Locale('fa'));
    expect(persian.text('Settings'), 'تنظیمات');
    expect(persian.text('Game Over'), 'پایان بازی');
  });

  test('Malay locale is supported and translated', () {
    expect(AppLocalizations.supportedLocales, contains(const Locale('ms')));

    const malay = AppLocalizations(Locale('ms'));
    expect(malay.text('Settings'), 'Tetapan');
    expect(malay.text('Game Over'), 'Permainan Tamat');
  });

  test('Ukrainian locale is supported and translated', () {
    expect(AppLocalizations.supportedLocales, contains(const Locale('uk')));

    const ukrainian = AppLocalizations(Locale('uk'));
    expect(ukrainian.text('Settings'), 'Налаштування');
    expect(ukrainian.text('Game Over'), 'Гру завершено');
  });

  test('Traditional Chinese uses the Hant translation set', () {
    const simplified = AppLocalizations(
      Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
    );
    const traditional = AppLocalizations(
      Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    );

    expect(simplified.text('Settings'), '设置');
    expect(traditional.text('Settings'), '設置');
    expect(traditional.text('Game Over'), '遊戲結束');
  });

  test('Traditional Chinese regions resolve to Hant', () {
    expect(
      AppLocalizations.resolveLocale(const [Locale('zh', 'TW')]),
      const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    );
    expect(
      AppLocalizations.resolveLocale(const [Locale('zh', 'HK')]),
      const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    );
    expect(
      AppLocalizations.resolveLocale(const [Locale('zh', 'CN')]),
      const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
    );
  });

  test('dynamic user-facing labels have explicit translations', () {
    final labels = <String>{
      'Player',
      'Unknown',
      'Someone',
      'Opponent',
      ...GameConstants.lineClearLabels.where((label) => label.isNotEmpty),
      ...GameConstants.tSpinLabels,
    };

    for (final locale in appTranslations.entries) {
      expect(
        locale.value.keys,
        containsAll(labels),
        reason: '${locale.key} must translate every dynamic user-facing label',
      );
    }
  });

  test('keyboard instruction labels do not fall back to English', () {
    const labels = <String>{'Space', '↑ or Z / X'};

    for (final locale in appTranslations.entries) {
      for (final label in labels) {
        expect(locale.value, contains(label));
        expect(
          locale.value[label],
          isNot(label),
          reason: '${locale.key} must translate "$label"',
        );
      }
    }
  });

  test('translated values preserve named placeholders', () {
    final placeholderPattern = RegExp(r'\{([a-zA-Z][a-zA-Z0-9_]*)\}');

    Set<String> placeholders(String value) => placeholderPattern
        .allMatches(value)
        .map((match) => match.group(1)!)
        .toSet();

    for (final locale in appTranslations.entries) {
      for (final translation in locale.value.entries) {
        expect(
          placeholders(translation.value),
          placeholders(translation.key),
          reason:
              '${locale.key} translation for "${translation.key}" changed placeholders',
        );
      }
    }
  });

  test('runtime multiplayer messages are localized', () {
    const german = AppLocalizations(Locale('de'));

    expect(
      german.runtimeText(
        'Could not connect to Alex. Make sure they have Block Drop open.',
      ),
      'Verbindung zu Alex konnte nicht hergestellt werden. '
      'Stelle sicher, dass Block Drop geöffnet ist.',
    );
    expect(
      german.runtimeText(
        "Check that Block Drop is allowed in Windows Defender Firewall on Alex's device.",
      ),
      'Stelle sicher, dass Block Drop in der Windows Defender Firewall '
      'auf dem Gerät von Alex zugelassen ist.',
    );
    expect(
      german.runtimeText('Alex disconnected'),
      'Alex hat die Verbindung getrennt',
    );
  });

  test('dynamic controller button labels use the locale template', () {
    const german = AppLocalizations(Locale('de'));
    const japanese = AppLocalizations(Locale('ja'));

    expect(german.text('Button 17'), 'Taste 17');
    expect(japanese.text('Button 17'), '17ボタン');
  });
}
