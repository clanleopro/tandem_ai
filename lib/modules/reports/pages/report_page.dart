import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:mermaid_flutter/mermaid_flutter.dart' as mermaid;

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/widgets/app_button.dart';
import '../../../data/models/anaiyzed_report_model.dart';
import '../../analysis/controllers/analysis_controller.dart';
import '../../workspace/controllers/workspace_controller.dart';
import '../controllers/report_controller.dart';
import '../widgets/share_dialog.dart';

class ReportPage extends StatefulWidget {
  final WorkspaceController? workspaceCtrl;
  final AnalysisController? analysisCtrl;
  final ReportController? reportCtrl;

  const ReportPage({
    super.key,
    this.workspaceCtrl,
    this.analysisCtrl,
    this.reportCtrl,
  });

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  WorkspaceController? get workspaceCtrl => widget.workspaceCtrl;
  AnalysisController? get analysisCtrl => widget.analysisCtrl;
  ReportController? get reportCtrl => widget.reportCtrl;
  ReportController? get _reportController =>
      reportCtrl ??
      (Get.isRegistered<ReportController>()
          ? Get.find<ReportController>()
          : null);

  @override
  void initState() {
    super.initState();
    _loadEngineerOnEntry();
  }

  @override
  void didUpdateWidget(covariant ReportPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reportCtrl != widget.reportCtrl) _loadEngineerOnEntry();
  }

  void _loadEngineerOnEntry() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller = _reportController;
      if (controller != null && !controller.isClosed) {
        unawaited(controller.loadAssignedEngineer(force: true));
      }
    });
  }

  WorkspaceController get _workspace =>
      workspaceCtrl ?? Get.find<WorkspaceController>();
  AnalysisController get _analysis =>
      analysisCtrl ?? Get.find<AnalysisController>();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isAnalyzing = _analysis.isSubmitting.value;
      final report = _analysis.currentReport.value;
      final errorMessage = _analysis.errorMessage.value;

      return Scaffold(
        backgroundColor: AppColors.workspaceBackground,
        body: Column(
          children: [
            _buildTopBar(context, report),
            Expanded(
              child: _buildBody(
                context,
                isAnalyzing: isAnalyzing,
                report: report,
                errorMessage: errorMessage,
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildTopBar(BuildContext context, AnalyzedReportModel? report) {
    final projectName = _workspace.activeProject.value?.name ?? '';
    final docName = report?.documentName.isNotEmpty == true
        ? report!.documentName
        : (report?.contentName.isNotEmpty == true
              ? report!.contentName
              : 'Audit Report');

    return LayoutBuilder(
      builder: (context, constraints) => Container(
        padding: EdgeInsets.symmetric(
          horizontal: constraints.maxWidth < 600 ? 16 : 32,
          vertical: 14,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(bottom: BorderSide(color: AppColors.cardBorder)),
        ),
        child: Row(
          children: [
            InkWell(
              onTap: () => _workspace.setWorkspaceView(WorkspaceView.wizard),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.cardBorder),
                  color: Colors.white,
                ),
                child: const Icon(
                  Icons.chevron_left_rounded,
                  color: AppColors.textPrimary,
                  size: 20,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    projectName.isNotEmpty ? projectName : docName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (projectName.isNotEmpty && docName.isNotEmpty)
                    Text(
                      docName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                ],
              ),
            ),
            if (report != null) ...[
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'View report source',
                onPressed: () => _showReportSource(context, report),
                icon: const Icon(Icons.code, size: 20),
              ),
              const SizedBox(width: 8),
              AppButton(
                label: AppStrings.share,
                variant: AppButtonVariant.primaryRed,
                height: 38,
                borderRadius: 19,
                onPressed: () => showDialog(
                  context: context,
                  builder: (ctx) => ShareDialog(
                    report: report,
                    controller: _reportController,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showReportSource(BuildContext context, AnalyzedReportModel report) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Report source'),
        content: SizedBox(
          width: 760,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.65,
            ),
            child: SingleChildScrollView(
              child: SelectableText(
                report.reportMarkdown,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required bool isAnalyzing,
    required AnalyzedReportModel? report,
    required String errorMessage,
  }) {
    // CRITICAL: Check report-available BEFORE isAnalyzing.
    // The report is set before isSubmitting is cleared, so if we checked
    // isAnalyzing first, there would be a brief frame showing the spinner
    // even though the report is ready. Prioritising the report ensures
    // immediate display.
    if (report != null) {
      return SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: MediaQuery.sizeOf(context).width < 600 ? 12 : 24,
          vertical: 24,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: _buildReportPaperCard(context, report),
          ),
        ),
      );
    }

    if (isAnalyzing) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 44,
                height: 44,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppColors.primaryRed,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                _analysis.analysisStatusMessage.value.isNotEmpty
                    ? _analysis.analysisStatusMessage.value
                    : 'Analyzing document against selected standards...',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'This may take a minute while the AI model processes your documents.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (errorMessage.isNotEmpty && report == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 48,
                color: AppColors.primaryRed,
              ),
              const SizedBox(height: 16),
              Text(
                'Analysis Error',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Text(
                  errorMessage,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              AppButton(
                label: 'Back to Wizard',
                variant: AppButtonVariant.primaryRed,
                height: 38,
                borderRadius: 19,
                onPressed: () =>
                    _workspace.setWorkspaceView(WorkspaceView.wizard),
              ),
            ],
          ),
        ),
      );
    }

    // report == null and not analyzing — empty state
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.description_outlined,
              size: 48,
              color: Color(0xFF9CA3AF),
            ),
            const SizedBox(height: 16),
            Text(
              'No audit report available for this project.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Select reference standards and upload a document to review first.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            AppButton(
              label: 'Open Wizard',
              variant: AppButtonVariant.primaryRed,
              height: 38,
              borderRadius: 19,
              onPressed: () =>
                  _workspace.setWorkspaceView(WorkspaceView.wizard),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReportPaperCard(
    BuildContext context,
    AnalyzedReportModel report,
  ) {
    final title = report.documentName.trim().isNotEmpty
        ? report.documentName
        : (report.contentName.trim().isNotEmpty
              ? report.contentName
              : 'Document Audit Report');

    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          width: double.infinity,
          padding: EdgeInsets.all(constraints.maxWidth < 600 ? 20 : 40),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cardBorder),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 18,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 20),
              const Divider(color: AppColors.cardBorder, height: 1),
              const SizedBox(height: 24),
              ReportMarkdownContent(
                data: report.reportMarkdown,
                styleSheet: MarkdownStyleSheet(
                  p: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    height: 1.65,
                    color: AppColors.textPrimary,
                  ),
                  h1: GoogleFonts.plusJakartaSans(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    height: 1.4,
                  ),
                  h2: GoogleFonts.plusJakartaSans(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    height: 1.4,
                  ),
                  h3: GoogleFonts.plusJakartaSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                    height: 1.4,
                  ),
                  h4: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                  strong: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                  em: GoogleFonts.plusJakartaSans(
                    fontStyle: FontStyle.italic,
                    color: AppColors.textPrimary,
                  ),
                  listBullet: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                  code: GoogleFonts.jetBrainsMono(
                    fontSize: 12.5,
                    color: const Color(0xFF1E293B),
                    backgroundColor: const Color(0xFFF1F5F9),
                  ),
                  codeblockDecoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  codeblockPadding: const EdgeInsets.all(16),
                  tableHead: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                  tableBody: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                  tableBorder: TableBorder.all(
                    color: AppColors.cardBorder,
                    width: 1,
                  ),
                  tableHeadAlign: TextAlign.left,
                  tableCellsPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  blockquoteDecoration: BoxDecoration(
                    color: const Color(0xFFF9FAFB),
                    border: const Border(
                      left: BorderSide(color: AppColors.primaryRed, width: 3),
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  blockquotePadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  blockquote: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                    color: AppColors.textSecondary,
                  ),
                  horizontalRuleDecoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: AppColors.cardBorder, width: 1),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Renders the original report Markdown without changing the API response.
/// Table and Mermaid-fence presentation are customized; other Markdown stays
/// with the existing flutter_markdown renderer.
class ReportMarkdownContent extends StatelessWidget {
  final String data;
  final MarkdownStyleSheet styleSheet;

  const ReportMarkdownContent({
    super.key,
    required this.data,
    required this.styleSheet,
  });

  @override
  Widget build(BuildContext context) {
    if (data.trim().isEmpty) {
      return const SelectableText(
        'This report does not contain any report text.',
      );
    }
    return MarkdownBody(
      data: data,
      selectable: true,
      fitContent: false,
      styleSheet: styleSheet,
      extensionSet: md.ExtensionSet.gitHubFlavored,
      blockSyntaxes: const <md.BlockSyntax>[
        _ReportDiagramSyntax(),
        _ReportTableSyntax(),
      ],
      inlineSyntaxes: <md.InlineSyntax>[_ReportLineBreakSyntax()],
      builders: <String, MarkdownElementBuilder>{
        _reportTableTag: _ReportTableBuilder(styleSheet),
        _reportDiagramTag: _ReportDiagramBuilder(),
      },
    );
  }
}

const _reportTableTag = 'tandem-report-table';

/// Delegate table parsing to the Markdown parser. Do not split source lines on
/// pipes: escaped pipes, inline code, reference links and fenced code must keep
/// their normal Markdown meaning.
class _ReportTableSyntax extends md.TableSyntax {
  const _ReportTableSyntax();

  @override
  md.Node? parse(md.BlockParser parser) {
    final parsed = super.parse(parser);
    if (parsed is! md.Element || parsed.tag != 'table') return parsed;

    final paragraphs = <md.Node>[];
    var rowIndex = 0;
    void collect(md.Element element) {
      if (element.tag == 'tr') {
        var columnIndex = 0;
        for (final child in element.children ?? <md.Node>[]) {
          if (child is! md.Element || (child.tag != 'th' && child.tag != 'td'))
            continue;
          // Keep the original inline nodes. The enclosing Markdown document
          // resolves their formatting and reference links after block parsing.
          final paragraph = md.Element(
            'p',
            List<md.Node>.of(child.children ?? <md.Node>[]),
          );
          paragraph.attributes['report-row'] = '$rowIndex';
          paragraph.attributes['report-column'] = '$columnIndex';
          paragraph.attributes['report-align'] =
              child.attributes['align'] ?? 'left';
          paragraphs.add(paragraph);
          columnIndex++;
        }
        rowIndex++;
        return;
      }
      for (final child in element.children ?? <md.Node>[]) {
        if (child is md.Element) collect(child);
      }
    }

    collect(parsed);
    return md.Element(_reportTableTag, paragraphs);
  }
}

/// Treat real HTML br tags as line breaks, including in table cells. Code spans
/// and escaped tags remain protected by the Markdown inline parser.
class _ReportLineBreakSyntax extends md.InlineSyntax {
  _ReportLineBreakSyntax() : super(r'<[bB][rR]\s*/?>');
  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Element.empty('br'));
    return true;
  }
}

class _ReportTableBuilder extends MarkdownElementBuilder {
  final MarkdownStyleSheet styleSheet;
  _ReportTableBuilder(this.styleSheet);

  @override
  bool isBlockElement() => true;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final grouped = <int, List<md.Element>>{};
    for (final child in element.children ?? <md.Node>[]) {
      if (child is! md.Element) continue;
      final row = int.tryParse(child.attributes['report-row'] ?? '');
      if (row != null) grouped.putIfAbsent(row, () => []).add(child);
    }
    if (grouped.isEmpty) return const SizedBox.shrink();
    final indexes = grouped.keys.toList()..sort();
    final rows = indexes.map((index) {
      final cells = grouped[index]!;
      cells.sort(
        (a, b) =>
            int.parse(a.attributes['report-column']!)
                .compareTo(int.parse(b.attributes['report-column']!)),
      );
      return cells;
    }).toList();
    return _ReportTableView(
      headers: rows.first,
      rows: rows.skip(1).toList(),
      styleSheet: styleSheet,
    );
  }
}

String _reportHeaderKey(md.Element cell) =>
    cell.textContent.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

class _ReportTableView extends StatelessWidget {
  final List<md.Element> headers;
  final List<List<md.Element>> rows;
  final MarkdownStyleSheet styleSheet;
  const _ReportTableView({
    required this.headers,
    required this.rows,
    required this.styleSheet,
  });

  @override
  Widget build(BuildContext context) {
    if (headers.isEmpty) return const SizedBox.shrink();
    final keys = headers.map(_reportHeaderKey).toList();
    final hasSeverity = keys.any(
      (key) => key == 'severity' || key == 'risklevel' || key == 'riskrating',
    );
    final hasIssue = keys.any(
      (key) =>
          key.contains('issue') ||
          key.contains('finding') ||
          key.contains('observation'),
    );
    final hasNarrative = keys.any(
      (key) =>
          key.contains('evidence') ||
          key.contains('recommendation') ||
          key.contains('description'),
    );
    final findings = hasIssue && (hasSeverity || hasNarrative);

    return LayoutBuilder(
      builder: (context, constraints) {
        final cards = findings || headers.length >= 6;
        if (cards) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (rows.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    findings
                        ? '${rows.length} ${rows.length == 1 ? 'finding' : 'findings'}'
                        : '${rows.length} ${rows.length == 1 ? 'record' : 'records'}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              if (rows.isEmpty)
                const SelectableText('No rows were included in this table.'),
              for (var index = 0; index < rows.length; index++)
                Padding(
                  padding: EdgeInsets.only(
                    bottom: index == rows.length - 1 ? 0 : 20,
                  ),
                  child: _FindingCard(
                    headers: headers,
                    cells: rows[index],
                    ordinal: index + 1,
                    findings: findings,
                    styleSheet: styleSheet,
                  ),
                ),
            ],
          );
        }

        // Compact two-column overview tables fit the report. Other ordinary
        // tables retain readable cell widths and scroll within the paper only.
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final minimumColumn = 150.0 * (scale < 1 ? 1 : scale);
        final minimumWidth = headers.length <= 2
            ? 0.0
            : headers.length * minimumColumn;
        final width = constraints.maxWidth;
        final tableWidth = width > minimumWidth ? width : minimumWidth;
        return _ReadableReportTable(
          headers: headers,
          rows: rows,
          styleSheet: styleSheet,
          width: tableWidth,
          scrollable: tableWidth > width + 1,
        );
      },
    );
  }
}

