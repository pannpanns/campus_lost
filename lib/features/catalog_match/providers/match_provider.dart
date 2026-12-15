import 'package:flutter/foundation.dart';

import '../../../core/models/report_model.dart';
import '../repositories/catalog_repository.dart';

/// Hasil pencocokan deterministik untuk 1 kandidat barang temuan di Layar 09.
class CandidateMatch {
  const CandidateMatch({
    required this.foundItem,
    required this.score,
    required this.isSameArea,
    required this.isCloseDate,
    required this.dateDifferenceDays,
  });

  final ReportModel foundItem;
  final int score;
  final bool isSameArea;
  final bool isCloseDate;
  final int dateDifferenceDays;

  /// Label alasan kecocokan yang ditampilkan pada kartu kandidat (`09.png`).
  List<String> get matchReasons {
    final reasons = <String>[];
    if (isSameArea) {
      reasons.add('Area sama');
    }
    if (isCloseDate) {
      reasons.add('Tanggal dekat');
    }
    if (reasons.isEmpty) {
      reasons.add('Kategori sama');
    }
    return reasons;
  }
}

/// Provider pencocokan kandidat deterministik (Layar 09):
/// - Memilih 1 laporan kehilangan berstatus `open` milik pengguna
/// - Menyaring temuan `published` berkategori sama
/// - Memberi skor prioritas (+2 area sama, +1 selisih tanggal <= 3 hari)
class MatchProvider extends ChangeNotifier {
  MatchProvider({required this.repository});

  final CatalogRepository repository;

  bool _isLoading = false;
  String? _errorMessage;
  List<ReportModel> _myLostReports = const <ReportModel>[];
  List<ReportModel> _publishedItems = const <ReportModel>[];
  ReportModel? _selectedLostReport;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<ReportModel> get myLostReports => _myLostReports;
  ReportModel? get selectedLostReport => _selectedLostReport;

  /// Daftar kandidat temuan `published` berkategori sama yang sudah diurutkan.
  List<CandidateMatch> get candidates {
    final selected = _selectedLostReport;
    if (selected == null) {
      return const <CandidateMatch>[];
    }

    final normalizedLostCategory = selected.category.trim().toLowerCase();
    final normalizedLostArea = selected.areaName.trim().toLowerCase();
    final lostDate = _dateOnly(selected.eventDate);

    final matches = _publishedItems
        .where(
          (item) =>
              item.isPublished &&
              item.category.trim().toLowerCase() == normalizedLostCategory,
        )
        .map((item) {
          final isSameArea =
              item.areaName.trim().toLowerCase() == normalizedLostArea;
          final foundDate = _dateOnly(item.eventDate);
          final diffDays = lostDate.difference(foundDate).inDays.abs();
          final isCloseDate = diffDays <= 3;
          final score = (isSameArea ? 2 : 0) + (isCloseDate ? 1 : 0);

          return CandidateMatch(
            foundItem: item,
            score: score,
            isSameArea: isSameArea,
            isCloseDate: isCloseDate,
            dateDifferenceDays: diffDays,
          );
        })
        .toList();

    matches.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) {
        return byScore;
      }
      final byDateDiff = a.dateDifferenceDays.compareTo(b.dateDifferenceDays);
      if (byDateDiff != 0) {
        return byDateDiff;
      }
      return b.foundItem.eventDate.compareTo(a.foundItem.eventDate);
    });

    return List<CandidateMatch>.unmodifiable(matches);
  }

  /// Memuat daftar laporan kehilangan `open` milik pengguna dan temuan `published`.
  Future<void> loadCandidates({
    required String userId,
    ReportModel? initialLostReport,
    String? initialLostReportId,
  }) async {
    if (_isLoading) {
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait<List<ReportModel>>(<Future<List<ReportModel>>>[
        repository.fetchMyOpenLostReports(userId),
        repository.fetchPublishedFoundItems(),
      ]);

      final openLost = results[0]
          .where((report) => report.isLost && report.status == 'open')
          .toList();

      if (initialLostReport != null &&
          initialLostReport.isLost &&
          openLost.every((item) => item.id != initialLostReport.id)) {
        openLost.insert(0, initialLostReport);
      }

      _myLostReports = List<ReportModel>.unmodifiable(openLost);
      _publishedItems = List<ReportModel>.unmodifiable(
        results[1].where((item) => item.isPublished),
      );

      final targetId = initialLostReport?.id ?? initialLostReportId;
      if (_myLostReports.isEmpty) {
        _selectedLostReport = null;
      } else if (targetId != null) {
        _selectedLostReport = _myLostReports.firstWhere(
          (item) => item.id == targetId,
          orElse: () => _myLostReports.first,
        );
      } else if (_selectedLostReport != null &&
          _myLostReports.any((item) => item.id == _selectedLostReport!.id)) {
        _selectedLostReport = _myLostReports.firstWhere(
          (item) => item.id == _selectedLostReport!.id,
        );
      } else {
        _selectedLostReport = _myLostReports.first;
      }
    } on CatalogFailure catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Terjadi kesalahan saat memuat kandidat barang.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void selectLostReport(ReportModel report) {
    if (_selectedLostReport?.id == report.id) {
      return;
    }
    _selectedLostReport = report;
    notifyListeners();
  }

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);
}
