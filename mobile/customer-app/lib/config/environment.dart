/// Supported deployment environments for the BUILDORA 60 Customer Mobile App.
enum AppEnvironment {
  development,
  staging,
  production;

  static AppEnvironment parse(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'staging':
      case 'testing':
      case 'stage':
        return AppEnvironment.staging;
      case 'prod':
      case 'production':
        return AppEnvironment.production;
      case 'dev':
      case 'development':
      default:
        return AppEnvironment.development;
    }
  }

  String get label => switch (this) {
        AppEnvironment.development => 'Development',
        AppEnvironment.staging => 'Staging',
        AppEnvironment.production => 'Production',
      };

  bool get isProduction => this == AppEnvironment.production;
  bool get enableDebugLogs => this != AppEnvironment.production;
}
