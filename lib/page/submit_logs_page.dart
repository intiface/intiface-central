import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intiface_central/bloc/util/navigation_cubit.dart';
import 'package:loggy/loggy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sentry/sentry_io.dart';

typedef SendLogsCallback =
    Future<SentryId> Function(String message, {ScopeCallback? withScope});

Future<SentryId> _defaultSendLogs(String message, {ScopeCallback? withScope}) =>
    Sentry.captureMessage(message, withScope: withScope);

class SendLogsPage extends StatefulWidget {
  const SendLogsPage({super.key, this.sendLogs});

  final SendLogsCallback? sendLogs;

  @override
  State<SendLogsPage> createState() => _SendLogsPageState();
}

class _SendLogsPageState extends State<SendLogsPage> {
  final _contactController = TextEditingController();
  final _textController = TextEditingController();

  bool get _canSubmit => _textController.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onMessageChanged);
  }

  @override
  void dispose() {
    _textController.removeListener(_onMessageChanged);
    _contactController.dispose();
    _textController.dispose();
    super.dispose();
  }

  void _onMessageChanged() {
    setState(() {});
  }

  void _submitLogs() {
    if (!_canSubmit) return;

    final contactText = _contactController.text.trim();
    final messageText = _textController.text.trim();
    final sendLogs = widget.sendLogs ?? _defaultSendLogs;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return _SendLogsDialog(
          message: """Contact Info: $contactText

Message:

$messageText""",
          sendLogs: sendLogs,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        child: Container(
          padding: const EdgeInsets.all(10.0),
          child: Column(
            children: [
              const Text(
                "Send Logs to Developers",
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
              ),
              const SizedBox(height: 8),
              const Text(
                "Please add your contact info (via email, discord, telegram, x/twitter, bluesky, masto, etc... SUBMISSIONS WITHOUT CONTACT INFO WILL BE IGNORED.) and any information you'd like the devs to know about your issue. Intiface Central logs and config files will be attached automatically.",
                style: TextStyle(fontWeight: FontWeight.w400, fontSize: 12),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey, width: 2),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: TextField(
                  controller: _contactController,
                  minLines: 1,
                  maxLines: 1,
                  style: const TextStyle(
                    fontWeight: FontWeight.w400,
                    fontSize: 12,
                  ),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    hintText: "Put contact info here",
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey, width: 2),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: TextField(
                    controller: _textController,
                    minLines: 2,
                    maxLines: null,
                    style: const TextStyle(
                      fontWeight: FontWeight.w400,
                      fontSize: 12,
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      hintText: "Put issue report here",
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: _canSubmit ? _submitLogs : null,
                  child: const Text("Send Logs..."),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SendLogsDialog extends StatefulWidget {
  const _SendLogsDialog({required this.message, required this.sendLogs});

  final String message;
  final SendLogsCallback sendLogs;

  @override
  State<_SendLogsDialog> createState() => _SendLogsDialogState();
}

class _SendLogsDialogState extends State<_SendLogsDialog> {
  var _sendFinished = false;
  var _sendFailed = false;
  var _copied = false;
  SentryId? _sentryId;

  @override
  void initState() {
    super.initState();
    _send();
  }

  Future<void> _send() async {
    try {
      final id = await widget.sendLogs(
        widget.message,
        withScope: (scope) {
          scope.setTag("ManualLogSubmit", true.toString());
        },
      );
      if (id != const SentryId.empty()) {
        logInfo(
          'Manual log submission sent (ID: $id). Include this ID when reporting an issue.',
        );
      } else {
        logWarning('Manual log submission completed without a Sentry ID.');
      }
      if (!mounted) return;
      setState(() {
        _sentryId = id;
        _sendFinished = true;
      });
    } catch (error, stackTrace) {
      logError('Error sending manual log submission', error, stackTrace);
      if (!mounted) return;
      setState(() {
        _sendFinished = true;
        _sendFailed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final sentryId = _sentryId;
    final hasSentryId = sentryId != null && sentryId != const SentryId.empty();

    return AlertDialog(
      content: SingleChildScrollView(
        child: ListBody(
          children: <Widget>[
            Text(
              !_sendFinished
                  ? "Sending logs..."
                  : _sendFailed
                  ? "Error sending logs, please try again."
                  : "Logs sent!",
            ),
            if (_sendFinished && !_sendFailed && hasSentryId) ...[
              const SizedBox(height: 8),
              const Text("Submission ID (include when reporting an issue):"),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: SelectableText(sentryId.toString())),
                  IconButton(
                    icon: Icon(_copied ? Icons.check : Icons.copy),
                    tooltip: _copied ? 'Copied' : 'Copy ID',
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: sentryId.toString()),
                      );
                      if (!mounted) return;
                      setState(() {
                        _copied = true;
                      });
                    },
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _sendFinished
              ? () {
                  Navigator.of(context).pop();
                  if (!_sendFailed) {
                    BlocProvider.of<NavigationCubit>(context).goSettings();
                  }
                }
              : null,
          child: const Text('Ok'),
        ),
      ],
    );
  }
}
