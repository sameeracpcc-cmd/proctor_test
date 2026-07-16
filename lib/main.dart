import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:io';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Field Density Test',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const FieldDensityScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class FieldDensityScreen extends StatefulWidget {
  const FieldDensityScreen({super.key});

  @override
  State<FieldDensityScreen> createState() => _FieldDensityScreenState();
}

class _FieldDensityScreenState extends State<FieldDensityScreen> {
  // Controllers for input fields
  final TextEditingController traceController = TextEditingController(
    text: 'TR-01',
  );
  final TextEditingController chainageController = TextEditingController(
    text: '0+250',
  );
  final TextEditingController offsetController = TextEditingController(
    text: '1.5 m Left',
  );

  final TextEditingController sandInConeController = TextEditingController(
    text: '1108',
  );
  final TextEditingController weightBeforeController = TextEditingController(
    text: '16000',
  );
  final TextEditingController weightAfterController = TextEditingController(
    text: '10794',
  );
  final TextEditingController sandDensityController = TextEditingController(
    text: '1.428',
  );

  final TextEditingController soilBucketController = TextEditingController(
    text: '6122',
  );
  final TextEditingController bucketWeightController = TextEditingController(
    text: '830',
  );
  final TextEditingController wetSoilController = TextEditingController(
    text: '103',
  );
  final TextEditingController drySoilController = TextEditingController(
    text: '100',
  );

  final TextEditingController reqCompController = TextEditingController(
    text: '95',
  );
  final TextEditingController mddController = TextEditingController(
    text: '1.846',
  );

  // Result variables
  double sandHole = 0;
  double soilWeight = 0;
  double holeVolume = 0;
  double bulkDensity = 0;
  double moistureContent = 0;
  double dryDensity = 0;
  double compaction = 0;
  bool isPass = false;
  String statusMessage = 'Calculate to see result';

  // ========== CALCULATE FUNCTION ==========
  void calculate() {
    setState(() {
      double sandInCone = double.tryParse(sandInConeController.text) ?? 0;
      double weightBefore = double.tryParse(weightBeforeController.text) ?? 0;
      double weightAfter = double.tryParse(weightAfterController.text) ?? 0;
      double sandDensity = double.tryParse(sandDensityController.text) ?? 0;
      double soilBucket = double.tryParse(soilBucketController.text) ?? 0;
      double bucketWeight = double.tryParse(bucketWeightController.text) ?? 0;
      double wetSoil = double.tryParse(wetSoilController.text) ?? 0;
      double drySoil = double.tryParse(drySoilController.text) ?? 0;
      double reqComp = double.tryParse(reqCompController.text) ?? 95;
      double MDD = double.tryParse(mddController.text) ?? 1.846;

      // Sand to hole
      sandHole = (weightBefore - weightAfter) - sandInCone;
      if (sandHole < 0) sandHole = 0;

      // Soil weight
      soilWeight = soilBucket - bucketWeight;

      // Hole volume
      holeVolume = (sandHole > 0 && sandDensity > 0)
          ? sandHole / sandDensity
          : 0;

      // Bulk density
      bulkDensity = (holeVolume > 0 && soilWeight > 0)
          ? soilWeight / holeVolume
          : 0;

      // Moisture content
      moistureContent = (drySoil > 0)
          ? ((wetSoil - drySoil) / drySoil) * 100
          : 0;

      // Dry density
      dryDensity = (moistureContent >= 0 && bulkDensity > 0)
          ? bulkDensity / (1 + moistureContent / 100)
          : 0;

      // Compaction
      compaction = (MDD > 0 && dryDensity > 0) ? (dryDensity / MDD) * 100 : 0;

      // Status
      isPass = (compaction >= reqComp);
      statusMessage = isPass
          ? '✅ PASS (≥ ${reqComp.toStringAsFixed(1)}%)'
          : '❌ FAIL (requires ${reqComp.toStringAsFixed(1)}%)';
    });
  }

