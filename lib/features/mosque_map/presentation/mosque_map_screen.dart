import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_dimensions.dart';
import '../../../core/di/providers.dart';

class _NearbyMosque {
  final String name;
  final double lat;
  final double lng;
  final double distanceMeters;

  const _NearbyMosque({
    required this.name,
    required this.lat,
    required this.lng,
    required this.distanceMeters,
  });
}

class MosqueMapScreen extends ConsumerStatefulWidget {
  const MosqueMapScreen({super.key});

  @override
  ConsumerState<MosqueMapScreen> createState() => _MosqueMapScreenState();
}

class _MosqueMapScreenState extends ConsumerState<MosqueMapScreen> {
  double? _lat;
  double? _lng;
  bool _loading = true;
  String? _error;
  List<_NearbyMosque> _mosques = [];

  @override
  void initState() {
    super.initState();
    _loadNearbyMosques();
  }

  Future<void> _loadNearbyMosques() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final loc = await ref.read(locationServiceProvider).getSelectedCity();
      double lat = loc?.latitude ?? 21.4225;
      double lng = loc?.longitude ?? 39.8262;

      try {
        final perm = await Geolocator.checkPermission();
        if (perm == LocationPermission.always ||
            perm == LocationPermission.whileInUse) {
          final pos = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.medium,
            timeLimit: const Duration(seconds: 6),
          );
          lat = pos.latitude;
          lng = pos.longitude;
        }
      } catch (_) {
        // Fallback to saved city coordinates
      }

      _lat = lat;
      _lng = lng;

      final query = '''
[out:json][timeout:12];
(
  node["amenity"="place_of_worship"]["religion"="muslim"](around:3500,$lat,$lng);
  way["amenity"="place_of_worship"]["religion"="muslim"](around:3500,$lat,$lng);
);
out center 30;
''';

      final dio = Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 12),
      ));
      final resp = await dio.post(
        'https://overpass-api.de/api/interpreter',
        data: {'data': query},
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );

      final elements = (resp.data['elements'] as List?) ?? [];
      final found = <_NearbyMosque>[];
      for (final el in elements) {
        final mLat = (el['lat'] ?? el['center']?['lat']) as num?;
        final mLng = (el['lon'] ?? el['center']?['lon']) as num?;
        if (mLat == null || mLng == null) continue;
        final tags = (el['tags'] as Map?) ?? {};
        final name = (tags['name:ar'] ?? tags['name'] ?? 'مسجد قريب').toString();
        final dist = Geolocator.distanceBetween(
          lat,
          lng,
          mLat.toDouble(),
          mLng.toDouble(),
        );
        found.add(_NearbyMosque(
          name: name,
          lat: mLat.toDouble(),
          lng: mLng.toDouble(),
          distanceMeters: dist,
        ));
      }
      found.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));

      if (!mounted) return;
      setState(() {
        _mosques = found;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'تعذر جلب المساجد القريبة الآن. يمكنك فتح خرائط جوجل مباشرة.';
      });
    }
  }

  Future<void> _openInMaps(double lat, double lng, String label) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openNearbyMosquesInMaps() async {
    final query = (_lat != null && _lng != null)
        ? 'https://www.google.com/maps/search/mosque/@$_lat,$_lng,15z'
        : 'https://www.google.com/maps/search/mosque/';
    await launchUrl(Uri.parse(query), mode: LaunchMode.externalApplication);
  }

  String _formatDistance(double meters) {
    if (meters < 1000) return '${meters.round()} م';
    return '${(meters / 1000).toStringAsFixed(1)} كم';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final onSurface = cs.onSurface;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text(
            'المساجد القريبة',
            style: TextStyle(fontFamily: 'Amiri', fontWeight: FontWeight.bold),
          ),
          actions: [
            IconButton(
              tooltip: 'تحديث',
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _loadNearbyMosques,
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppDimensions.lg,
                AppDimensions.sm,
                AppDimensions.lg,
                AppDimensions.sm,
              ),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _openNearbyMosquesInMaps,
                  icon: const Icon(Icons.map_rounded),
                  label: const Text(
                    'فتح المساجد القريبة على خرائط جوجل',
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? Center(child: CircularProgressIndicator(color: cs.primary))
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: 16,
                                color: onSurface.withValues(alpha: 0.75),
                              ),
                            ),
                          ),
                        )
                      : _mosques.isEmpty
                          ? Center(
                              child: Text(
                                'لم يتم العثور على مساجد مسجلة قريبة، استخدم زر خرائط جوجل بالأعلى.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Amiri',
                                  fontSize: 15,
                                  color: onSurface.withValues(alpha: 0.7),
                                ),
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(
                                AppDimensions.lg,
                                4,
                                AppDimensions.lg,
                                AppDimensions.xl,
                              ),
                              itemCount: _mosques.length,
                              itemBuilder: (context, index) {
                                final m = _mosques[index];
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  decoration: BoxDecoration(
                                    color: theme.cardColor,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: cs.outlineVariant
                                          .withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor:
                                          cs.primary.withValues(alpha: 0.14),
                                      child: Icon(
                                        Icons.mosque_rounded,
                                        color: cs.primary,
                                      ),
                                    ),
                                    title: Text(
                                      m.name,
                                      style: TextStyle(
                                        fontFamily: 'Amiri',
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: onSurface,
                                      ),
                                    ),
                                    subtitle: Text(
                                      'يبعد ${_formatDistance(m.distanceMeters)}',
                                      style: TextStyle(
                                        fontFamily: 'Amiri',
                                        fontSize: 13,
                                        color:
                                            onSurface.withValues(alpha: 0.65),
                                      ),
                                    ),
                                    trailing: IconButton(
                                      tooltip: 'التوجيه',
                                      icon: Icon(
                                        Icons.directions_rounded,
                                        color: cs.primary,
                                      ),
                                      onPressed: () =>
                                          _openInMaps(m.lat, m.lng, m.name),
                                    ),
                                    onTap: () =>
                                        _openInMaps(m.lat, m.lng, m.name),
                                  ),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }
}
