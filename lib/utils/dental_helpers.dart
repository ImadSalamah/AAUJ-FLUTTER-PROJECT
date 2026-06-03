import 'package:flutter/material.dart';

const Map<String, Color> diseaseColorPalette = {
  'Mobile Tooth': Color(0xFF1976D2),
  'Unrestorable Tooth': Color(0xFFD32F2F),
  'Supernumerary': Color(0xFF7B1FA2),
  'Tender to Percussion': Color(0xFFFFA000),
  'Root Canal Therapy': Color(0xFF388E3C),
  'Over Retained': Color(0xFF0097A7),
  'Missing Tooth': Color(0xFF616161),
  'Filling': Color(0xFFFFD600),
  'Crown': Color(0xFFFF7043),
  'Implant': Color(0xFF43A047),
  'Fracture': Color(0xFFE64A19),
  'Root Caries': Color(0xFF8D6E63),
};

const List<String> baseDiseaseOptions = [
  'Mobile Tooth',
  'Unrestorable Tooth',
  'Supernumerary',
  'Tender to Percussion',
  'Root Canal Therapy',
  'Over Retained',
  'Missing Tooth',
  'Filling',
  'Crown',
  'Implant',
];

const List<String> cariesClassOptions = [
  'Caries - Class I',
  'Caries - Class II',
  'Caries - Class III',
  'Caries - Class IV',
  'Caries - Class V',
  'Fracture',
  'Root Caries',
];

String normalizeDiseaseLabel(String label) {
  var normalized = label.toLowerCase().trim();
  normalized = normalized.replaceAll('—', '-');
  normalized = normalized.replaceAll('–', '-');
  if (normalized.contains('-')) {
    normalized = normalized.split('-').first.trim();
  }
  return normalized;
}

List<String> sanitizeDiseaseList(Iterable<String> diseases) {
  final seen = <String>{};
  final normalized = <String>[];
  for (final disease in diseases) {
    final trimmed = disease.trim();
    if (trimmed.isEmpty || seen.contains(trimmed)) continue;
    seen.add(trimmed);
    normalized.add(trimmed);
  }
  return normalized;
}

List<String> normalizeDiseaseValue(dynamic value) {
  if (value is String) {
    return sanitizeDiseaseList([value]);
  }
  if (value is Iterable) {
    return sanitizeDiseaseList(value.map((v) => v.toString()));
  }
  return [];
}

Map<String, List<String>> toothConditionMapFrom(dynamic source) {
  final result = <String, List<String>>{};
  if (source is Map) {
    for (final entry in source.entries) {
      final key = entry.key.toString();
      final diseases = normalizeDiseaseValue(entry.value);
      if (diseases.isNotEmpty) {
        result[key] = diseases;
      }
    }
  }
  return result;
}

Color? colorForDiseaseLabel(String label) {
  final normalized = normalizeDiseaseLabel(label);
  for (final entry in diseaseColorPalette.entries) {
    if (normalizeDiseaseLabel(entry.key) == normalized) {
      return entry.value;
    }
  }
  return null;
}

Color? colorForDiseaseList(List<String> diseases) {
  for (final disease in diseases.toList().reversed) {
    final color = colorForDiseaseLabel(disease);
    if (color != null) return color;
  }
  return null;
}

List<String> availableDiseaseOptions(Iterable<String> extras) {
  final options = [...baseDiseaseOptions, ...cariesClassOptions];
  for (final extra in extras) {
    if (extra.isNotEmpty && !options.contains(extra)) {
      options.add(extra);
    }
  }
  return options;
}

Map<String, String> flattenTeethConditions(dynamic raw) {
  final flattened = <String, String>{};
  final conditions = toothConditionMapFrom(raw);
  for (final entry in conditions.entries) {
    flattened[entry.key] = entry.value.join(', ');
  }
  return flattened;
}