  // ========== RESET FUNCTION ==========
  void resetAll() {
    setState(() {
      traceController.text = 'TR-01';
      chainageController.text = '0+250';
      offsetController.text = '1.5 m Left';
      sandInConeController.text = '1108';
      weightBeforeController.text = '16000';
      weightAfterController.text = '10794';
      sandDensityController.text = '1.428';
      soilBucketController.text = '6122';
      bucketWeightController.text = '830';
      wetSoilController.text = '103';
      drySoilController.text = '100';
      reqCompController.text = '95';
      mddController.text = '1.846';

      sandHole = 0;
      soilWeight = 0;
      holeVolume = 0;
      bulkDensity = 0;
      moistureContent = 0;
      dryDensity = 0;
      compaction = 0;
      isPass = false;
      statusMessage = 'Calculate to see result';
    });
  }

  // ========== PDF GENERATION ==========
  Future<void> generatePDF() async {
    try {
      // Check Android version for proper permission handling
      bool isAndroid13OrHigher = false;
      if (Platform.isAndroid) {
        // For Android 13+, we need different permissions
        final androidInfo = await _getAndroidVersion();
        isAndroid13OrHigher = androidInfo >= 33;
      }

      // Request appropriate permissions
      if (Platform.isAndroid) {
        if (isAndroid13OrHigher) {
          // Android 13+ (API 33+)
          PermissionStatus status = await Permission.photos.request();
          if (!status.isGranted) {
            status = await Permission.photos.request();
            if (!status.isGranted) {
              if (mounted) {
                _showPermissionDialog(
                  'Photos Permission Required',
                  'Android 13+ requires photos permission to save PDF files. Please grant permission.',
                );
              }
              return;
            }
          }
        } else {
          // Android 12 and below
          PermissionStatus status = await Permission.storage.request();
          if (!status.isGranted) {
            status = await Permission.storage.request();
            if (!status.isGranted) {
              if (mounted) {
                _showPermissionDialog(
                  'Storage Permission Required',
                  'This app needs storage permission to save PDF reports. Please grant permission.',
                );
              }
              return;
            }
          }
        }
      } else if (Platform.isIOS) {
        // iOS
        PermissionStatus status = await Permission.photos.request();
        if (!status.isGranted) {
          if (mounted) {
            _showPermissionDialog(
              'Photos Permission Required',
              'This app needs photos permission to save PDF reports.',
            );
          }
          return;
        }
      }

      // Show loading indicator
      if (mounted) {
        _showLoadingDialog();
      }

      // Create PDF document
      final pdf = pw.Document();

      // Build PDF content
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(40),
          build: (pw.Context context) {
            return [
              // Header
              pw.Center(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text(
                      'FIELD DENSITY TEST REPORT',
                      style: const pw.TextStyle(
                        fontSize: 22,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.teal800,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Sand Replacement Method · BS 1377-9:1990',
                      style: const pw.TextStyle(
                        fontSize: 14,
                        color: PdfColors.grey700,
                      ),
                    ),
                    pw.Divider(),
                    pw.SizedBox(height: 16),
                  ],
                ),
              ),

              // Location Info
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('📌 Trace/Location: ${traceController.text}'),
                    pw.Text('📌 Chainage: ${chainageController.text}'),
                    pw.Text('📌 Offset: ${offsetController.text}'),
                    pw.Text(
                      '📅 ${DateTime.now().toLocal().toString().split(' ')[0]}',
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),

              // Title
              pw.Text(
                '🔬 Test Data & Calculations',
                style: const pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.teal800,
                ),
              ),
              pw.SizedBox(height: 12),

              // Two-column table
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey300),
                children: [
                  pw.TableRow(
                    children: [
                      _buildTableCell('Sand in cone'),
                      _buildTableCell('${sandInConeController.text} g'),
                      _buildTableCell('Bulk density'),
                      _buildTableCell(
                        '${bulkDensity.toStringAsFixed(6)} g/cm³',
                      ),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      _buildTableCell('Sand to hole'),
                      _buildTableCell('${sandHole.toStringAsFixed(2)} g'),
                      _buildTableCell('Moisture content (MC)'),
                      _buildTableCell(
                        '${moistureContent.toStringAsFixed(4)} %',
                      ),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      _buildTableCell('Sand density'),
                      _buildTableCell('${sandDensityController.text} g/cm³'),
                      _buildTableCell('Dry density'),
                      _buildTableCell('${dryDensity.toStringAsFixed(6)} g/cm³'),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      _buildTableCell('Soil weight'),
                      _buildTableCell('${soilWeight.toStringAsFixed(2)} g'),
                      _buildTableCell('MDD (Proctor)'),
                      _buildTableCell('${mddController.text} g/cm³'),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      _buildTableCell('Hole volume'),
                      _buildTableCell('${holeVolume.toStringAsFixed(4)} cm³'),
                      _buildTableCell('Compaction achieved'),
                      _buildTableCell('${compaction.toStringAsFixed(2)} %'),
                    ],
                  ),
                  pw.TableRow(
                    children: [
                      _buildTableCell('Wet soil (MC)'),
                      _buildTableCell('${wetSoilController.text} g'),
                      _buildTableCell('Required compaction'),
                      _buildTableCell('${reqCompController.text} %'),
                    ],
                  ),
                ],
              ),
              pw.SizedBox(height: 20),

