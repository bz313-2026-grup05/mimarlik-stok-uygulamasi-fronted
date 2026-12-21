// Sunucu adresi. Varsayılan: Android emülatöründen bilgisayarın localhost'u.
// Kodu değiştirmeden başka adres vermek için:
//   flutter run --dart-define=API_URL=http://192.168.1.20:8080/api
const String baseUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://10.0.2.2:8080/api',
);
