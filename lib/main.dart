import 'package:call_log/call_log.dart';
import 'package:another_telephony/telephony.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Call & Message Logs',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF00695C))),
      home: const LogsHomePage(),
    );
  }
}

class LogsHomePage extends StatefulWidget {
  const LogsHomePage({super.key});

  @override
  State<LogsHomePage> createState() => _LogsHomePageState();
}

class _LogsHomePageState extends State<LogsHomePage> {
  final Telephony _telephony = Telephony.instance;

  List<CallLogEntry> _callLogs = const [];
  List<SmsMessage> _smsMessages = const [];
  String _status = 'Tap "Request Permissions" first.';
  bool _isBusy = false;

  bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> _requestPermissions() async {
    if (!_isAndroid) {
      setState(() {
        _status = 'This demo works on Android only. iOS does not expose call/SMS logs.';
      });
      return;
    }

    final Map<Permission, PermissionStatus> result = await [
      Permission.phone,
      Permission.sms,
      Permission.notification,
    ].request();

    final denied = result.entries
        .where((entry) => !entry.value.isGranted)
        .map((entry) => entry.key.toString())
        .toList();

    setState(() {
      if (denied.isEmpty) {
        _status = 'Permissions granted.';
      } else {
        _status = 'Some permissions were denied: ${denied.join(', ')}';
      }
    });
  }

  Future<void> _loadCallLogs() async {
    if (!_isAndroid) {
      setState(() {
        _status = 'Call log access is Android-only.';
      });
      return;
    }

    setState(() {
      _isBusy = true;
      _status = 'Loading call logs...';
    });

    try {
      final Iterable<CallLogEntry> entries = await CallLog.get();
      setState(() {
        _callLogs = entries.toList();
        _status = 'Loaded ${_callLogs.length} call log entries.';
      });
    } catch (e) {
      setState(() {
        _status = 'Failed to load call logs: $e';
      });
    } finally {
      setState(() {
        _isBusy = false;
      });
    }
  }

  Future<void> _loadSmsMessages() async {
    if (!_isAndroid) {
      setState(() {
        _status = 'SMS inbox access is Android-only.';
      });
      return;
    }

    setState(() {
      _isBusy = true;
      _status = 'Loading inbox SMS...';
    });

    try {
      final List<SmsMessage> messages = await _telephony.getInboxSms(
        columns: [SmsColumn.ADDRESS, SmsColumn.BODY, SmsColumn.DATE, SmsColumn.TYPE],
        sortOrder: [OrderBy(SmsColumn.DATE, sort: Sort.DESC)],
      );

      setState(() {
        _smsMessages = messages;
        _status = 'Loaded ${_smsMessages.length} SMS messages.';
      });
    } catch (e) {
      setState(() {
        _status = 'Failed to load SMS messages: $e';
      });
    } finally {
      setState(() {
        _isBusy = false;
      });
    }
  }

  String _formatEpoch(int? epochMillis) {
    if (epochMillis == null) return 'Unknown time';
    final date = DateTime.fromMillisecondsSinceEpoch(epochMillis);
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} '
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Call & Message Logs')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton(
                  onPressed: _isBusy ? null : _requestPermissions,
                  child: const Text('Request Permissions'),
                ),
                ElevatedButton(onPressed: _isBusy ? null : _loadCallLogs, child: const Text('Load Call Logs')),
                ElevatedButton(onPressed: _isBusy ? null : _loadSmsMessages, child: const Text('Load SMS')),
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(_status)),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              children: [
                const ListTile(title: Text('Call Logs')),
                if (_callLogs.isEmpty) const ListTile(title: Text('No call logs loaded yet.')),
                ..._callLogs.take(30).map((entry) {
                  return ListTile(
                    title: Text(entry.name ?? entry.number ?? 'Unknown number'),
                    subtitle: Text('Duration: ${entry.duration ?? 0}s\nTime: ${_formatEpoch(entry.timestamp)}'),
                    isThreeLine: true,
                  );
                }),
                const Divider(),
                const ListTile(title: Text('SMS Inbox')),
                if (_smsMessages.isEmpty) const ListTile(title: Text('No SMS loaded yet.')),
                ..._smsMessages.take(30).map((sms) {
                  return ListTile(
                    title: Text(sms.address ?? 'Unknown sender'),
                    subtitle: Text('${sms.body ?? ''}\nTime: ${_formatEpoch(sms.date)}'),
                    isThreeLine: true,
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
