import 'dart:io';

import 'package:jnigen/jnigen.dart';

void main(List<String> args) {
  final packageRoot = Platform.script.resolve('../');

  generateJniBindings(
    Config(
      outputConfig: OutputConfig(
        dartConfig: DartCodeOutputConfig(
          // Output path for the generated Dart bindings
          path: packageRoot.resolve('lib/src/generated/ble_coded_manager.dart'),
          structure: OutputStructure.singleFile,
        ),
      ),
      androidSdkConfig: AndroidSdkConfig(addGradleDeps: true),
      sourcePath: [packageRoot.resolve('android/app/src/main/java')],
      classes: [
        'com.example.flutter_ble_coded_phy.BleCodedManager',
        'com.example.flutter_ble_coded_phy.BleEventListener',
      ],
    ),
  );
}
