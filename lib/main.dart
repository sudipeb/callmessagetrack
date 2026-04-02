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

class _SmsWithType {
  final SmsMessage sms;
  final String type;
  _SmsWithType(this.sms, this.type);
}

class _ContactWithLatestMsg {
  final String address;
  final _SmsWithType latestMsg;

  _ContactWithLatestMsg({required this.address, required this.latestMsg});
}

class LogsHomePage extends StatefulWidget {
  const LogsHomePage({super.key});

  @override
  State<LogsHomePage> createState() => _LogsHomePageState();
}

class SmsHistoryScreen extends StatelessWidget {
  final String address;
  final List<_SmsWithType> allMessages;
  final String Function(int?) formatEpoch;

  const SmsHistoryScreen({super.key, required this.address, required this.allMessages, required this.formatEpoch});

  @override
  Widget build(BuildContext context) {
    final history = allMessages.where((msg) => (msg.sms.address ?? '').trim() == address.trim()).toList()
      ..sort((a, b) => (a.sms.date ?? 0).compareTo(b.sms.date ?? 0));
    return Scaffold(
      appBar: AppBar(title: Text('History with $address')),
      body: history.isEmpty
          ? const Center(child: Text('No messages with this contact.'))
          : ListView.builder(
              itemCount: history.length,
              itemBuilder: (context, idx) {
                final msg = history[idx];
                return ListTile(
                  title: Text(msg.type),
                  subtitle: Text('${msg.sms.body ?? ''}\nTime: ${formatEpoch(msg.sms.date)}'),
                  isThreeLine: true,
                );
              },
            ),
    );
  }
}

//
class _LogsHomePageState extends State<LogsHomePage> {
  @override
  void initState() {
    super.initState();
    _autoLoadOnStart();
  }

  Future<void> _autoLoadOnStart() async {
    final granted = await _requestPermissions();
    if (!mounted || !granted) return;
    await _loadCallLogs();
    if (!mounted) return;
    await _loadSmsMessages();
  }

  List<_ContactWithLatestMsg> _getUniqueContacts() {
    final Map<String, _SmsWithType> contactMap = {};
    for (final msg in _mergeAndSortSms()) {
      final address = (msg.sms.address ?? '').trim();
      if (address.isEmpty) continue;
      if (!contactMap.containsKey(address)) {
        contactMap[address] = msg;
      }
    }
    return contactMap.entries.map((e) => _ContactWithLatestMsg(address: e.key, latestMsg: e.value)).toList();
  }

  List<_SmsWithType> _mergeAndSortSms() {
    final List<_SmsWithType> allSms = [
      ..._smsInboxMessages.map((sms) => _SmsWithType(sms, 'Received')),
      ..._smsSentMessages.map((sms) => _SmsWithType(sms, 'Sent')),
    ];
    allSms.sort((a, b) => (b.sms.date ?? 0).compareTo(a.sms.date ?? 0));
    return allSms;
  }

  final Telephony _telephony = Telephony.instance;

  List<CallLogEntry> _callLogs = const [];
  List<SmsMessage> _smsInboxMessages = const [];
  List<SmsMessage> _smsSentMessages = const [];
  String _status = 'Tap "Request Permissions" first.';
  bool _isBusy = false;

  bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<bool> _requestPermissions() async {
    if (!_isAndroid) {
      setState(() {
        _status = 'This demo works on Android only. iOS does not expose call/SMS logs.';
      });
      return false;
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

    final phoneGranted = result[Permission.phone]?.isGranted ?? false;
    final smsGranted = result[Permission.sms]?.isGranted ?? false;
    return phoneGranted && smsGranted;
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
      _status = 'Loading SMS...';
    });

    try {
      final List<SmsMessage> inboxMessages = await _telephony.getInboxSms(
        columns: [SmsColumn.ADDRESS, SmsColumn.BODY, SmsColumn.DATE, SmsColumn.TYPE],
        sortOrder: [OrderBy(SmsColumn.DATE, sort: Sort.DESC)],
      );
      final List<SmsMessage> sentMessages = await _telephony.getSentSms(
        columns: [SmsColumn.ADDRESS, SmsColumn.BODY, SmsColumn.DATE, SmsColumn.TYPE],
        sortOrder: [OrderBy(SmsColumn.DATE, sort: Sort.DESC)],
      );

      setState(() {
        _smsInboxMessages = inboxMessages;
        _smsSentMessages = sentMessages;
        _status = 'Loaded ${_smsInboxMessages.length} received and ${_smsSentMessages.length} sent SMS messages.';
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
                ..._callLogs.take(100).map((entry) {
                  String displayName = entry.name?.isNotEmpty == true
                      ? entry.name!
                      : (entry.number ?? 'Unknown number');
                  String callType = '';
                  switch (entry.callType) {
                    case CallType.incoming:
                      callType = 'Received';
                      break;
                    case CallType.outgoing:
                      callType = 'Outgoing';
                      break;
                    case CallType.missed:
                      callType = 'Missed';
                      break;
                    case CallType.rejected:
                      callType = 'Rejected';
                      break;
                    case CallType.blocked:
                      callType = 'Blocked';
                      break;
                    default:
                      callType = 'Unknown';
                  }
                  return ListTile(
                    title: Text(displayName),
                    subtitle: Text(
                      'Status: $callType\nDuration: ${entry.duration ?? 0}s\nTime: ${_formatEpoch(entry.timestamp)}',
                    ),
                    isThreeLine: true,
                  );
                }),
                const Divider(),
                const ListTile(title: Text('SMS Messages')),
                if (_smsInboxMessages.isEmpty && _smsSentMessages.isEmpty)
                  const ListTile(title: Text('No SMS loaded yet.')),
                ..._getUniqueContacts().map((contact) {
                  final latestMsg = contact.latestMsg;
                  final address = contact.address;
                  return ListTile(
                    title: Text(address),
                    subtitle: Text(
                      '${latestMsg.type}\n${latestMsg.sms.body ?? ''}\nTime: ${_formatEpoch(latestMsg.sms.date)}',
                    ),
                    isThreeLine: true,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => SmsHistoryScreen(
                            address: address,
                            allMessages: _mergeAndSortSms(),
                            formatEpoch: _formatEpoch,
                          ),
                        ),
                      );
                    },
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