class _FindingCard extends StatelessWidget {
  final List<md.Element> headers;
  final List<md.Element> cells;
  final int ordinal;
  final bool findings;
  final MarkdownStyleSheet styleSheet;
  const _FindingCard({
    required this.headers,
    required this.cells,
    required this.ordinal,
    required this.findings,
    required this.styleSheet,
  });

  @override
  Widget build(BuildContext context) {
    int indexOf(Set<String> names) =>
        headers.indexWhere((cell) => names.contains(_reportHeaderKey(cell)));
    final numberIndex = indexOf({'no', 'number', 'findingno', 'findingnumber'});
    final severityIndex = indexOf({'severity', 'risklevel', 'riskrating'});
    final number = numberIndex >= 0 && numberIndex < cells.length
        ? cells[numberIndex].textContent.trim()
        : '';
    final severity = severityIndex >= 0 && severityIndex < cells.length
        ? cells[severityIndex].textContent.trim()
        : '';
    final color = _severityColor(severity);

    final narrative = <int>[];
    final metadata = <int>[];
    for (var i = 0; i < headers.length; i++) {
      if (i == numberIndex || i == severityIndex) continue;
      final key = _reportHeaderKey(headers[i]);
      final text = i < cells.length ? cells[i].textContent : '';
      if (key.contains('issue') ||
          key.contains('finding') ||
          key.contains('description') ||
          key.contains('evidence') ||
          key.contains('recommendation') ||
          key.contains('observation') ||
          text.length > 180) {
        narrative.add(i);
      } else {
        metadata.add(i);
      }
    }
    // All source columns are preserved. Only their presentation order changes.
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final padding = constraints.maxWidth < 500 ? 16.0 : 24.0;
          final available = constraints.maxWidth - padding * 2;
          final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
          final twoColumns = available >= 600 * (scale < 1 ? 1 : scale);
          return Padding(
            padding: EdgeInsets.all(padding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SelectableText(
                      '${findings ? 'Finding' : 'Record'} ${number.isEmpty ? ordinal : number}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (severityIndex >= 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: SelectableText(
                          '${headers[severityIndex].textContent}: ${severity.isEmpty ? '—' : severity}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: color,
                          ),
                        ),
                      ),
                  ],
                ),
                if (numberIndex >= 0 && number.isEmpty)
                  _FindingField(
                    label: headers[numberIndex].textContent,
                    cell: numberIndex < cells.length
                        ? cells[numberIndex]
                        : null,
                    styleSheet: styleSheet,
                  ),
                for (final index in narrative)
                  Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: _FindingField(
                      label: headers[index].textContent,
                      cell: index < cells.length ? cells[index] : null,
                      styleSheet: styleSheet,
                    ),
                  ),
                if (metadata.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  const Divider(height: 1, color: AppColors.cardBorder),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 24,
                    runSpacing: 16,
                    children: [
                      for (final index in metadata)
                        SizedBox(
                          width: twoColumns ? (available - 24) / 2 : available,
                          child: _FindingField(
                            label: headers[index].textContent,
                            cell: index < cells.length ? cells[index] : null,
                            styleSheet: styleSheet,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Color _severityColor(String value) {
    switch (value.trim().toLowerCase()) {
      case 'critical':
        return const Color(0xFFB91C1C);
      case 'high':
        return const Color(0xFFC2410C);
      case 'medium':
        return const Color(0xFF92400E);
      case 'low':
        return const Color(0xFF1D4ED8);
      case 'info':
        return const Color(0xFF475569);
      default:
        return const Color(0xFF475569);
    }
  }
}

class _FindingField extends StatelessWidget {
  final String label;
  final md.Element? cell;
  final MarkdownStyleSheet styleSheet;
  const _FindingField({
    required this.label,
    required this.cell,
    required this.styleSheet,
  });
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        label.trim().isEmpty ? 'Details' : label,
        style: const TextStyle(
          fontSize: 12,
          height: 1.4,
          fontWeight: FontWeight.w700,
          color: AppColors.textSecondary,
        ),
      ),
      const SizedBox(height: 6),
      _ReportCellText(cell: cell, styleSheet: styleSheet),
    ],
  );
}

