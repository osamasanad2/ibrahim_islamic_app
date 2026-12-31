import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ibrahim/core/utils/offline_audio_manager.dart';

void main() {
  group('shared offline audio keys', () {
    test('ayah reciter ids map to listening-player codes', () {
      expect(
        OfflineAudioManager.playerCodeForAyahReciter('ar.shaatree'),
        'shatri',
      );
      expect(
        OfflineAudioManager.playerCodeForAyahReciter('ar.husary'),
        'husr',
      );
      expect(OfflineAudioManager.playerCodeForAyahReciter('ar.unknown'), null);
    });

    test('surah downloaded in player is recognised for ayah playback',
        () async {
      final tmp = await Directory.systemTemp.createTemp('shared_audio');
      addTearDown(() => tmp.delete(recursive: true));
      final manager = OfflineAudioManager.instance
        ..documentsDirOverride = tmp;
      addTearDown(() => manager.documentsDirOverride = null);

      // Listening player layout: quran_audio/shatri/001.mp3 (Al-Fatiha).
      final file = File('${tmp.path}/quran_audio/shatri/001.mp3');
      await file.create(recursive: true);
      await file.writeAsBytes(List.filled(2048, 1));

      expect(
        await manager.isSurahDownloadedForAyahReciter('ar.shaatree', 1),
        isTrue,
      );
      final recognised =
          await manager.downloadedSurahFileForAyahReciter('ar.shaatree', 1);
      expect(recognised?.path, file.path);

      // Different reciter / different surah are not falsely recognised.
      expect(
        await manager.isSurahDownloadedForAyahReciter('ar.husary', 1),
        isFalse,
      );
      expect(
        await manager.isSurahDownloadedForAyahReciter('ar.shaatree', 2),
        isFalse,
      );
    });
  });
}
