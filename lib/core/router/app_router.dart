import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import '../widgets/ibrahim_scaffold.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/quran/presentation/quran_screen.dart';
import '../../features/quran/presentation/khatma_planner_screen.dart';
import '../../features/explore/presentation/explore_screen.dart';
import '../../features/ai_assistant/presentation/ai_chat_screen.dart';
import '../../features/prayer_times/presentation/prayer_times_screen.dart';
import '../../features/qibla/presentation/qibla_screen.dart';
import '../../features/azkar/presentation/tasbeeh_screen.dart';
import '../../features/adhkar/presentation/adhkar_screen.dart';
import '../../features/dua/presentation/dua_screen.dart';
import '../../features/hadith/presentation/hadith_screen.dart';
import '../../features/hadith/presentation/hadith_collections_screen.dart';
import '../../features/spiritual_journey/presentation/journey_screen.dart';
import '../../features/family_hub/presentation/family_screen.dart';
import '../../features/zakat/presentation/zakat_screen.dart';
import '../../features/calendar/presentation/calendar_screen.dart';
import '../../features/names_of_allah/presentation/names_screen.dart';
import '../../features/hajj/presentation/hajj_screen.dart';
import '../../features/quran/presentation/quran_mushaf_screen.dart';
import '../../features/quran/presentation/surah_audio_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/recording/presentation/recording_screen.dart';
import '../../features/dhikr_reminders/presentation/dhikr_reminders_screen.dart';
import '../../features/notification_settings/presentation/notification_settings_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/settings/presentation/sources_screen.dart';
import '../../features/search/presentation/global_search_screen.dart';
import '../../features/mosque_map/presentation/mosque_map_screen.dart';
import '../../features/sadaqah/presentation/sadaqah_screen.dart';
import '../../features/wird/presentation/wird_screen.dart';
import '../../features/books/presentation/islamic_books_screen.dart';
import '../../features/books/presentation/book_reader_screen.dart';
import '../../features/seerah/presentation/seerah_screen.dart';
import '../../features/companions/presentation/companions_screen.dart';
import '../../features/stories/presentation/stories_screen.dart';
import '../../features/stories/presentation/story_detail_screen.dart';
import '../../features/fiqh/presentation/fiqh_screen.dart';
import '../../features/quran/presentation/quran_search_screen.dart';
import '../../features/quran/presentation/bookmarks_screen.dart';
import '../../features/quran/presentation/surah_reader_screen.dart';
import '../../features/tajweed/presentation/tajweed_index_screen.dart';
import '../../features/tajweed/presentation/tajweed_reader_screen.dart';
import '../../features/womens_section/presentation/womens_section_screen.dart';
import '../../features/ruqyah/presentation/ruqyah_screen.dart';
import '../../features/social/presentation/social_screen.dart';
import '../../features/quran/presentation/asbab_book_screen.dart';
import '../../features/quran/presentation/asbab_surah_detail_screen.dart';
import '../../data/quran/asbab_entry.dart';
import '../../data/quran/surah_meta.dart';
import '../../features/quran_recitation/quran_recitation_screen.dart';
import '../../features/hifz_coach/hifz_coach_screen.dart';
import '../../features/smart_khatmah/smart_khatmah_screen.dart';
import '../../features/mood_quran/mood_quran_screen.dart';
import '../../features/ayah_card_studio/ayah_card_studio_screen.dart';
import '../../features/sleep_audio/sleep_audio_screen.dart';
import '../../features/quran_loop/quran_loop_screen.dart';
import '../../features/thematic_quran/thematic_quran_screen.dart';
import '../../features/seasonal_worship/seasonal_worship_screen.dart';
import '../../features/inheritance/presentation/inheritance_calculator_screen.dart';
import '../../features/quran_glossary/presentation/quran_glossary_screen.dart';
import '../../features/prayer_tracker/presentation/prayer_tracker_screen.dart';
import '../../features/mutashabihat/presentation/mutashabihat_screen.dart';
import '../../features/quran_journal/quran_journal_screen.dart';
import '../../features/islamic_quiz/islamic_quiz_screen.dart';
import '../../features/weekly_report/weekly_report_screen.dart';
import '../di/onboarding_provider.dart';

part 'app_router.g.dart';