class _ReportCellText extends StatelessWidget {
  final md.Element? cell;
  final MarkdownStyleSheet styleSheet;
  final bool heading;
  final bool honorAlignment;
  const _ReportCellText({
    required this.cell,
    required this.styleSheet,
    this.heading = false,
    this.honorAlignment = false,
  });

  InlineSpan _span(md.Node node) {
    if (node is md.Text) return TextSpan(text: node.text);
    if (node is! md.Element) return TextSpan(text: node.textContent);
    if (node.tag == 'br') return const TextSpan(text: '\n');
    if (node.tag == 'img') {
      // Evidence tables are text. Keep any image label and URL visible rather
      // than silently dropping an unexpected embedded image reference.
      return TextSpan(
        text: [
          node.attributes['alt'],
          node.attributes['src'],
        ].whereType<String>().where((text) => text.isNotEmpty).join(' — '),
      );
    }
    TextStyle? style;
    switch (node.tag) {
      case 'strong':
        style =
            styleSheet.strong ?? const TextStyle(fontWeight: FontWeight.w700);
        break;
      case 'em':
        style = styleSheet.em ?? const TextStyle(fontStyle: FontStyle.italic);
        break;
      case 'code':
        style = styleSheet.code ?? const TextStyle(fontFamily: 'monospace');
        break;
      case 'del':
        style = const TextStyle(decoration: TextDecoration.lineThrough);
        break;
      case 'a':
        style =
            styleSheet.a ??
            const TextStyle(
              color: Color(0xFF1D4ED8),
              decoration: TextDecoration.underline,
            );
        break;
    }
    return TextSpan(
      style: style,
      children: (node.children ?? <md.Node>[]).map(_span).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final children = cell?.children ?? <md.Node>[];
    final align = honorAlignment ? cell?.attributes['report-align'] : null;
    return SelectableText.rich(
      TextSpan(
        style:
            (heading ? styleSheet.tableHead : styleSheet.p) ??
            const TextStyle(
              fontSize: 14,
              height: 1.65,
              color: AppColors.textPrimary,
            ),
        children: children.isEmpty
            ? const [TextSpan(text: '—')]
            : children.map(_span).toList(),
      ),
      textAlign: align == 'right'
          ? TextAlign.right
          : align == 'center'
          ? TextAlign.center
          : TextAlign.start,
    );
  }
}

class _ReadableReportTable extends StatefulWidget {
  final List<md.Element> headers;
  final List<List<md.Element>> rows;
  final MarkdownStyleSheet styleSheet;
  final double width;
  final bool scrollable;
  const _ReadableReportTable({
    required this.headers,
    required this.rows,
    required this.styleSheet,
    required this.width,
    required this.scrollable,
  });
  @override
  State<_ReadableReportTable> createState() => _ReadableReportTableState();
}

class _ReadableReportTableState extends State<_ReadableReportTable> {
  final _horizontal = ScrollController();
  @override
  void dispose() {
    _horizontal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget cell(md.Element? value, {bool heading = false}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: _ReportCellText(
        cell: value,
        styleSheet: widget.styleSheet,
        heading: heading,
        honorAlignment: true,
      ),
    );
    final table = SizedBox(
      width: widget.width,
      child: Table(
        border: TableBorder.all(color: AppColors.cardBorder),
        defaultVerticalAlignment: TableCellVerticalAlignment.top,
        columnWidths: widget.headers.length == 2
            ? const {0: FlexColumnWidth(3), 1: FlexColumnWidth(1)}
            : const {},
        children: [
          TableRow(
            decoration: const BoxDecoration(color: Color(0xFFF8FAFC)),
            children: widget.headers
                .map((value) => cell(value, heading: true))
                .toList(),
          ),
          for (var index = 0; index < widget.rows.length; index++)
            TableRow(
              decoration: BoxDecoration(
                color: index.isEven ? Colors.white : const Color(0xFFFCFCFD),
              ),
              children: List<Widget>.generate(
                widget.headers.length,
                (column) => cell(
                  column < widget.rows[index].length
                      ? widget.rows[index][column]
                      : null,
                ),
              ),
            ),
        ],
      ),
    );
    if (!widget.scrollable) return table;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text(
            'Scroll horizontally to view all columns',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ),
        Scrollbar(
          controller: _horizontal,
          thumbVisibility: true,
          notificationPredicate: (notification) =>
              notification.metrics.axis == Axis.horizontal,
          child: SingleChildScrollView(
            controller: _horizontal,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(bottom: 12),
            child: table,
          ),
        ),
      ],
    );
  }
}

