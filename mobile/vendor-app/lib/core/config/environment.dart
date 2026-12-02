/// Runtime environment variants supported by BUILDORA 60 Vendor Mobile App.
enum AppEnvironment {
  development,
  staging,
  production;

  /// Parses an environment name from `--dart-define=APP_ENV=<value>`.
  ///
  /// Defaults to [AppEnvironment.development] for unrecognized or empty inputs.
  static AppEnvironment fromString(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'prod':
      case 'production':
        return AppEnvironment.production;
      case 'stage':
      case 'staging':
        return AppEnvironment.staging;
      case 'dev':
      case 'development':
      default:
        return AppEnvironment.development;
    }
  }

  String get displayName => switch (this) {
        AppEnvironment.development => 'Development',
        AppEnvironment.staging => 'Staging',
        AppEnvironment.production => 'Production',
      };

  bool get isProduction => this == AppEnvironment.production;
  bool get isDevelopment => this == AppEnvironment.development;
  bool get isStaging => this == AppEnvironment.staging;
}
