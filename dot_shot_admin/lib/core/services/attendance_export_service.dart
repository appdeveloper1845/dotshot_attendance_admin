import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../models/attendance_record.dart';
import '../utils/universal_file_saver.dart';

/// Service for exporting attendance data to CSV and formatted PDF reports (Daily & Monthly).
class AttendanceExportService {
  AttendanceExportService._();

  /// Escapes a CSV value according to RFC 4180.
  static String _escapeCsv(dynamic value) {
    if (value == null) return '""';
    final text = value.toString();
    return '"${text.replaceAll('"', '""')}"';
  }

  // ==========================================
  // DAILY EXPORT METHODS
  // ==========================================

  /// Exports daily attendance records to a CSV file.
  static Future<String> exportToCsv({
    required List<AttendanceRecord> records,
    required DateTime selectedDate,
  }) async {
    if (records.isEmpty) {
      throw Exception('No attendance records available to export.');
    }

    final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);
    final dayName = DateFormat('EEEE').format(selectedDate);

    final rows = <List<String>>[
      [
        'S.No',
        'Employee ID',
        'Employee Name',
        'Date',
        'Day',
        'Status',
        'Check-In',
        'Check-Out',
        'Working Hours',
        'Break (Mins)',
        'Extra Time',
        'Location Verified',
      ],
    ];

    int index = 1;
    for (final r in records) {
      rows.add([
        index.toString(),
        r.employeeId,
        r.employeeName,
        dateStr,
        dayName,
        r.status,
        r.checkIn,
        r.checkOut,
        r.workTime,
        r.totalBreakMinutes.toString(),
        r.extraTime,
        r.locationVerified ? 'Yes' : 'No',
      ]);
      index++;
    }

    final csvContent = [
      for (final row in rows) row.map(_escapeCsv).join(','),
    ].join('\r\n');

    final bytes = Uint8List.fromList(utf8.encode('\uFEFF$csvContent'));

