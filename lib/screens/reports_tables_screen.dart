import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart' as intl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/services.dart';

import 'package:universal_html/html.dart' as html;
import 'package:printing/printing.dart';

import 'package:hive_flutter/hive_flutter.dart';
import '../models/attendance.dart';
import '../widgets/custom_app_bar.dart';

class ReportsTablesScreen extends StatefulWidget {
  final List<DailyRecord> records;
  final DateTime selectedMonth;

  const ReportsTablesScreen({
    super.key,
    required this.records,
    required this.selectedMonth,
  });

  @override
  State<ReportsTablesScreen> createState() => _ReportsTablesScreenState();
}

class _ReportsTablesScreenState extends State<ReportsTablesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: CustomWosoolAppBar(
        title: "جداول تقارير ${intl.DateFormat('MMM', 'ar').format(widget.selectedMonth)}",
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Colors.white, size: 22),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon:
                const Icon(Icons.picture_as_pdf, color: Colors.white, size: 26),
            onPressed: () => _showPdfSelectionMenu(context),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: const Color(0xFF4A80F0),
            child: TabBar(
              controller: _tabController,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              indicatorColor: Colors.amberAccent,
              tabs: const [
                Tab(text: "تقرير السيارة"),
                Tab(text: "تقرير العمال"),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildCarReportTab(),
                _buildWorkersReportTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCarReportTab() {
    double totalAttendance = 0;
    double totalMoney = 0;
    Map<String, double> driverTotals = {};

    List<DataRow> rows = widget.records.map((r) {
      double att = r.workersStatus.values.fold(0.0, (sum, v) {
        if (v == 1.1 || v == 1.0) return sum + 1.0;
        if (v == 0.5 || v == 0.6) return sum + 0.5;
        return sum + v;
      });
      double money = att * r.priceAtTime;

      totalAttendance += att;
      totalMoney += money;

      String dName = r.driverName.trim();
      if (dName.isEmpty) dName = "غير محدد";

      driverTotals[dName] = (driverTotals[dName] ?? 0.0) + money;

      return DataRow(cells: [
        DataCell(Text(intl.DateFormat('MM/dd').format(r.date))),
        DataCell(Text(dName)),
        DataCell(Text(att.toStringAsFixed(1))),
        DataCell(Text("${money.toStringAsFixed(1)} ج")),
        DataCell(Text(r.dailyNote ?? "-",
            style: const TextStyle(fontSize: 12),
            overflow: TextOverflow.ellipsis)),
      ]);
    }).toList();

    return Column(
      children: [
        Expanded(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: SingleChildScrollView(
              scrollDirection: Axis.vertical,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(
                      Colors.blueAccent.withValues(alpha: 0.1)),
                  columns: const [
                    DataColumn(label: Text('التاريخ', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('السائق', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('الحضور', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('المبلغ', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('ملاحظات', style: TextStyle(fontWeight: FontWeight.bold))),
                  ],
                  rows: rows,
                ),
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(16),
          color: Theme.of(context).cardColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text("إجمالي الحضور: ${totalAttendance.toStringAsFixed(1)}",
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  Text("إجمالي المبلغ: ${totalMoney.toStringAsFixed(1)} ج.م",
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Colors.blueAccent)),
                ],
              ),
              if (driverTotals.isNotEmpty) ...[
                const Divider(height: 20, thickness: 1),
                const Text("تفصيل حصص السائقين المستحقة:",
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Colors.blueAccent)),
                const SizedBox(height: 8),
                ...driverTotals.entries.map((entry) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          entry.key,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                        Text(
                          "${entry.value.toStringAsFixed(1)} ج.م",
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: Colors.green),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWorkersReportTab() {
    Map<String, double> workerTotals = {};

    for (var record in widget.records) {
      record.workersStatus.forEach((name, v) {
        double val = 0;
        if (v == 1.1 || v == 1.0) {
          val = 1.0;
        } else if (v == 0.5 || v == 0.6) {
          val = 0.5;
        } else {
          val = v;
        }
        
        workerTotals[name] = (workerTotals[name] ?? 0.0) + val;
      });
    }

    if (workerTotals.isEmpty) {
      return const Center(
        child: Text(
          "لا توجد بيانات للعمال في هذا الشهر",
          style: TextStyle(fontSize: 18, color: Colors.grey),
        ),
      );
    }

    List<DataRow> workerRows = workerTotals.entries.map((entry) {
      return DataRow(cells: [
        DataCell(Text(entry.key, style: const TextStyle(fontWeight: FontWeight.bold))),
        DataCell(Text(entry.value.toStringAsFixed(1))),
      ]);
    }).toList();

    return Column(
      children: [
        Expanded(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: SingleChildScrollView(
              scrollDirection: Axis.vertical,
              child: SizedBox(
                width: double.infinity,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(
                      Colors.blueAccent.withValues(alpha: 0.1)),
                  columns: const [
                    DataColumn(label: Text('اسم العامل', style: TextStyle(fontWeight: FontWeight.bold))),
                    DataColumn(label: Text('عدد أيام الحضور', style: TextStyle(fontWeight: FontWeight.bold))),
                  ],
                  rows: workerRows,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _showPdfSelectionMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              "اختر نوع التقرير",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                fontFamily: 'Amiri',
              ),
            ),
            const SizedBox(height: 15),
            ListTile(
              leading: const Icon(Icons.directions_car, color: Color(0xFF4A80F0)),
              title: const Text("تقرير النقل الشهري", style: TextStyle(fontFamily: 'Amiri', fontWeight: FontWeight.bold)),
              onTap: () {
                Navigator.pop(context);
                _generateAndShareCarPdf(widget.records);
              },
            ),
            ListTile(
              leading: const Icon(Icons.people_alt, color: Colors.green),
              title: const Text("تقرير مفصل - حركة العمال", style: TextStyle(fontFamily: 'Amiri', fontWeight: FontWeight.bold)),
              onTap: () {
                Navigator.pop(context);
                _generateDetailedMovementPdf(widget.records);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _generateAndShareCarPdf(List<DailyRecord> records) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final pdf = pw.Document();
      final fontData = await rootBundle.load("assets/fonts/Amiri-Regular.ttf");
      final boldFontData = await rootBundle.load("assets/fonts/Amiri-Bold.ttf");
      final ttfRegular = pw.Font.ttf(fontData);
      final ttfBold = pw.Font.ttf(boldFontData);

      double monthlyTotalMoney = 0;
      double monthlyTotalAttendance = 0;

      // Map لتجميع البيانات لكل سائق
      Map<String, double> driverTotals = {};

      List<List<String>> tableData = records.map((r) {
        double att = r.workersStatus.values.fold(0.0, (sum, v) {
          if (v == 1.1 || v == 1.0) return sum + 1.0;
          if (v == 0.5 || v == 0.6) return sum + 0.5;
          return sum + v;
        });
        double money = att * r.priceAtTime;

        monthlyTotalAttendance += att;
        monthlyTotalMoney += money;

        // جلب اسم السائق وتنظيف الفراغات
        String dName = r.driverName.trim();
        if (dName.isEmpty) dName = "غير محدد";

        // إضافة المبلغ لحصة السائق في الـ Map
        driverTotals[dName] = (driverTotals[dName] ?? 0.0) + money;

        return [
          intl.DateFormat('yyyy/MM/dd').format(r.date),
          att.toStringAsFixed(1),
          dName,
          "${money.toStringAsFixed(1)} ج.م",
          r.dailyNote ?? "-",
        ];
      }).toList();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          theme: pw.ThemeData.withFont(base: ttfRegular, bold: ttfBold),
          textDirection: pw.TextDirection.rtl,
          build: (context) => [
            pw.Center(
                child: pw.Text(
                    "تقرير وصول - ${intl.DateFormat('MMMM yyyy', 'ar').format(widget.selectedMonth)}",
                    style: pw.TextStyle(fontSize: 20, font: ttfBold))),
            pw.SizedBox(height: 20),
            pw.TableHelper.fromTextArray(
              headers: ["التاريخ", "الحضور", "السائق", "المبلغ", "ملاحظات"],
              data: tableData,
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColors.blueAccent),
              headerStyle: pw.TextStyle(color: PdfColors.white, font: ttfBold),
              cellStyle: pw.TextStyle(font: ttfRegular),
              cellAlignment: pw.Alignment.center,
              columnWidths: {
                0: const pw.FlexColumnWidth(1.2),
                1: const pw.FlexColumnWidth(1),
                2: const pw.FlexColumnWidth(1.5),
                3: const pw.FlexColumnWidth(1.2),
                4: const pw.FlexColumnWidth(2),
              },
            ),
            pw.SizedBox(height: 20),
            pw.Divider(),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                    "إجمالي الحضور: ${monthlyTotalAttendance.toStringAsFixed(1)}",
                    style: pw.TextStyle(font: ttfBold, fontSize: 14)),
                pw.Text(
                    "إجمالي المبلغ: ${monthlyTotalMoney.toStringAsFixed(1)} ج.م",
                    style: pw.TextStyle(
                        font: ttfBold,
                        fontSize: 14,
                        color: PdfColors.blueAccent)),
              ],
            ),
            pw.SizedBox(height: 15),

            // قسم حصص السائقين المجمع
            if (driverTotals.isNotEmpty) ...[
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey100,
                  border: pw.Border.all(color: PdfColors.grey300),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      "تفصيل حصص السائقين المستحقة:",
                      style: pw.TextStyle(
                        font: ttfBold,
                        fontSize: 14,
                        color: PdfColors.blue800,
                      ),
                    ),
                    pw.SizedBox(height: 5),
                    pw.Divider(color: PdfColors.grey400, thickness: 0.5),
                    ...driverTotals.entries.map((entry) {
                      return pw.Padding(
                        padding: const pw.EdgeInsets.symmetric(vertical: 2),
                        child: pw.Row(
                          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                          children: [
                            pw.Text(
                              entry.key,
                              style:
                                  pw.TextStyle(font: ttfRegular, fontSize: 12),
                            ),
                            pw.Text(
                              "${entry.value.toStringAsFixed(1)} ج.م",
                              style: pw.TextStyle(
                                font: ttfBold,
                                fontSize: 12,
                                color: PdfColors.green700,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ],
        ),
      );

      final Uint8List pdfBytes = await pdf.save();
      if (mounted) Navigator.pop(context);

      if (kIsWeb) {
        final blob = html.Blob([pdfBytes], 'application/pdf');
        final url = html.Url.createObjectUrlFromBlob(blob);
        html.AnchorElement(href: url)
          ..setAttribute("download",
              "report_${intl.DateFormat('yyyy_MM').format(widget.selectedMonth)}.pdf")
          ..click();
        html.Url.revokeObjectUrl(url);
      } else {
        final directory = await getTemporaryDirectory();
        final File file = File("${directory.path}/report.pdf");
        await file.writeAsBytes(pdfBytes);
        await Share.shareXFiles([XFile(file.path)]);
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("خطأ: $e")),
        );
      }
    }
  }

  Future<void> _generateDetailedMovementPdf(List<DailyRecord> records) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final pdf = pw.Document();
      final fontData = await rootBundle.load("assets/fonts/Amiri-Regular.ttf");
      final boldFontData = await rootBundle.load("assets/fonts/Amiri-Bold.ttf");
      final ttfRegular = pw.Font.ttf(fontData);
      final ttfBold = pw.Font.ttf(boldFontData);

      // تحميل خط الأيقونات (Material Icons)
      final iconsFont = await PdfGoogleFonts.materialIcons();
      final iconCheck = pw.IconData(0xe5ca);
      final iconClose = pw.IconData(0xe5cd);
      
      // جلب العمال الدائمين من الإعدادات للحفاظ على الترتيب المعتمد في التطبيق
      final settingsBox = Hive.box('settings');
      List<String> permanentWorkers = settingsBox.get('workers', defaultValue: <String>[]).cast<String>();
      
      // جلب كل العمال المذكورين في السجلات المختارة (هذا الشهر)
      Set<String> allWorkersSet = {};
      for (var r in records) {
        allWorkersSet.addAll(r.workersStatus.keys);
      }
      
      // بناء القائمة النهائية: العمال الدائمون أولاً (بترتيبهم)، ثم العمال المؤقتون (بترتيب ظهورهم)
      List<String> orderedWorkers = [...permanentWorkers];
      for (var r in records) {
        for (var worker in r.workersStatus.keys) {
          if (!orderedWorkers.contains(worker)) {
            orderedWorkers.add(worker);
          }
        }
      }
      
      // الاحتفاظ فقط بالعمال الذين لديهم سجل حضور في هذه الفترة
      orderedWorkers.retainWhere((worker) => allWorkersSet.contains(worker));

      // ترتيب السجلات بالتاريخ
      records.sort((a, b) => a.date.compareTo(b.date));

      for (var record in records) {
        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            theme: pw.ThemeData.withFont(base: ttfRegular, bold: ttfBold),
            textDirection: pw.TextDirection.rtl,
            build: (pw.Context context) {
              int serial = 1;
              double dailyTotal = 0;
              
              List<List<dynamic>> tableData = orderedWorkers.map((worker) {
                double status = record.workersStatus[worker] ?? 0.0;
                double val = 0;
                if (status == 1.1 || status == 1.0) {
                  val = 1.0;
                } else if (status == 0.5 || status == 0.6) {
                  val = 0.5;
                } else {
                  val = status;
                }
                
                dailyTotal += val;
                
                bool isZahab = status == 0.5 || status == 1.1 || status == 1.0;
                bool isOuda = status == 0.6 || status == 1.1 || status == 1.0;

                return [
                  pw.Text(""), // ملاحظات
                  pw.Icon(
                    isOuda ? iconCheck : iconClose,
                    font: iconsFont,
                    color: isOuda ? PdfColors.green : PdfColors.red,
                    size: 15,
                  ),
                  pw.Icon(
                    isZahab ? iconCheck : iconClose,
                    font: iconsFont,
                    color: isZahab ? PdfColors.green : PdfColors.red,
                    size: 15,
                  ),
                  pw.Text(worker),
                  pw.Text("${serial++}"),
                ];
              }).toList();

              return pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Center(
                    child: pw.Text(
                      "حركة العمال ليوم ${intl.DateFormat('yyyy/MM/dd').format(record.date)}",
                      style: pw.TextStyle(font: ttfBold, fontSize: 18),
                    ),
                  ),
                  pw.SizedBox(height: 20),
                  pw.Table(
                    border: pw.TableBorder.all(color: PdfColors.grey400),
                    columnWidths: {
                      0: const pw.FlexColumnWidth(2),
                      1: const pw.FixedColumnWidth(50),
                      2: const pw.FixedColumnWidth(50),
                      3: const pw.FlexColumnWidth(3),
                      4: const pw.FixedColumnWidth(30),
                    },
                    children: [
                      // Header Row
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(color: PdfColors.grey300),
                        children: [
                          pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Center(child: pw.Text("ملاحظات", style: pw.TextStyle(font: ttfBold)))),
                          pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Center(child: pw.Text("عودة", style: pw.TextStyle(font: ttfBold)))),
                          pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Center(child: pw.Text("ذهاب", style: pw.TextStyle(font: ttfBold)))),
                          pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Center(child: pw.Text("إسم", style: pw.TextStyle(font: ttfBold)))),
                          pw.Padding(padding: const pw.EdgeInsets.all(5), child: pw.Center(child: pw.Text("م", style: pw.TextStyle(font: ttfBold)))),
                        ],
                      ),
                      // Data Rows
                      ...tableData.map((row) {
                        return pw.TableRow(
                          children: row.map((cell) {
                            return pw.Padding(
                              padding: const pw.EdgeInsets.all(5),
                              child: pw.Center(child: cell as pw.Widget),
                            );
                          }).toList(),
                        );
                      }),
                    ],
                  ),
                  pw.SizedBox(height: 20),
                  pw.Container(
                    alignment: pw.Alignment.centerLeft,
                    child: pw.Text(
                      "إجمالي الحضور: ${dailyTotal.toStringAsFixed(1)}",
                      style: pw.TextStyle(font: ttfBold, fontSize: 14),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      }

      final Uint8List pdfBytes = await pdf.save();
      if (mounted) Navigator.pop(context);

      if (kIsWeb) {
        final blob = html.Blob([pdfBytes], 'application/pdf');
        final url = html.Url.createObjectUrlFromBlob(blob);
        html.AnchorElement(href: url)
          ..setAttribute("download",
              "detailed_report_${intl.DateFormat('yyyy_MM').format(widget.selectedMonth)}.pdf")
          ..click();
        html.Url.revokeObjectUrl(url);
      } else {
        final directory = await getTemporaryDirectory();
        final File file = File("${directory.path}/detailed_report.pdf");
        await file.writeAsBytes(pdfBytes);
        await Share.shareXFiles([XFile(file.path)]);
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("خطأ: $e")),
        );
      }
    }
  }
}
