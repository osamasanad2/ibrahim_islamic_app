import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cities_data.dart';

/// موقع المستخدم لمواقيت الصلاة والأذان والقبلة.
///
/// الخصوصية: الإحداثيات تبقى على الجهاز فقط ولا تُرسل إلى أي خادم.
/// الأولوية: GPS دقيق (إن فعّل المستخدم التحديد التلقائي وأذن)،
/// ثم المدينة المختارة يدويًا، ثم آخر موقع موثوق محفوظ دون اتصال،
/// ثم القاهرة افتراضيًا.
class LocationService {
  static const double _defaultLat = 30.0444;
  static const double _defaultLng = 31.2357;
  static const String _cityKey = 'selected_city_name';
  static const String _cityJsonKey = 'selected_city_json';
  static const String _autoGpsKey = 'location_auto_gps';
  static const String _lastLatKey = 'location_last_lat';
  static const String _lastLngKey = 'location_last_lng';

  CityInfo? _cachedCity;

  Future<bool> isAutoGpsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_autoGpsKey) ?? true;
  }

  Future<void> setAutoGpsEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoGpsKey, enabled);
  }

  Future<CityInfo?> getSelectedCity() async {
    if (_cachedCity != null) return _cachedCity;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cityJsonKey);
    if (raw != null) {
      try {
        _cachedCity =
            CityInfo.fromJson(json.decode(raw) as Map<String, dynamic>);
        return _cachedCity;
      } catch (_) {}
    }
    final name = prefs.getString(_cityKey);
    if (name != null) {
      _cachedCity = cities.cast<CityInfo?>().firstWhere(
            (c) => c!.name == name,
            orElse: () => null,
          );
    }
    return _cachedCity;
  }

  Future<void> setSelectedCity(CityInfo city) async {
    _cachedCity = city;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cityKey, city.displayName);
    await prefs.setString(_cityJsonKey, json.encode(city.toJson()));
  }

  Future<void> clearSelectedCity() async {
    _cachedCity = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cityKey);
    await prefs.remove(_cityJsonKey);
  }

  /// هل تحرك المستخدم مسافة مؤثرة (>5 كم) عن آخر موقع موثوق؟
  Future<bool> hasMovedSignificantly(Position pos) async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble(_lastLatKey);
    final lng = prefs.getDouble(_lastLngKey);
    if (lat == null || lng == null) return true;
    return Geolocator.distanceBetween(lat, lng, pos.latitude, pos.longitude) >
        5000;
  }

  Future<Position> getCurrentLocation() async {
    if (await isAutoGpsEnabled()) {
      final gps = await _tryGpsPosition();
      if (gps != null) return gps;
    }
    final selected = await getSelectedCity();
    if (selected != null) {
      return _position(selected.latitude, selected.longitude);
    }
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble(_lastLatKey);
    final lng = prefs.getDouble(_lastLngKey);
    if (lat != null && lng != null) return _position(lat, lng);
    return _position(_defaultLat, _defaultLng);
  }

  Future<Position?> _tryGpsPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_lastLatKey, pos.latitude);
      await prefs.setDouble(_lastLngKey, pos.longitude);
      return pos;
    } catch (_) {
      return null;
    }
  }

  Future<String> requestLocationPermission(BuildContext context) async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (!context.mounted) return 'disabled';
      final result = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('تفعيل الموقع',
              style: TextStyle(fontFamily: 'Amiri')),
          content: const Text(
            'نحتاج موقعك الدقيق لحساب مواقيت الصلاة والأذان والقبلة على جهازك فقط، ولا يُرسل إلى أي خادم. فعّل خدمة الموقع أو اختر مدينتك يدويًا.',
            style: TextStyle(fontFamily: 'Amiri'),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('اختيار يدوي')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('تفعيل')),
          ],
        ),
      );
      if (result == true) {
        await Geolocator.openLocationSettings();
        return 'disabled';
      }
      return 'denied';
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      if (!context.mounted) return 'denied';
      final rationale = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('الموقع الدقيق للأذان',
              style: TextStyle(fontFamily: 'Amiri')),
          content: const Text(
            'سيُستخدم موقعك الدقيق لحساب مواقيت الصلاة والأذان والقبلة، ويبقى على جهازك ولا يُرسل إلى أي خادم. يمكنك إيقاف التحديد التلقائي أو اختيار مدينة يدويًا في أي وقت من الإعدادات.',
            style: TextStyle(fontFamily: 'Amiri'),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('ليس الآن')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('متابعة')),
          ],
        ),
      );
      if (rationale != true) return 'denied';
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return 'denied';
      }
    }
    if (permission == LocationPermission.deniedForever) {
      return 'denied_forever';
    }
    return 'granted';
  }

  Position _position(double lat, double lng) => Position(
        latitude: lat,
        longitude: lng,
        timestamp: DateTime.now(),
        accuracy: 0,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );
}
