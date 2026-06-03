class ApiConfig {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
      // defaultValue: 'http://localhost:3000',
      defaultValue: 'https://dcs.aaup.edu',
  );

  static Uri uri(String path) => Uri.parse('$baseUrl$path');
}
