// lib/widgets/modals/alert_analysis_modal.dart
import 'package:flutter/material.dart';
import 'package:pems/constants.dart';
import 'package:pems/models/channel_config.dart';
import 'package:pems/screens/alertlogspage.dart' show UserAlert;
import 'package:pems/utils/diagnostic_analysis.dart';
import 'package:pems/utils/prescriptive_analysis.dart';
import 'dart:developer' as dev_log;

/// A modal to display diagnostic and prescriptive analysis for an alert.
class AlertAnalysisModal extends StatefulWidget {
  final UserAlert alert;
  final List<UserAlert> allUserAlerts;
  final ChannelConfig channelConfig;

  const AlertAnalysisModal({
    Key? key,
    required this.alert,
    required this.allUserAlerts,
    required this.channelConfig,
  }) : super(key: key);

  @override
  State<AlertAnalysisModal> createState() => _AlertAnalysisModalState();
}

class _AlertAnalysisModalState extends State<AlertAnalysisModal> {
  bool _isLoading = true;
  Map<String, dynamic>? _diagnostic;
  Map<String, dynamic>? _prescriptive;

  @override
  void initState() {
    super.initState();
    _performAnalysis();
  }

  /// Runs the diagnostic and prescriptive analysis functions.
  Future<void> _performAnalysis() async {
    setState(() {
      _isLoading = true;
    });
    try {
      final diagnosticResult = generateDiagnosticAnalysis(widget.alert, widget.allUserAlerts);
      final prescriptiveResult = await generatePrescriptiveAnalysis(widget.alert, widget.channelConfig, diagnosticResult);
      
      if (mounted) {
        setState(() {
          _diagnostic = diagnosticResult;
          _prescriptive = prescriptiveResult;
        });
      }
    } catch (e, s) {
      dev_log.log("Failed to perform alert analysis", error: e, stackTrace: s);
      if (mounted) {
        setState(() {
          _diagnostic = {'title': 'Analysis Error', 'insights': ['Could not generate analysis. Please try again.']};
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// Converts markdown-style bold text (**text**) to a RichText widget.
  Widget _buildRichText(String text) {
    List<TextSpan> spans = [];
    final RegExp boldRegex = RegExp(r'\*\*(.*?)\*\*');

    text.splitMapJoin(
      boldRegex,
      onMatch: (m) {
        spans.add(TextSpan(text: m.group(1), style: const TextStyle(fontWeight: FontWeight.bold)));
        return '';
      },
      onNonMatch: (n) {
        spans.add(TextSpan(text: n));
        return '';
      },
    );

    return RichText(
      text: TextSpan(
        style: TextStyle(color: Colors.grey.shade800, fontSize: 15, height: 1.4),
        children: spans,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.analytics_outlined, color: AppColor.PRIMARY),
          SizedBox(width: 12),
          Text('Alert Analysis', style: TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
      content: SizedBox(
        width: MediaQuery.of(context).size.width * 0.8,
        child: _isLoading
            ? const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(height: 20),
                  CircularProgressIndicator(color: AppColor.PRIMARY),
                  SizedBox(height: 20),
                  Text('Performing analysis, please wait...'),
                  SizedBox(height: 20),
                ],
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_diagnostic != null)
                      _AnalysisCard(
                        icon: Icons.search,
                        title: 'Why did this happen?',
                        subtitle: _diagnostic!['title'] as String,
                        items: _diagnostic!['insights'] as List<String>,
                        itemBuilder: (insight) => _buildRichText(insight),
                      ),
                    const SizedBox(height: 20),
                    if (_prescriptive != null)
                      _AnalysisCard(
                        icon: Icons.healing_outlined,
                        title: 'Recommended Actions',
                        items: _prescriptive!['recommendations'] as List<String>,
                        itemBuilder: (rec) => Text(rec, style: TextStyle(color: Colors.grey.shade800, fontSize: 15, height: 1.4)),
                      ),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );
  }
}

/// A reusable card widget for displaying analysis sections.
class _AnalysisCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final List<String> items;
  final Widget Function(String) itemBuilder;

  const _AnalysisCard({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.items,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppColor.PRIMARY, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            Text(subtitle!, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black54)),
            const SizedBox(height: 10),
          ],
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(left: 8.0, bottom: 8.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('• ', style: TextStyle(fontSize: 16)),
                  Expanded(child: itemBuilder(item)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}