import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/utils/quran_audio.dart';

/// شاشة «المصادر والحقوق»: نسب كل محتوى وخط وصورة مستخدمة في التطبيق.
class SourcesScreen extends StatelessWidget {
  const SourcesScreen({super.key});

  static const _entries = <({String title, String detail, String? url})>[
    (
      title: 'رسم المصحف المطبوع (Digital Khatt)',
      detail:
          'خطا مصحف المدينة 1405هـ و1421هـ من مشروع Digital Khatt لأمين عنان وTarteel، بترخيص SIL OFL 1.1، عبر حزمة quran_mushaf (MIT).',
      url: 'https://pub.dev/packages/quran_mushaf',
    ),
    (
      title: 'نص المصحف العثماني وألوان التجويد النصية',
      detail:
          'حزمة mushaf_text: نص مجمع الملك فهد العثماني بخط المجمع، وفق شروط المجمع المرفقة بالحزمة.',
      url: 'https://pub.dev/packages/mushaf_text',
    ),
    (
      title: 'صور القرّاء',
      detail:
          'صور موثقة من Wikimedia Commons بتراخيص CC BY-SA وCC0 وملكية عامة؛ يُنسب كل مصوّر وترخيصه ورابط ملفه في قائمة صور القرّاء أدناه عند إضافتها، والنسخ المقصوصة تبقى بنفس الترخيص.',
      url: 'https://commons.wikimedia.org',
    ),
    (
      title: 'بيانات المدن والمناطق الزمنية',
      detail:
          'قاعدة 28,513 مدينة من GeoNames (cities5000) بترخيص CC BY 4.0، مضمّنة دون اتصال بأسماء عربية/إنجليزية وإحداثيات ومنطقة زمنية IANA لكل مدينة.',
      url: 'https://www.geonames.org',
    ),
    (
      title: 'صوت الأذان (التكبير)',
      detail:
          'افتتاحية «Beautiful adhan» لـ Adam-synagda من Wikimedia Commons بترخيص CC0 1.0 (ملكية عامة)، قُصّت أول 30 ثانية «الله أكبر، الله أكبر» لتنبيه الصلاة. على iOS حد الصوت 30 ثانية.',
      url: 'https://commons.wikimedia.org/wiki/File:Beautiful_adhan.ogg',
    ),
    (
      title: 'نموذج التسميع دون إنترنت',
      detail:
          'tarteel-ai/whisper-base-ar-quran من Tarteel AI بترخيص Apache-2.0 (ضبط دقيق على تلاوة قرآنية)، مُصدَّر إلى sherpa-onnx int8 (Apache-2.0). يُنزَّل مرة واحدة (~153MB) بتحقق بصمة SHA-256 ثم يعمل دون إنترنت، وصوت المستخدم لا يغادر الجهاز.',
      url: 'https://huggingface.co/tarteel-ai/whisper-base-ar-quran',
    ),
    (
      title: 'حساب مواقيت الصلاة',
      detail: 'حزمة adhan لحساب المواقيت فلكيًا على الجهاز دون خادم.',
      url: 'https://pub.dev/packages/adhan',
    ),
    (
      title: 'التدبر والعمل بالآيات',
      detail:
          'قسم مهيأ لكتاب «القرآن تدبر وعمل» لمركز المنهاج للإشراف والتدريب التربوي بالرياض (ISBN 9786039074045). حقوق الكتاب محفوظة لأصحابه ولا ترخيص مفتوحًا منشورًا له، فلا يعرض التطبيق نصه حتى يصل إذن مكتوب من المركز، ولا يُنسخ من مصدر غير مأذون.',
      url: null,
    ),
    (
      title: 'الخصوصية',
      detail:
          'الموقع الجغرافي وبيانات الاستخدام تبقى على جهازك ولا تُرسل إلى خادم. مفاتيح الذكاء الاصطناعي مفتاحك أنت (BYOK) وتُحفظ محليًا وتُرسل لمزوّد الخدمة الذي اخترته فقط عند الاستخدام.',
      url: null,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(title: const Text('المصادر والحقوق')),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _entries.length + 1 + QuranAudio.reciterPhotoCredits.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, i) {
          if (i == _entries.length) {
            return Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 2),
              child: Text(
                'صور القرّاء — المصوّر والترخيص',
                style: TextStyle(
                  color: cs.primary,
                  fontFamily: 'Amiri',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            );
          }
          if (i > _entries.length) {
            final c = QuranAudio.reciterPhotoCredits[i - _entries.length - 1];
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.photo_camera_rounded),
              title: Text(c.name, style: const TextStyle(fontFamily: 'Amiri')),
              subtitle: Text(
                c.photographerLicense,
                style: const TextStyle(fontFamily: 'Amiri', fontSize: 12),
              ),
              trailing: const Icon(Icons.open_in_new, size: 14),
              onTap: () => launchUrl(
                Uri.parse(c.url),
                mode: LaunchMode.externalApplication,
              ),
            );
          }
          final e = _entries[i];
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: cs.primary.withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.title,
                  style: TextStyle(
                    color: cs.primary,
                    fontFamily: 'Amiri',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  e.detail,
                  style: TextStyle(
                    color: cs.onSurface.withValues(alpha: 0.8),
                    fontFamily: 'Amiri',
                    fontSize: 13,
                    height: 1.6,
                  ),
                ),
                if (e.url != null)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: () => launchUrl(
                        Uri.parse(e.url!),
                        mode: LaunchMode.externalApplication,
                      ),
                      icon: const Icon(Icons.open_in_new, size: 14),
                      label: const Text('المصدر'),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