const _reportDiagramTag = 'tandem-report-diagram';

/// Uses the standard fence parser so backticks/tilde fences, indentation and
/// ordinary code blocks keep their Markdown meaning. The report data itself
/// is never rewritten or evaluated as JavaScript.
class _ReportDiagramSyntax extends md.FencedCodeBlockSyntax {
  const _ReportDiagramSyntax();

  @override
  md.Node parse(md.BlockParser parser) {
    final parsed = super.parse(parser);
    if (parsed is! md.Element || parsed.tag != 'pre') return parsed;
    md.Element? code;
    for (final child in parsed.children ?? <md.Node>[]) {
      if (child is md.Element && child.tag == 'code') {
        code = child;
        break;
      }
    }
    if (code == null) return parsed;
    final classes = (code.attributes['class'] ?? '').split(RegExp(r'\s+'));
    var language = '';
    for (final value in classes) {
      if (value.startsWith('language-')) {
        language = value.substring('language-'.length).toLowerCase();
        break;
      }
    }
    final source = code.textContent;
    final explicitMermaid = language == 'mermaid';
    final unlabeledMermaid =
        language.isEmpty && _looksLikeReportDiagram(source);
    if (!explicitMermaid && !unlabeledMermaid) return parsed;

    // Use a custom block tag rather than 'pre', whose built-in rendering would
    // wrap/replace the diagram. md.Text preserves the literal diagram source;
    // it is not interpreted again as Markdown inline markup.
    return md.Element(_reportDiagramTag, <md.Node>[
      md.Element.text('p', source),
    ]);
  }
}

