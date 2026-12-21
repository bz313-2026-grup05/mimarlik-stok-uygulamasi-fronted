/// E-posta biçimi kontrolü. Geçerliyse null, değilse hata mesajı döner.
/// Not: Bu kontrol adresin YAZIM biçimini doğrular. Adresin gerçekten var olduğunu
/// sadece sunucu, doğrulama e-postası göndererek anlayabilir.
String? validateEmail(String? value) {
  final s = (value ?? '').trim();
  if (s.isEmpty) return 'E-posta adresi gerekli.';
  if (s.length > 254) return 'E-posta adresi çok uzun.';
  if (s.contains(' ')) return 'E-posta adresinde boşluk olamaz.';
  final at = s.indexOf('@');
  if (at <= 0 || at != s.lastIndexOf('@'))
    return 'Geçerli bir e-posta adresi gir.';
  final local = s.substring(0, at);
  final domain = s.substring(at + 1);
  if (local.length > 64 ||
      local.startsWith('.') ||
      local.endsWith('.') ||
      local.contains('..')) {
    return 'Geçerli bir e-posta adresi gir.';
  }
  if (!RegExp(r"^[A-Za-z0-9.!#%&'*+/=?^_`{|}~-]+$").hasMatch(local)) {
    return 'Geçerli bir e-posta adresi gir.';
  }
  final labels = domain.split('.');
  if (labels.length < 2) return 'Geçerli bir e-posta adresi gir.';
  for (final l in labels) {
    if (l.isEmpty ||
        l.length > 63 ||
        l.startsWith('-') ||
        l.endsWith('-') ||
        !RegExp(r'^[A-Za-z0-9-]+$').hasMatch(l)) {
      return 'Geçerli bir e-posta adresi gir.';
    }
  }
  if (labels.last.length < 2 || RegExp(r'^[0-9]+$').hasMatch(labels.last)) {
    return 'Geçerli bir e-posta adresi gir.';
  }
  return null;
}

String? validateRequired(String? value, String ad) =>
    (value ?? '').isEmpty ? '$ad gerekli.' : null;

//şifre kontrolü
String? validatePassword(String? value) {
  final s = value ?? '';
  if (s.isEmpty) return 'Şifre gerekli.';
  if (s.length < 8) return 'Şifre en az 8 karakter olmalı.';
  if (s.length > 64) return 'Şifre en fazla 64 karakter olabilir.';
  if (s.contains(' ')) return 'Şifrede boşluk olamaz.';
  if (!RegExp(r'[0-9]').hasMatch(s)) return 'Şifrede en az bir rakam olmalı.';
  return null;
}
