List<dynamic> extractDataList(dynamic decodedResponse) {
  if (decodedResponse is Map<String, dynamic>) {
    final data = decodedResponse['data'];
    if (data is List<dynamic>) {
      return data;
    }
    if (data is Map<String, dynamic>) {
      return [data];
    }
    return [];
  }

  if (decodedResponse is List<dynamic>) {
    return decodedResponse;
  }

  return [];
}