@riverpod
GoRouter appRouter(AppRouterRef ref) {
  final onboardingDone = ref.watch(onboardingDoneProvider);
  return GoRouter(
    initialLocation: onboardingDone ? '/' : '/onboarding',
    routes: [
      ShellRoute(
        builder: (context, state, child) {
          return IbrahimScaffold(child: child);
        },
        routes: [
          GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
          GoRoute(path: '/quran', builder: (context, state) => const QuranMushafScreen()),
          GoRoute(path: '/quran-index', builder: (context, state) => const QuranScreen()),
          GoRoute(path: '/explore', builder: (context, state) => const ExploreScreen()),
          GoRoute(path: '/books', builder: (context, state) => const IslamicBooksScreen()),
          GoRoute(path: '/seerah', builder: (context, state) => const SeerahScreen()),
          GoRoute(path: '/adhkar', builder: (context, state) => const AdhkarScreen()),
          GoRoute(path: '/azkar', builder: (context, state) => const AdhkarScreen()),
          GoRoute(path: '/morning-adhkar', builder: (context, state) => const AdhkarScreen(initialMainTab: 0, initialTimeTab: 0)),
          GoRoute(path: '/evening-adhkar', builder: (context, state) => const AdhkarScreen(initialMainTab: 0, initialTimeTab: 1)),
          GoRoute(path: '/occasions-adhkar', builder: (context, state) => const AdhkarScreen(initialMainTab: 1, initialTimeTab: 0)),
          GoRoute(path: '/comprehensive-duas', builder: (context, state) => const AdhkarScreen(initialMainTab: 2)),
          GoRoute(path: '/prophet-duas', builder: (context, state) => const AdhkarScreen(initialMainTab: 3)),
          GoRoute(path: '/profile', builder: (context, state) => const ProfileScreen()),
          GoRoute(path: '/family', builder: (context, state) => const FamilyHubScreen()),
          GoRoute(path: '/womens-section', builder: (context, state) => const WomensSectionScreen()),
          GoRoute(path: '/ruqyah', builder: (context, state) => const RuqyahScreen()),
          GoRoute(path: '/social', builder: (context, state) => const SocialScreen()),
          GoRoute(path: '/stories', builder: (context, state) => const StoriesScreen()),
          GoRoute(path: '/surah-audio', builder: (context, state) => const SurahAudioScreen()),
        ],
      ),
      GoRoute(path: '/ai-assistant', builder: (context, state) => const AiChatScreen()),
      GoRoute(path: '/prayer-times', builder: (context, state) => const PrayerTimesScreen()),
      GoRoute(path: '/qibla', builder: (context, state) => const QiblaScreen()),
      GoRoute(path: '/tasbeeh', builder: (context, state) => const TasbeehScreen()),
      GoRoute(path: '/dua', builder: (context, state) => const DuaScreen()),
      GoRoute(path: '/hadith', builder: (context, state) => const HadithCollectionsScreen()),
      GoRoute(
        path: '/hadith/:id',
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 1;
          return HadithScreen(collectionId: id);
        },
      ),
      GoRoute(path: '/journey', builder: (context, state) => const SpiritualJourneyScreen()),
      GoRoute(path: '/khatma', builder: (context, state) => const KhatmaPlannerScreen()),
      GoRoute(path: '/zakat', builder: (context, state) => const ZakatScreen()),
      GoRoute(path: '/calendar', builder: (context, state) => const CalendarScreen()),
      GoRoute(path: '/names', builder: (context, state) => const NamesOfAllahScreen()),
      GoRoute(path: '/hajj', builder: (context, state) => const HajjScreen()),
      GoRoute(
        path: '/mushaf',
        builder: (context, state) {
          final page = int.tryParse(state.uri.queryParameters['page'] ?? '') ?? 0;
          return QuranMushafScreen(initialPage: page);
        },
      ),
      GoRoute(path: '/mosque-map', builder: (context, state) => const MosqueMapScreen()),
      GoRoute(path: '/sadaqah', builder: (context, state) => const SadaqahScreen()),
      GoRoute(path: '/wird', builder: (context, state) => const WirdScreen()),
      GoRoute(path: '/quran-search', builder: (context, state) => const QuranSearchScreen()),
      GoRoute(path: '/bookmarks', builder: (context, state) => const BookmarksScreen()),
      GoRoute(path: '/asbab-book', builder: (context, state) => const AsbabBookScreen()),
      GoRoute(
        path: '/asbab-surah',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final sn = extra?['surah'] as int? ?? 1;
          final name = extra?['surahName'] as String? ?? 'سورة $sn';
          final entryJson = extra?['entry'] as Map<String, dynamic>?;
          final entry = entryJson != null ? AsbabEntry.fromJson(entryJson) : null;
          return AsbabSurahDetailScreen(
            surahNumber: sn,
            surahName: name,
            initialEntry: entry,
          );
        },
      ),
      GoRoute(
        path: '/book-reader/:id',
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 1;
          return BookReaderScreen(bookId: id);
        },
      ),
      GoRoute(
        path: '/surah-reader',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final sn = extra?['surah'] as int? ?? 1;
          final readerSurah = SurahMeta(
            number: sn,
            nameArabic: extra?['surahName'] as String? ?? 'سورة $sn',
            nameEnglish: '',
            nameTransliteration: '',
            ayahs: 0,
            revelationType: '',
            startPage: 0,
          );
          return SurahReaderScreen(surah: readerSurah, initialAyah: extra?['ayah'] as int?);
        },
      ),
      GoRoute(path: '/fiqh', builder: (context, state) => const FiqhScreen()),
      GoRoute(path: '/companions', builder: (context, state) => const CompanionsScreen()),
      GoRoute(
        path: '/stories/:id',
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 1;
          return StoryDetailScreen(storyId: id);
        },
      ),
      GoRoute(
        path: '/tajweed-reader',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          if (extra != null && extra.containsKey('surah')) {
            return TajweedReaderScreen(surahNumber: extra['surah'] as int, surahName: extra['surahName'] as String?);
          }
          return const TajweedIndexScreen();
        },
      ),
      GoRoute(path: '/global-search', builder: (context, state) => const GlobalSearchScreen()),
      GoRoute(path: '/onboarding', builder: (context, state) => const OnboardingScreen()),
      GoRoute(path: '/notification-settings', builder: (context, state) => const NotificationSettingsScreen()),
      GoRoute(path: '/settings', builder: (context, state) => const SettingsScreen()),
      GoRoute(path: '/sources', builder: (context, state) => const SourcesScreen()),
      GoRoute(path: '/recording', builder: (context, state) => const RecordingScreen()),
      GoRoute(path: '/quran-recitation', builder: (context, state) => const QuranRecitationScreen()),
      GoRoute(path: '/mushaf-tajweed', builder: (context, state) => const QuranMushafScreen(tajweedMode: true)),
      GoRoute(path: '/hifz-coach', builder: (context, state) => const HifzCoachScreen()),
      GoRoute(path: '/smart-khatmah', builder: (context, state) => const SmartKhatmahScreen()),
      GoRoute(path: '/mood-quran', builder: (context, state) => const MoodQuranScreen()),
      GoRoute(path: '/ayah-card-studio', builder: (context, state) => const AyahCardStudioScreen()),
      GoRoute(path: '/sleep-audio', builder: (context, state) => const SleepAudioScreen()),
      GoRoute(path: '/quran-loop', builder: (context, state) => const QuranLoopScreen()),
      GoRoute(path: '/thematic-quran', builder: (context, state) => const ThematicQuranScreen()),
      GoRoute(path: '/seasonal-worship', builder: (context, state) => const SeasonalWorshipScreen()),
      GoRoute(path: '/quran-journal', builder: (context, state) => const QuranJournalScreen()),
      GoRoute(path: '/islamic-quiz', builder: (context, state) => const IslamicQuizScreen()),
      GoRoute(path: '/weekly-report', builder: (context, state) => const WeeklyReportScreen()),
      GoRoute(path: '/dhikr-reminders', builder: (context, state) => const DhikrRemindersScreen()),
      GoRoute(path: '/inheritance-calculator', builder: (context, state) => const InheritanceCalculatorScreen()),
      GoRoute(path: '/quran-glossary', builder: (context, state) => const QuranGlossaryScreen()),
      GoRoute(path: '/prayer-tracker', builder: (context, state) => const PrayerTrackerScreen()),
      GoRoute(path: '/mutashabihat', builder: (context, state) => const MutashabihatScreen()),
    ],
  );
}