bool _looksLikeReportDiagram(String source) {
  var inDirective = false;
  var inFrontMatter = false;
  var firstContent = true;
  for (final line in source.split('\n')) {
    final text = line.trim();
    if (text.isEmpty) continue;
    if (firstContent && text == '---') {
      firstContent = false;
      inFrontMatter = true;
      continue;
    }
    firstContent = false;
    if (inFrontMatter) {
      if (text == '---') inFrontMatter = false;
      continue;
    }
    if (inDirective) {
      if (text.contains('}%%')) inDirective = false;
      continue;
    }
    if (text.startsWith('%%{')) {
      inDirective = !text.contains('}%%');
      continue;
    }
    if (text.startsWith('%%')) continue;
    // Only detect unmistakable diagram headers in UNLABELED fenced blocks.
    // A fenced block tagged text/python/etc. is always left as ordinary code.
    return RegExp(
      r'^(?:pie(?:\s|$)|gantt(?:\s|$)|xychart(?:-beta)?(?:\s|$)|'
      r'(?:flowchart|graph)\s+(?:TD|TB|BT|LR|RL)(?:\s|;|$)|'
      r'(?:sequenceDiagram|classDiagram|stateDiagram(?:-v2)?|erDiagram|'
      r'journey|timeline|mindmap|gitGraph|quadrantChart|requirementDiagram|'
      r'sankey-beta|block-beta|packet-beta|kanban|architecture-beta|radar-beta|'
      r'treemap-beta)(?:\s|$))',
    ).hasMatch(text);
  }
  return false;
}

