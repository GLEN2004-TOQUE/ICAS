import 'dart:convert';

import 'package:share_plus/share_plus.dart';

import '../../../domain/research/research_schedule.dart';

/// Hands the research CSV to the platform share sheet so it can be saved
/// and opened in Excel.
class ResearchCsvExport {
  const ResearchCsvExport._();

  static Future<void> shareCollections(List<ResearchCollection> collections) {
    return _share(
      ResearchSchedule.combinedCsv(collections),
      ResearchSchedule.combinedFileName,
    );
  }

  static Future<void> _share(String csv, String fileName) {
    final file = XFile.fromData(
      utf8.encode(csv),
      mimeType: 'text/csv',
      name: fileName,
    );

    return Share.shareXFiles(
      [file],
      subject: 'ICAS sensor history 23 Nov 2026 to 6 Dec 2026',
      fileNameOverrides: [fileName],
    );
  }
}
