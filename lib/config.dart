import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;

// Uygulama ayarları.
const bool useMock = false; // true: sahte veri (backend yok), false: gerçek API

const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

// Android emülatöründe bilgisayarın localhost'u 10.0.2.2'dir;
// masaüstü ve web'de doğrudan localhost kullanılır.
String get baseUrl {
  if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:8080/api';
  }
  return 'http://localhost:8080/api';
}