class _ReportDiagramBuilder extends MarkdownElementBuilder {
  @override
  bool isBlockElement() => true;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) => ReportDiagramPanel(source: element.textContent);
}

/// The surface remains Material because error details contain ExpansionTile.
class ReportDiagramPanel extends StatelessWidget {
  final String source;
  const ReportDiagramPanel({super.key, required this.source});

  void _showSource(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chart source'),
        content: SizedBox(
          width: 760,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.65,
            ),
            child: SingleChildScrollView(
              child: SelectableText(
                source,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                const Icon(
                  Icons.insights_outlined,
                  size: 19,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Report graph',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey<String>('report-chart-source-button'),
                  onPressed: () => _showSource(context),
                  icon: const Icon(Icons.code, size: 16),
                  label: const Text(
                    'View chart source',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.cardBorder),
          SizedBox(
            height: 440,
            child: _ReportButtonGraph(
              key: ValueKey<String>(source),
              source: source,
            ),
          ),
        ],
      ),
    ),
  );
}

/// No InteractiveViewer, wheel handler, scale recognizer or drag recognizer.
/// Only the explicit buttons below may change this widget's zoom and pan.
class _ReportButtonGraph extends StatefulWidget {
  final String source;
  final bool allowFullscreen;
  const _ReportButtonGraph({
    super.key,
    required this.source,
    this.allowFullscreen = true,
  });
  @override
  State<_ReportButtonGraph> createState() => _ReportButtonGraphState();
}

