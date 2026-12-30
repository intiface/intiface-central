import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_loggy/flutter_loggy.dart';
import 'package:intiface_central/util/logging.dart';
import 'package:loggy/loggy.dart';

String formatLogRecord(LogRecord record) {
  final elapsed = record.object is RecordMetadata
      ? (record.object as RecordMetadata).elapsed.toStringAsFixed(3)
      : '0.000';
  return '$elapsed [${record.level.name}] ${record.message}';
}

String formatLogRecords(Iterable<LogRecord> records) {
  return records
      .toList(growable: false)
      .reversed
      .map(formatLogRecord)
      .join('\n');
}

class WrongPrinterException implements Exception {
  WrongPrinterException();

  @override
  String toString() {
    return 'ERROR: Loggy printer is not set as StreamPrinter!\n\n';
  }
}

/// This widget will display log from Loggy in a widget.
/// Widget needs [StreamPrinter] set as printer on loggy.
///
/// ```dart
/// Loggy.initLoggy(
///   logPrinter: StreamPrinter(PrettyDeveloperPrinter()),
/// );
/// ```
class LoggyStreamWidget extends StatelessWidget {
  const LoggyStreamWidget({this.logLevel = LogLevel.all, super.key});

  final LogLevel? logLevel;

  @override
  Widget build(BuildContext context) {
    final IntifaceStreamPrinter? printer =
        Loggy.currentPrinter is IntifaceStreamPrinter
        ? Loggy.currentPrinter as IntifaceStreamPrinter?
        : null;

    if (printer == null) {
      throw WrongPrinterException();
    }

    return Column(
      children: <Widget>[
        Expanded(
          child: StreamBuilder<List<LogRecord>>(
            stream: printer.logRecord,
            builder:
                (BuildContext context, AsyncSnapshot<List<LogRecord>> records) {
                  if (!records.hasData) {
                    return Container();
                  }

                  final List<LogRecord> visibleRecords = records.data!
                      .where(
                        (LogRecord record) =>
                            record.level.priority >= logLevel!.priority,
                      )
                      .toList(growable: false);

                  return SelectionArea(
                    child: ListView.builder(
                      reverse: true,
                      itemCount: visibleRecords.length,
                      itemBuilder: (BuildContext context, int index) =>
                          _LoggyItemWidget(visibleRecords[index]),
                    ),
                  );
                },
          ),
        ),
      ],
    );
  }
}

class _RowSelectionContainerDelegate extends StaticSelectionContainerDelegate {
  @override
  SelectedContent? getSelectedContent() {
    final selections = <SelectedContent>[
      for (final Selectable selectable in selectables)
        if (selectable.getSelectedContent() case final SelectedContent data)
          if (data.plainText.isNotEmpty) data,
    ];
    if (selections.isEmpty) {
      return null;
    }
    return SelectedContent(
      plainText: '${selections.map((s) => s.plainText).join(' ')}\n',
    );
  }
}

class _LoggyItemWidget extends StatefulWidget {
  const _LoggyItemWidget(this.record);

  final LogRecord record;

  @override
  State<_LoggyItemWidget> createState() => _LoggyItemWidgetState();
}

class _LoggyItemWidgetState extends State<_LoggyItemWidget> {
  final _rowSelectionDelegate = _RowSelectionContainerDelegate();

  @override
  void dispose() {
    _rowSelectionDelegate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color logColor = _getLogColor();
    final Color dividerColor = ThemeData.dark().dividerColor;
    final String elapsed = widget.record.object is RecordMetadata
        ? (widget.record.object! as RecordMetadata).elapsed.toStringAsFixed(3)
        : '0.000';
    return SelectionContainer(
      delegate: _rowSelectionDelegate,
      child: Container(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: logColor),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: FittedBox(
                    alignment: Alignment.topLeft,
                    child: Text(
                      elapsed,
                      style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                        color: logColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.0,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    widget.record.message,
                    style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                      fontWeight: _getTextWeight(),
                      fontSize: 12.0,
                    ),
                  ),
                ),
              ],
            ),
            Divider(color: dividerColor),
          ],
        ),
      ),
    );
  }

  FontWeight _getTextWeight() {
    switch (widget.record.level) {
      case LogLevel.error:
        return FontWeight.w700;
      case LogLevel.debug:
        return FontWeight.w300;
      case LogLevel.info:
        return FontWeight.w400;
      case LogLevel.warning:
        return FontWeight.w500;
    }

    return FontWeight.w300;
  }

  Color _getLogColor() {
    switch (widget.record.level) {
      case LogLevel.error:
        return Colors.redAccent;
      case LogLevel.debug:
        return Colors.lightBlue;
      case LogLevel.info:
        return Colors.lightGreen;
      case LogLevel.warning:
        return Colors.yellow;
    }

    return Colors.white;
  }
}
