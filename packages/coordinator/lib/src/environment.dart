import 'dart:io';

import 'package:dotenv/dotenv.dart';

/// Names the settings file to read instead of `.env`. Tests set it to
/// `/dev/null`, because values from the file win over the process environment
/// and a developer's `.env` can point at a real database.
const envFileVariable = 'BITBLIK_ENV_FILE';

/// The process environment, overridden by the settings file.
DotEnv loadEnvironment() {
  final file = Platform.environment[envFileVariable] ?? '.env';
  return DotEnv(includePlatformEnvironment: true)..load([file]);
}