class _ReportButtonGraphState extends State<_ReportButtonGraph> {
  static const _padding = 16.0;
  static const _maximumZoom = 8.0;
  static const _panStep = 48.0;
  double _zoom = 1;
  Offset _pan = Offset.zero;
  Size? _sceneSize;
  Size _viewport = Size.zero;
  ThemeData? _lastTheme;
  Widget? _diagram;
  String? _error;
  bool _ready = false;
  int _revision = 0;
  Timer? _watchdog;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final theme = Theme.of(context);
    if (_lastTheme != theme) {
      _lastTheme = theme;
      _prepareDiagram();
    }
  }

  @override
  void didUpdateWidget(covariant _ReportButtonGraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.source != widget.source) _prepareDiagram();
  }

  void _prepareDiagram() {
    _watchdog?.cancel();
    final revision = ++_revision;
    _ready = false;
    _error = null;
    _zoom = 1;
    _pan = Offset.zero;
    _sceneSize = null;
    // Cache the renderer and theme. Zoom/pan buttons only repaint transforms;
    // they do not repeatedly parse the report or recreate a rendering theme.
    _diagram = mermaid.MermaidDiagram(
      key: ValueKey<(String, int)>((widget.source, revision)),
      source: widget.source,
      theme: mermaid.MaterialMermaidTheme.fromTheme(
        _lastTheme ?? Theme.of(context),
      ),
      keepLastGoodSceneOnError: false,
      semanticNodes: true,
      onSceneChanged: (scene) {
        if (!mounted || revision != _revision) return;
        final size = Size(
          scene.size.width.toDouble(),
          scene.size.height.toDouble(),
        );
        if (!size.width.isFinite ||
            !size.height.isFinite ||
            size.width <= 0 ||
            size.height <= 0 ||
            scene.nodes.isEmpty) {
          _fail(
            'The graph contains no drawable data or has an invalid layout size.',
            revision,
          );
          return;
        }
        _watchdog?.cancel();
        if (_ready && _sceneSize == size) return;
        setState(() {
          _sceneSize = size;
          _ready = true;
          _error = null;
          _pan = _clampPan(_pan);
        });
      },
      errorBuilder: (context, error) {
        // This callback can run during the renderer's build. Commit the error
        // after that frame; do not call setState during a descendant's build.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _fail(error.toString(), revision);
        });
        return const SizedBox(width: 1, height: 1);
      },
    );
    // Native scene construction normally completes in the first frame. A
    // bounded readiness guard prevents an endless blank/loading viewport if
    // a renderer version fails to deliver either geometry or an error.
    _watchdog = Timer(const Duration(seconds: 12), () {
      if (!_ready && _error == null) {
        _fail(
          'The graph did not finish rendering. Retry the graph or inspect its source.',
          revision,
        );
      }
    });
  }

  void _fail(String message, int revision) {
    if (!mounted || revision != _revision || _error == message) return;
    _watchdog?.cancel();
    setState(() {
      _error = message;
      _ready = false;
    });
  }

  Offset _panLimits() {
    final scene = _sceneSize;
    if (scene == null || _viewport.isEmpty) return Offset.zero;
    final width = math.max(1.0, _viewport.width - 2 * _padding);
    final height = math.max(1.0, _viewport.height - 2 * _padding);
    final fit = math.min(width / scene.width, height / scene.height);
    return Offset(
      math.max(0.0, (scene.width * fit * _zoom - width) / 2),
      math.max(0.0, (scene.height * fit * _zoom - height) / 2),
    );
  }

  Offset _clampPan(Offset proposed) {
    final limit = _panLimits();
    return Offset(
      proposed.dx.clamp(-limit.dx, limit.dx).toDouble(),
      proposed.dy.clamp(-limit.dy, limit.dy).toDouble(),
    );
  }

  void _changeZoom(double factor) {
    if (!_ready) return;
    setState(() {
      _zoom = (_zoom * factor).clamp(1.0, _maximumZoom).toDouble();
      _pan = _clampPan(_pan);
    });
  }

  void _move(Offset delta) {
    if (!_ready) return;
    setState(() => _pan = _clampPan(_pan + delta));
  }

  void _fit() {
    if (!_ready) return;
    setState(() {
      _zoom = 1;
      _pan = Offset.zero;
    });
  }

  void _retry() => setState(_prepareDiagram);

  void _fullscreen() {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: const Text('Report graph'),
            actions: [
              IconButton(
                tooltip: 'Close graph',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Material(
                color: Colors.white,
                child: _ReportButtonGraph(
                  source: widget.source,
                  allowFullscreen: false,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buttons() {
    final limits = _panLimits();
    Widget button(String tooltip, IconData icon, VoidCallback? action) =>
        SizedBox(
          width: 48,
          height: 48,
          child: IconButton(
            tooltip: tooltip,
            onPressed: action,
            icon: Icon(icon, size: 21),
          ),
        );
    return [
      button(
        'Zoom in',
        Icons.add,
        _ready && _zoom < _maximumZoom ? () => _changeZoom(1.25) : null,
      ),
      button(
        'Zoom out',
        Icons.remove,
        _ready && _zoom > 1 ? () => _changeZoom(1 / 1.25) : null,
      ),
      button('Fit graph', Icons.fit_screen_outlined, _ready ? _fit : null),
      button(
        'Move graph up',
        Icons.arrow_upward,
        _ready && _pan.dy > -limits.dy
            ? () => _move(const Offset(0, -_panStep))
            : null,
      ),
      button(
        'Move graph left',
        Icons.arrow_back,
        _ready && _pan.dx > -limits.dx
            ? () => _move(const Offset(-_panStep, 0))
            : null,
      ),
      button(
        'Move graph right',
        Icons.arrow_forward,
        _ready && _pan.dx < limits.dx
            ? () => _move(const Offset(_panStep, 0))
            : null,
      ),
      button(
        'Move graph down',
        Icons.arrow_downward,
        _ready && _pan.dy < limits.dy
            ? () => _move(const Offset(0, _panStep))
            : null,
      ),
      if (widget.allowFullscreen)
        button('Fullscreen', Icons.fullscreen, _fullscreen),
    ];
  }

  Widget _canvas() => LayoutBuilder(
    builder: (context, constraints) {
      final viewport = Size(constraints.maxWidth, constraints.maxHeight);
      if (_viewport != viewport) {
        _viewport = viewport;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _ready) setState(() {});
        });
      }
      // Re-clamp against the current viewport, including orientation/fullscreen
      // changes. Resizing never retains an off-canvas translation.
      _pan = _clampPan(_pan);
      if (_error != null)
        return _ReportGraphError(error: _error!, onRetry: _retry);
      return Listener(
        behavior: HitTestBehavior.opaque,
        // No pointer handlers: the parent report Scrollable owns wheel, touch
        // and trackpad scrolling. Only the diagram subtree ignores hit testing;
        // the control buttons remain outside it and fully usable.
        child: ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              IgnorePointer(
                key: const ValueKey<String>('report-graph-no-gestures'),
                child: Padding(
                  padding: const EdgeInsets.all(_padding),
                  child: Transform.translate(
                    key: const ValueKey<String>('report-graph-pan'),
                    offset: _pan,
                    child: Transform.scale(
                      key: const ValueKey<String>('report-graph-zoom'),
                      scale: _zoom,
                      child: SizedBox.expand(
                        child: FittedBox(
                          fit: BoxFit.contain,
                          alignment: Alignment.center,
                          child: _diagram,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (!_ready)
                const IgnorePointer(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(height: 12),
                        Text('Rendering graph…'),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 520;
      final controls = _buttons();
      final percent = Text(
        '${(_zoom * 100).round()}%',
        key: const ValueKey<String>('report-graph-zoom-label'),
        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
      );
      if (compact) {
        return Column(
          children: [
            Expanded(child: _canvas()),
            const Divider(height: 1, color: AppColors.cardBorder),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  ...controls,
                  Padding(padding: const EdgeInsets.all(8), child: percent),
                ],
              ),
            ),
          ],
        );
      }
      return Row(
        children: [
          Expanded(child: _canvas()),
          const VerticalDivider(width: 1, color: AppColors.cardBorder),
          SizedBox(
            width: 56,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [...controls, const SizedBox(height: 8), percent],
            ),
          ),
        ],
      );
    },
  );

  @override
  void dispose() {
    _watchdog?.cancel();
    ++_revision;
    super.dispose();
  }
}

class _ReportGraphError extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;
  const _ReportGraphError({required this.error, required this.onRetry});
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.error_outline_rounded,
          color: AppColors.primaryRed,
          size: 28,
        ),
        const SizedBox(height: 12),
        const Text(
          'This graph could not be displayed.',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        const Text(
          'The graph data or diagram layout could not be rendered. Retry the graph, or use View chart source in the panel header.',
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Retry graph'),
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Graph error details'),
          children: [
            SelectableText(error, style: const TextStyle(fontSize: 12)),
          ],
        ),
      ],
    ),
  );
}
