// The version of this app. Every patch gets a new one, here and in
// pubspec.yaml. The second number goes up when a new series of features starts,
// and the third one with every patch after that.
//
// To see the update button, let the app think that it is an older version:
// flutter run --dart-define=APP_VERSION=1.0.0
const appVersion = String.fromEnvironment(
  'APP_VERSION',
  defaultValue: '1.17.1',
);

// Whether GitHub has built this app. Then it is exactly the same as the one in
// the release, so a small update fits on it. It would be a constant if the tests
// didn't have to change it.
bool isFromGitHub = const bool.fromEnvironment('FROM_GITHUB');

// The version in the tag of a release, always with three numbers: 1.14.0 for
// v1.14.0, and also for v1.14.
String versionIn(String tag) {
  final number = RegExp(r'\d+(\.\d+)*').stringMatch(tag);
  if (number == null) throw FormatException('There is no version in it', tag);
  return [...number.split('.'), '0', '0'].take(3).join('.');
}

// Whether [version] came out after [other]. The parts of a version are numbers,
// so 1.10.0 came out after 1.9.0.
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