    return UniversalFileSaver.saveFile(
      fileName: 'attendance_$dateStr.csv',
      bytes: bytes,
      mimeType: 'text/csv',
    );
  }

  /// Generates and previews/prints a daily attendance PDF report.
  static Future<bool> previewOrPrintPdf({
    required BuildContext context,
    required List<AttendanceRecord> records,
    required DateTime selectedDate,
    Map<String, dynamic>? stats,
    String? employeeFilterName,
  }) async {
    if (records.isEmpty) {
      throw Exception('No attendance records available to export.');
    }

    final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);
    final pdfBytes = await generateDailyPdfReport(
      records: records,
      selectedDate: selectedDate,
      stats: stats,
      employeeFilterName: employeeFilterName,
    );

    await Printing.layoutPdf(
      name: 'attendance_report_$dateStr.pdf',
      onLayout: (PdfPageFormat format) async => pdfBytes,
    );

    return true;
  }

  /// Saves the daily attendance PDF report directly as a file.
  static Future<String> downloadPdf({
    required List<AttendanceRecord> records,
    required DateTime selectedDate,
    Map<String, dynamic>? stats,
    String? employeeFilterName,
  }) async {
    if (records.isEmpty) {
      throw Exception('No attendance records available to export.');
    }

    final dateStr = DateFormat('yyyy-MM-dd').format(selectedDate);
    final pdfBytes = await generateDailyPdfReport(
      records: records,
      selectedDate: selectedDate,
      stats: stats,
      employeeFilterName: employeeFilterName,
    );

    return UniversalFileSaver.saveFile(
      fileName: 'attendance_report_$dateStr.pdf',
      bytes: pdfBytes,
      mimeType: 'application/pdf',
    );
  }

  // ==========================================
  // MONTHLY EXPORT METHODS
  // ==========================================

  /// Exports monthly attendance records to a CSV file.
  static Future<String> exportMonthlyToCsv({
    required List<AttendanceRecord> records,
    required String monthYear,
    String? employeeFilterName,
  }) async {
    if (records.isEmpty) {
      throw Exception('No attendance records available for $monthYear.');
    }

    final monthSlug = monthYear.toLowerCase().replaceAll(' ', '_');

    final rows = <List<String>>[
      [
        'S.No',
        'Date',
        'Day',
        'Employee ID',
        'Employee Name',
        'Status',
        'Check-In',
        'Check-Out',
        'Working Hours',
        'Break (Mins)',
        'Extra Time',
        'Location Verified',
      ],
    ];

    int index = 1;
    for (final r in records) {
      final dayName = DateFormat('EEEE').format(r.date);
      rows.add([
        index.toString(),
        r.dateKey,
        dayName,
        r.employeeId,
        r.employeeName,
        r.status,
        r.checkIn,
        r.checkOut,
        r.workTime,
        r.totalBreakMinutes.toString(),
        r.extraTime,
        r.locationVerified ? 'Yes' : 'No',
      ]);
      index++;
    }

    final csvContent = [
      for (final row in rows) row.map(_escapeCsv).join(','),
    ].join('\r\n');

    final bytes = Uint8List.fromList(utf8.encode('\uFEFF$csvContent'));

    return UniversalFileSaver.saveFile(
      fileName: 'attendance_monthly_$monthSlug.csv',
      bytes: bytes,
      mimeType: 'text/csv',
    );
  }

  /// Previews or prints a monthly attendance PDF report.
  static Future<bool> previewOrPrintMonthlyPdf({
    required BuildContext context,
    required List<AttendanceRecord> records,
    required String monthYear,
    Map<String, dynamic>? stats,
    String? employeeFilterName,
  }) async {
    if (records.isEmpty) {
      throw Exception('No attendance records available for $monthYear.');
    }

    final monthSlug = monthYear.toLowerCase().replaceAll(' ', '_');
    final pdfBytes = await generateMonthlyPdfReport(
      records: records,
      monthYear: monthYear,
      stats: stats,
      employeeFilterName: employeeFilterName,
    );

    await Printing.layoutPdf(
      name: 'attendance_monthly_report_$monthSlug.pdf',
      onLayout: (PdfPageFormat format) async => pdfBytes,
    );

    return true;
  }

  /// Downloads monthly attendance PDF report directly as a file.
  static Future<String> downloadMonthlyPdf({
    required List<AttendanceRecord> records,
    required String monthYear,
    Map<String, dynamic>? stats,
    String? employeeFilterName,
  }) async {
    if (records.isEmpty) {
      throw Exception('No attendance records available for $monthYear.');
    }

    final monthSlug = monthYear.toLowerCase().replaceAll(' ', '_');
    final pdfBytes = await generateMonthlyPdfReport(
      records: records,
      monthYear: monthYear,
      stats: stats,
      employeeFilterName: employeeFilterName,
    );

    return UniversalFileSaver.saveFile(
      fileName: 'attendance_monthly_report_$monthSlug.pdf',
      bytes: pdfBytes,
      mimeType: 'application/pdf',
    );
  }

  // ==========================================
  // PDF BUILDER UTILITIES
  // ==========================================

  /// Generates the raw PDF bytes for a daily attendance report.
  static Future<Uint8List> generateDailyPdfReport({
    required List<AttendanceRecord> records,
    required DateTime selectedDate,
    Map<String, dynamic>? stats,
    String? employeeFilterName,
  }) async {
    final dateFormatted = DateFormat('dd MMMM yyyy').format(selectedDate);
    final dayFormatted = DateFormat('EEEE').format(selectedDate);

    return _buildPdfDocument(
      records: records,
      reportTitle: 'Daily Attendance Report - $dateFormatted ($dayFormatted)',
      stats: stats,
      employeeFilterName: employeeFilterName,
      showDateColumn: false,
    );
  }

  /// Generates the raw PDF bytes for a monthly attendance report.
  static Future<Uint8List> generateMonthlyPdfReport({
    required List<AttendanceRecord> records,
    required String monthYear,
    Map<String, dynamic>? stats,
    String? employeeFilterName,
  }) async {
    return _buildPdfDocument(
      records: records,
      reportTitle: 'Monthly Attendance Report - $monthYear',
      stats: stats,
      employeeFilterName: employeeFilterName,
      showDateColumn: true,
    );
  }

  static Future<Uint8List> _buildPdfDocument({
    required List<AttendanceRecord> records,
    required String reportTitle,
    Map<String, dynamic>? stats,
    String? employeeFilterName,
    required bool showDateColumn,
  }) async {
    final pdf = pw.Document();
    final nowFormatted = DateFormat('dd/MM/yyyy hh:mm a').format(DateTime.now());

    final presentCount = stats?['present'] ??
        records.where((r) => r.isPresent).length;
    final halfDayCount = stats?['halfDay'] ??
        records.where((r) => r.isHalfDay).length;
    final leaveCount = stats?['leave'] ??
        records.where((r) => r.isOnLeave).length;
    final absentCount = stats?['absent'] ??
        records.where((r) => r.isAbsent).length;
    final weekOffCount = stats?['weekOff'] ??
        records.where((r) => r.isWeekOff).length;

    final primaryColor = PdfColor.fromHex('#2563EB');
    final darkHeader = PdfColor.fromHex('#0F172A');
    final lightGrey = PdfColor.fromHex('#F8FAFC');
    final borderGrey = PdfColor.fromHex('#E2E8F0');
    final textDark = PdfColor.fromHex('#1E293B');
    final textMuted = PdfColor.fromHex('#64748B');

    // Status colors
    final greenColor = PdfColor.fromHex('#10B981');
    final amberColor = PdfColor.fromHex('#F59E0B');
    final purpleColor = PdfColor.fromHex('#8B5CF6');
    final redColor = PdfColor.fromHex('#EF4444');
    final blueColor = PdfColor.fromHex('#3B82F6');

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(22),
        header: (pw.Context context) {
          return pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 10),
            padding: const pw.EdgeInsets.only(bottom: 8),
            decoration: pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColor.fromHex('#CBD5E1'), width: 1),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'DOT SHOT ATTENDANCE SYSTEM',
                      style: pw.TextStyle(
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                        color: primaryColor,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      reportTitle,
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        color: textDark,
                      ),
                    ),
                    if (employeeFilterName != null && employeeFilterName.isNotEmpty)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 2),
                        child: pw.Text(
                          'Filtered by Employee: $employeeFilterName',
                          style: pw.TextStyle(fontSize: 9, color: textMuted),
                        ),
                      ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Generated: $nowFormatted',
                      style: pw.TextStyle(fontSize: 8, color: textMuted),
                    ),
                    pw.Text(
                      'Total Records: ${records.length}',
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: textDark,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
        footer: (pw.Context context) {
          return pw.Container(
            margin: const pw.EdgeInsets.only(top: 8),
            padding: const pw.EdgeInsets.only(top: 6),
            decoration: pw.BoxDecoration(
              border: pw.Border(
                top: pw.BorderSide(color: borderGrey, width: 0.5),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Dot Shot Admin Portal | Confidential Attendance Record',
                  style: pw.TextStyle(fontSize: 8, color: textMuted),
                ),
                pw.Text(
                  'Page ${context.pageNumber} of ${context.pagesCount}',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                    color: textMuted,
                  ),
                ),
              ],
            ),
          );
        },
        build: (pw.Context context) {
          return [
            // KPI Summary Row
            pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 10),
              padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: pw.BoxDecoration(
                color: lightGrey,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                border: pw.Border.all(color: borderGrey, width: 0.8),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                children: [
                  _buildPdfStatItem('Present', '$presentCount', greenColor),
                  _buildPdfDivider(),
                  _buildPdfStatItem('Half Day', '$halfDayCount', amberColor),
                  _buildPdfDivider(),
                  _buildPdfStatItem('Leave', '$leaveCount', purpleColor),
                  _buildPdfDivider(),
                  _buildPdfStatItem('Absent', '$absentCount', redColor),
                  _buildPdfDivider(),
                  _buildPdfStatItem('Week Off', '$weekOffCount', blueColor),
                  _buildPdfDivider(),
                  _buildPdfStatItem('Total Listed', '${records.length}', textDark),
                ],
              ),
            ),

            // Table of records
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(
                color: borderGrey,
                width: 0.5,
              ),
              headerStyle: pw.TextStyle(
                fontSize: 8,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: pw.BoxDecoration(
                color: darkHeader,
              ),
              headerHeight: 20,
              cellHeight: 18,
              cellAlignments: {
                0: pw.Alignment.center,
                if (showDateColumn) 1: pw.Alignment.center,
                if (showDateColumn) 2: pw.Alignment.centerLeft,
                if (showDateColumn) 3: pw.Alignment.centerLeft,
                if (showDateColumn) 4: pw.Alignment.center,
                if (showDateColumn) 5: pw.Alignment.center,
                if (showDateColumn) 6: pw.Alignment.center,
                if (showDateColumn) 7: pw.Alignment.center,
                if (showDateColumn) 8: pw.Alignment.center,
                if (showDateColumn) 9: pw.Alignment.center,
                if (showDateColumn) 10: pw.Alignment.center,
                if (!showDateColumn) 1: pw.Alignment.centerLeft,
                if (!showDateColumn) 2: pw.Alignment.centerLeft,
                if (!showDateColumn) 3: pw.Alignment.center,
                if (!showDateColumn) 4: pw.Alignment.center,
                if (!showDateColumn) 5: pw.Alignment.center,
                if (!showDateColumn) 6: pw.Alignment.center,
                if (!showDateColumn) 7: pw.Alignment.center,
                if (!showDateColumn) 8: pw.Alignment.center,
                if (!showDateColumn) 9: pw.Alignment.center,
              },
              cellStyle: pw.TextStyle(
                fontSize: 7.5,
                color: textDark,
              ),
              rowDecoration: const pw.BoxDecoration(
                color: PdfColors.white,
              ),
              headers: showDateColumn
                  ? <String>[
                      '#',
                      'Date',
                      'Emp ID',
                      'Employee Name',
                      'Status',
                      'In',
                      'Out',
                      'Hours',
                      'Break',
                      'Extra',
                      'Verified',
                    ]
                  : <String>[
                      '#',
                      'Emp ID',
                      'Employee Name',
                      'Status',
                      'Check-In',
                      'Check-Out',
                      'Work Hours',
                      'Break',
                      'Extra',
                      'Verified',
                    ],
              data: List<List<String>>.generate(records.length, (index) {
                final r = records[index];
                if (showDateColumn) {
                  return [
                    (index + 1).toString(),
                    r.dateKey,
                    r.employeeId,
                    r.employeeName,
                    r.status,
                    r.checkIn,
                    r.checkOut,
                    r.workTime,
                    '${r.totalBreakMinutes}m',
                    r.extraTime,
                    r.locationVerified ? 'Yes' : 'No',
                  ];
                }
                return [
                  (index + 1).toString(),
                  r.employeeId,
                  r.employeeName,
                  r.status,
                  r.checkIn,
                  r.checkOut,
                  r.workTime,
                  '${r.totalBreakMinutes}m',
                  r.extraTime,
                  r.locationVerified ? 'Yes' : 'No',
                ];
              }),
            ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  static pw.Widget _buildPdfStatItem(String label, String value, PdfColor color) {
    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 11,
            fontWeight: pw.FontWeight.bold,
            color: color,
          ),
        ),
        pw.SizedBox(height: 1),
        pw.Text(
          label,
          style: pw.TextStyle(
            fontSize: 7,
            color: PdfColor.fromHex('#64748B'),
          ),
        ),
      ],
    );
  }

  static pw.Widget _buildPdfDivider() {
    return pw.Container(
      height: 18,
      width: 0.5,
      color: PdfColor.fromHex('#CBD5E1'),
    );
  }
}
