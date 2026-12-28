// The version of this app. Every patch gets a new number, here and in
// pubspec.yaml.
//
// To see the download button, let the app think that it is an older version:
// flutter run --dart-define=APP_VERSION=1
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '12');

// The version in the tag of a release: 12 for v12, and also for v12.0.0.
String versionIn(String tag) {
  final number = RegExp(r'\d+(\.\d+)*').stringMatch(tag);
  if (number == null) throw FormatException('There is no version in it', tag);
  return number.replaceFirst(RegExp(r'(\.0+)+$'), '');
}

// Whether [version] came out after [other]. The parts of a version are numbers,
// so 12.10 came out after 12.9.
bool isNewer(String version, String other) {
  final a = version.split('.');
  final b = other.split('.');
  for (var i = 0; i < a.length || i < b.length; i++) {
    final difference = _numberAt(a, i) - _numberAt(b, i);
    if (difference != 0) return difference > 0;
  }
  return false;
}

int _numberAt(List<String> parts, int i) =>
    i < parts.length ? int.parse(parts[i]) : 0;
