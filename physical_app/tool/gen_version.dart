// pubspec.yaml का version → lib/version.dart। चलाना (physical_app/ से): dart run tool/gen_version.dart
import 'dart:io';

void main() {
  final v = RegExp(r'^version:\s*([^\s+]+)', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1)!;
  final f = File('lib/version.dart');
  f.writeAsStringSync(f.readAsStringSync().replaceFirst(RegExp("kAppVersion = '[^']*'"), "kAppVersion = '$v'"));
  stdout.writeln('kAppVersion = $v');
}
