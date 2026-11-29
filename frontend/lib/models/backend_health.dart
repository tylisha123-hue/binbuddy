class BackendHealth {
  const BackendHealth({
    required this.status,
    required this.database,
    required this.version,
    required this.environment,
  });

  final String status;
  final String database;
  final String version;
  final String environment;

  bool get isDatabaseOk => database == 'ok';

  factory BackendHealth.fromJson(Map<String, dynamic> json) => BackendHealth(
        status: json['status'] as String? ?? 'unknown',
        database: json['database'] as String? ?? 'unknown',
        version: json['version'] as String? ?? '?',
        environment: json['environment'] as String? ?? '?',
      );
}