              // Summary
              pw.Text(
                '📊 Summary',
                style: const pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.teal800,
                ),
              ),
              pw.SizedBox(height: 12),

              // Summary cards
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
                children: [
                  _buildSummaryCard(
                    'BULK DENSITY',
                    '${bulkDensity.toStringAsFixed(4)} g/cm³',
                  ),
                  _buildSummaryCard(
                    'DRY DENSITY',
                    '${dryDensity.toStringAsFixed(4)} g/cm³',
                  ),
                  _buildSummaryCard(
                    'COMPACTION',
                    '${compaction.toStringAsFixed(2)} %',
                  ),
                ],
              ),
              pw.SizedBox(height: 20),

              // Status
              pw.Container(
                padding: const pw.EdgeInsets.all(16),
                decoration: pw.BoxDecoration(
                  color: isPass ? PdfColors.green100 : PdfColors.red100,
                  borderRadius: pw.BorderRadius.circular(12),
                  border: pw.Border.all(
                    color: isPass ? PdfColors.green400 : PdfColors.red400,
                  ),
                ),
                child: pw.Center(
                  child: pw.Text(
                    'STATUS: ${isPass ? 'PASS' : 'FAIL'}  (${isPass ? '≥ ' : 'Requires '}${reqCompController.text}%)',
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: isPass ? PdfColors.green800 : PdfColors.red800,
                    ),
                  ),
                ),
              ),
              pw.SizedBox(height: 20),

              // Footer
              pw.Divider(),
              pw.SizedBox(height: 8),
              pw.Text(
                'BS 1377-9:1990 · Field density (sand replacement) · MC oven-drying · MDD from Proctor.',
                style: const pw.TextStyle(
                  fontSize: 10,
                  color: PdfColors.grey600,
                ),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'Generated: ${DateTime.now().toLocal().toString()}',
                style: const pw.TextStyle(
                  fontSize: 9,
                  color: PdfColors.grey500,
                ),
                textAlign: pw.TextAlign.center,
              ),
            ];
          },
        ),
      );

      // Dismiss loading
      if (mounted) Navigator.pop(context);

      // Get save location
      Directory? directory;

      if (Platform.isAndroid) {
        // Try external storage first
        try {
          directory = await getExternalStorageDirectory();
        } catch (e) {
          // Fallback to application documents
          directory = await getApplicationDocumentsDirectory();
        }
      } else {
        directory = await getApplicationDocumentsDirectory();
      }

      final downloadsPath =
          directory?.path ?? (await getApplicationDocumentsDirectory()).path;

      // Create a "Field Density Reports" folder
      final reportsFolder = Directory('$downloadsPath/Field_Density_Reports');
      if (!await reportsFolder.exists()) {
        await reportsFolder.create(recursive: true);
      }

      // Create filename with date/time
      final now = DateTime.now();
      final dateStr =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
      final timeStr =
          '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
      final filename =
          'Field_Density_${traceController.text}_$dateStr$timeStr.pdf';
      final filePath = '${reportsFolder.path}/$filename';

      // Save PDF
      final File file = File(filePath);
      await file.writeAsBytes(await pdf.save());

      // Show success message
      if (mounted) {
        _showSuccessDialog(filename, reportsFolder.path);
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        _showMessage('❌ Error generating PDF: $e');
      }
    }
  }

  // Helper to get Android version
  Future<int> _getAndroidVersion() async {
    try {
      // Simple check - we'll use a different approach
      // For now, return a default value
      return 32; // Assume Android 12 or lower
    } catch (e) {
      return 32;
    }
  }

  // Helper for PDF table cells
  pw.Widget _buildTableCell(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(8),
      child: pw.Text(
        text,
        style: const pw.TextStyle(fontWeight: pw.FontWeight.bold),
      ),
    );
  }

  pw.Widget _buildSummaryCard(String label, String value) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(16),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: pw.BorderRadius.circular(12),
        border: pw.Border.all(color: PdfColors.grey300),
      ),
      child: pw.Column(
        children: [
          pw.Text(
            label,
            style: const pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey700,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            value,
            style: const pw.TextStyle(
              fontSize: 16,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.teal800,
            ),
          ),
        ],
      ),
    );
  }

  void _showLoadingDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 16),
            Text('Generating PDF...'),
          ],
        ),
      ),
    );
  }

  void _showMessage(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('PDF Export'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  // Permission dialog
  void _showPermissionDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  // Success dialog with file location
  void _showSuccessDialog(String filename, String path) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('✅ PDF Saved Successfully!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('📄 $filename'),
            const SizedBox(height: 8),
            Text('📁 $path'),
            const SizedBox(height: 8),
            const Text(
              'You can find the PDF in the Field_Density_Reports folder.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  // ========== CUSTOM INPUT WIDGET ==========
  Widget _buildCustomInputField({
    required String label,
    required TextEditingController controller,
    String hint = '',
    required TextInputType keyboardType,
    bool isNumber = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        ),
        TextField(
          controller: controller,
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 6,
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            isDense: true,
          ),
          style: const TextStyle(fontSize: 13),
          keyboardType: keyboardType,
          inputFormatters: isNumber
              ? [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*$'))]
              : null,
        ),
        if (hint.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              hint,
              style: const TextStyle(fontSize: 9, color: Colors.grey),
            ),
          ),
      ],
    );
  }

  // ========== RESULT ITEM WIDGET ==========
  Widget _resultItem(String label, String value, {bool isStatus = false}) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w600,
              color: Colors.grey,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: isStatus ? 12 : 14,
              fontWeight: FontWeight.bold,
              color: isStatus
                  ? (value.contains('PASS')
                        ? Colors.green[700]
                        : (value.contains('FAIL')
                              ? Colors.red[700]
                              : Colors.grey[700]))
                  : Colors.black87,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ========== BUILD METHOD ==========
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text(
          '⛱️ Field Density · Sand Cone',
          style: TextStyle(fontSize: 17),
        ),
        backgroundColor: Colors.teal[700],
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: generatePDF,
            tooltip: 'Generate PDF',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.teal[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.teal[200]!),
              ),
              child: const Text(
                '🧪 Sand replacement · moisture content · compaction control',
                style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
              ),
            ),
            const SizedBox(height: 14),

            // ===== LOCATION ROW – TEXT KEYBOARD =====
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(30),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildCustomInputField(
                      label: 'Trace/Location',
                      controller: traceController,
                      keyboardType: TextInputType.text,
                      isNumber: false,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildCustomInputField(
                      label: 'Chainage',
                      controller: chainageController,
                      keyboardType: TextInputType.text,
                      isNumber: false,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildCustomInputField(
                      label: 'Offset',
                      controller: offsetController,
                      keyboardType: TextInputType.text,
                      isNumber: false,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // ===== INPUT ROW 1 – CLEAN NUMBER PAD =====
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        children: [
                          _buildCustomInputField(
                            label: 'Sand in cone (g)',
                            controller: sandInConeController,
                            hint: 'mass to fill cone',
                            keyboardType: TextInputType.number,
                          ),
                          const SizedBox(height: 8),
                          _buildCustomInputField(
                            label: 'Weight before (g)',
                            controller: weightBeforeController,
                            hint: 'sand + apparatus (before)',
                            keyboardType: TextInputType.number,
                          ),
                          const SizedBox(height: 8),
                          _buildCustomInputField(
                            label: 'Weight after (g)',
                            controller: weightAfterController,
                            hint: 'sand + apparatus (after)',
                            keyboardType: TextInputType.number,
                          ),
                          const SizedBox(height: 8),
                          _buildCustomInputField(
                            label: 'Sand density (g/cm³)',
                            controller: sandDensityController,
                            hint: '',
                            keyboardType: TextInputType.number,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        children: [
                          _buildCustomInputField(
                            label: 'Soil + bucket (g)',
                            controller: soilBucketController,
                            hint: '',
                            keyboardType: TextInputType.number,
                          ),
                          const SizedBox(height: 8),
                          _buildCustomInputField(
                            label: 'Bucket weight (g)',
                            controller: bucketWeightController,
                            hint: '',
                            keyboardType: TextInputType.number,
                          ),
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.orange[50],
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.orange[200]!),
                            ),
                            padding: const EdgeInsets.all(8),
                            child: _buildCustomInputField(
                              label: '🌧️ Wet soil (g)',
                              controller: wetSoilController,
                              hint: 'mass of moist soil',
                              keyboardType: TextInputType.number,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.orange[50],
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.orange[200]!),
                            ),
                            padding: const EdgeInsets.all(8),
                            child: _buildCustomInputField(
                              label: '🏜️ Dry soil (g)',
                              controller: drySoilController,
                              hint: 'after oven-drying',
                              keyboardType: TextInputType.number,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // ===== REQUIRED COMPACTION & MDD – CLEAN NUMBER PAD =====
            Row(
              children: [
                Expanded(
                  child: _buildCustomInputField(
                    label: 'Required compaction (%)',
                    controller: reqCompController,
                    hint: '',
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildCustomInputField(
                    label: 'MDD (g/cm³)',
                    controller: mddController,
                    hint: 'from Proctor test',
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // ===== SAND TO HOLE DISPLAY =====
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(40),
                border: Border.all(color: Colors.blue[200]!),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    '⚙️ Sand to hole → ',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  Text(
                    '${sandHole.toStringAsFixed(2)} g',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ===== MOISTURE CONTENT BLOCK =====
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.blue[200]!),
              ),
              child: Row(
                children: [
                  const Text(
                    '💧 MC = ',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  Text(
                    '${moistureContent.toStringAsFixed(2)}%',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.teal,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.refresh, color: Colors.teal),
                    onPressed: calculate,
                    tooltip: 'Update MC',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // ===== RESULTS PANEL =====
            Card(
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      childAspectRatio: 1.3,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      children: [
                        _resultItem(
                          'Soil Weight',
                          '${soilWeight.toStringAsFixed(2)} g',
                        ),
                        _resultItem(
                          'Hole Volume',
                          '${holeVolume.toStringAsFixed(4)} cm³',
                        ),
                        _resultItem(
                          'Bulk Density',
                          '${bulkDensity.toStringAsFixed(6)} g/cm³',
                        ),
                        _resultItem(
                          'Dry Density',
                          '${dryDensity.toStringAsFixed(6)} g/cm³',
                        ),
                        _resultItem(
                          'Compaction',
                          '${compaction.toStringAsFixed(2)} %',
                        ),
                        _resultItem('Status', statusMessage, isStatus: true),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        ElevatedButton.icon(
                          onPressed: calculate,
                          icon: const Icon(Icons.calculate),
                          label: const Text('Calculate'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal[700],
                            foregroundColor: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: resetAll,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Reset'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.grey[300],
                            foregroundColor: Colors.black87,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: generatePDF,
                          icon: const Icon(Icons.picture_as_pdf),
                          label: const Text('PDF'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red[700],
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '📘 BS 1377-9:1990 · Field density (sand replacement) · MC oven-drying · MDD from Proctor.',
              style: TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    traceController.dispose();
    chainageController.dispose();
    offsetController.dispose();
    sandInConeController.dispose();
    weightBeforeController.dispose();
    weightAfterController.dispose();
    sandDensityController.dispose();
    soilBucketController.dispose();
    bucketWeightController.dispose();
    wetSoilController.dispose();
    drySoilController.dispose();
    reqCompController.dispose();
    mddController.dispose();
    super.dispose();
  }
}
