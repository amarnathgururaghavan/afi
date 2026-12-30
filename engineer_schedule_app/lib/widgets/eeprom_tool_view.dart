import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/eeprom_service.dart';
import '../utils/constants.dart';
import '../utils/eeprom_file_helper.dart';
import '../utils/eeprom_hex_codec.dart';

enum _MsgTone { info, ok, warn, err }

class _StatusMsg {
  final String text;
  final _MsgTone tone;
  const _StatusMsg(this.text, this.tone);
}

/// Admin-only 24LC256 EEPROM online control view embedded under Admin Menu.
class EepromToolView extends StatefulWidget {
  final EepromService? service;
  final bool enableAutoRefresh;
  final int refreshTick;

  const EepromToolView({
    super.key,
    this.service,
    this.enableAutoRefresh = true,
    this.refreshTick = 0,
  });

  @override
  State<EepromToolView> createState() => _EepromToolViewState();
}

class _EepromToolViewState extends State<EepromToolView> {
  late final EepromService _service = widget.service ?? EepromService();
  final TextEditingController _dlNameCtrl = TextEditingController(text: 'eeprom');
  final TextEditingController _newKeyCtrl =
      TextEditingController(text: 'nodemcu-01');
  final TextEditingController _newNameCtrl =
      TextEditingController(text: 'Workshop NodeMCU');
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _passCtrl = TextEditingController();

  Timer? _pollTimer;
  List<EepromDevice> _devices = const [];
  List<EepromDump> _dumps = const [];
  String? _selectedDeviceId;
  String? _activeJobId;
  bool _checkingSession = true;
  bool _signedIn = false;
  bool _signingIn = false;
  bool _loading = false;
  bool _busy = false;
  bool _showAddDevice = false;

  String? _secretKey;
  String? _secretToken;

  double? _dlProgress;
  double? _ulProgress;
  _StatusMsg? _authMsg;
  _StatusMsg? _globalMsg;
  _StatusMsg? _dlMsg;
  _StatusMsg? _status50;
  _StatusMsg? _status51;
  _StatusMsg? _historyMsg;

  PickedEepromFile? _file50;
  PickedEepromFile? _file51;

  @override
  void initState() {
    super.initState();
    _dlNameCtrl.addListener(() {
      if (mounted) setState(() {});
    });
    if (widget.enableAutoRefresh) {
      _pollTimer = Timer.periodic(const Duration(seconds: 6), (_) {
        if (!_busy && _signedIn && mounted && context.read<AuthProvider>().isAdmin) {
          _refreshStatus(silent: true);
        }
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.read<AuthProvider>().isAdmin) {
        _bootstrapSession();
      } else if (mounted) {
        setState(() => _checkingSession = false);
      }
    });
  }

  @override
  void didUpdateWidget(covariant EepromToolView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshTick != widget.refreshTick && !_busy && _signedIn) {
      _refreshStatus();
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _dlNameCtrl.dispose();
    _newKeyCtrl.dispose();
    _newNameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _bootstrapSession() async {
    final restored = await _service.restoreSession();
    if (!mounted) return;
    setState(() {
      _checkingSession = false;
      _signedIn = restored;
    });
    if (restored) {
      await _refreshStatus();
    }
  }

  Future<void> _signInEeprom() async {
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    if (email.isEmpty || pass.length < 6) {
      setState(() {
        _authMsg = const _StatusMsg(
          'Enter your eeprom-tool email and password (min 6 chars).',
          _MsgTone.err,
        );
      });
      return;
    }
    setState(() {
      _signingIn = true;
      _authMsg = const _StatusMsg('Signing in to eeprom-tool...', _MsgTone.info);
    });
    try {
      await _service.signIn(email, pass);
      if (!mounted) return;
      _passCtrl.clear();
      setState(() {
        _signedIn = true;
        _authMsg = null;
      });
      await _refreshStatus();
    } catch (e) {
      if (!mounted) return;
      setState(() => _authMsg = _StatusMsg(e.toString(), _MsgTone.err));
    } finally {
      if (mounted) setState(() => _signingIn = false);
    }
  }

  Future<void> _signOutEeprom() async {
    await _service.signOut();
    if (!mounted) return;
    setState(() {
      _signedIn = false;
      _devices = const [];
      _dumps = const [];
      _selectedDeviceId = null;
      _activeJobId = null;
      _globalMsg = null;
      _dlMsg = null;
      _status50 = null;
      _status51 = null;
      _historyMsg = null;
    });
  }

  EepromDevice? get _selectedDevice {
    if (_devices.isEmpty) return null;
    for (final d in _devices) {
      if (d.id == _selectedDeviceId) return d;
    }
    return _devices.first;
  }

  String _formatAgo(int? ms) {
    if (ms == null) return 'never';
    if (ms < 1000) return 'just now';
    final s = ms ~/ 1000;
    if (s < 60) return '${s}s ago';
    final m = s ~/ 60;
    if (m < 60) return '${m}m ago';
    return '${m ~/ 60}h ago';
  }

  Color _toneColor(_MsgTone tone) {
    switch (tone) {
      case _MsgTone.ok:
        return AppColors.success;
      case _MsgTone.warn:
        return AppColors.warning;
      case _MsgTone.err:
        return AppColors.error;
      case _MsgTone.info:
        return AppColors.textSecondary;
    }
  }

  Future<void> _refreshStatus({bool silent = false}) async {
    if (!silent) {
      setState(() => _loading = true);
    }
    try {
      final snap = await _service.fetchStatus();
      if (!mounted) return;
      setState(() {
        _devices = snap.devices;
        _dumps = snap.dumps;
        if (_selectedDeviceId == null ||
            !snap.devices.any((d) => d.id == _selectedDeviceId)) {
          _selectedDeviceId = snap.devices.isNotEmpty ? snap.devices.first.id : null;
        }
        if (snap.devices.isEmpty) {
          _showAddDevice = true;
        }
        EepromJob? active;
        for (final j in snap.jobs) {
          if (j.deviceId == _selectedDeviceId && j.isActive) {
            active = j;
            break;
          }
        }
        _activeJobId = active?.id;
        if (!_busy) {
          if (active != null) {
            final pct = ((active.progressBytes / kEepromSize) * 100).round();
            _globalMsg = _StatusMsg(
              'Active ${active.op} job on ${eepromChipHex(active.chipAddr)} (${active.status}, $pct%).',
              _MsgTone.info,
            );
          } else if (_globalMsg?.tone == _MsgTone.err) {
            _globalMsg = null;
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      if (e is EepromApiException && e.statusCode == 401) {
        setState(() {
          _signedIn = false;
          _authMsg = _StatusMsg(e.message, _MsgTone.warn);
        });
        return;
      }
      setState(() {
        _globalMsg = _StatusMsg(e.toString(), _MsgTone.err);
      });
    } finally {
      if (mounted && !silent) {
        setState(() => _loading = false);
      }
    }
  }

  Future<EepromJob> _waitForJob(
    String jobId,
    void Function(EepromJob job) onUpdate,
  ) async {
    while (mounted) {
      final job = await _service.getJob(jobId);
      if (!mounted) return job;
      onUpdate(job);
      if (job.isTerminal) return job;
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    throw StateError('View closed while waiting for job.');
  }

  Future<void> _createDevice() async {
    final key = _newKeyCtrl.text.trim();
    final name = _newNameCtrl.text.trim();
    if (key.length < 3 || name.isEmpty) {
      setState(() {
        _globalMsg = const _StatusMsg(
          'Enter a valid device key (3+ chars) and friendly name.',
          _MsgTone.err,
        );
      });
      return;
    }
    setState(() => _busy = true);
    try {
      final res = await _service.createDevice(deviceKey: key, name: name);
      if (!mounted) return;
      setState(() {
        _selectedDeviceId = res.device.id;
        _showAddDevice = false;
        _secretKey = res.device.deviceKey;
        _secretToken = res.deviceToken;
        _globalMsg = const _StatusMsg(
          'Device registered. Copy DEVICE_KEY and DEVICE_TOKEN below into EEPROM_ONLINE.ino.',
          _MsgTone.ok,
        );
      });
      await _refreshStatus(silent: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _globalMsg = _StatusMsg(e.toString(), _MsgTone.err));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rotateToken() async {
    final dev = _selectedDevice;
    if (dev == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rotate Device Token?'),
        content: Text(
          'Your ESP8266 (${dev.name}) will stop connecting until you flash the new token.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Rotate'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _busy = true);
    try {
      final res = await _service.rotateDeviceToken(dev.id);
      if (!mounted) return;
      setState(() {
        _secretKey = res.deviceKey;
        _secretToken = res.deviceToken;
        _globalMsg = const _StatusMsg(
          'Token rotated. Flash the updated DEVICE_TOKEN to your ESP8266.',
          _MsgTone.warn,
        );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _globalMsg = _StatusMsg(e.toString(), _MsgTone.err));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _probeChips() async {
    final dev = _selectedDevice;
    if (dev == null) return;
    setState(() {
      _busy = true;
      _globalMsg = const _StatusMsg(
        'Probing 0x50 and 0x51 on ESP8266...',
        _MsgTone.info,
      );
    });
    try {
      final created = await _service.queueProbeJob(dev.id);
      setState(() => _activeJobId = created.id);
      await _waitForJob(created.id, (_) {});
      if (!mounted) return;
      setState(() => _globalMsg = const _StatusMsg('Probe complete.', _MsgTone.ok));
    } catch (e) {
      if (!mounted) return;
      setState(() => _globalMsg = _StatusMsg('Probe failed: $e', _MsgTone.err));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _activeJobId = null;
        });
        await _refreshStatus(silent: true);
      }
    }
  }

  Future<void> _cancelActiveJob() async {
    final jobId = _activeJobId;
    if (jobId == null) return;
    try {
      await _service.cancelJob(jobId);
      if (!mounted) return;
      setState(() {
        _activeJobId = null;
        _globalMsg = const _StatusMsg('Job cancelled.', _MsgTone.warn);
      });
      await _refreshStatus(silent: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _globalMsg = _StatusMsg('Cancel failed: $e', _MsgTone.err));
    }
  }

  Future<void> _downloadChips(List<int> chips) async {
    final dev = _selectedDevice;
    if (dev == null) {
      setState(() => _dlMsg = const _StatusMsg('Register a device first.', _MsgTone.err));
      return;
    }
    final label = sanitizeEepromLabel(_dlNameCtrl.text);
    setState(() {
      _busy = true;
      _dlProgress = 0;
      _dlMsg = const _StatusMsg('Starting read job...', _MsgTone.info);
    });
    final warnings = <String>[];
    try {
      for (final chip in chips) {
        final created = await _service.queueReadJob(
          deviceId: dev.id,
          chipAddr: chip,
          label: label,
        );
        if (!mounted) return;
        setState(() => _activeJobId = created.id);
        final job = await _waitForJob(created.id, (j) {
          final pct = j.progressBytes / kEepromSize;
          setState(() {
            _dlProgress = pct.clamp(0.0, 1.0);
            _dlMsg = _StatusMsg(
              j.status == 'pending'
                  ? 'Waiting for ESP8266 to read ${eepromChipHex(chip)}...'
                  : 'Reading ${eepromChipHex(chip)}... ${(pct * 100).round()}% (${j.progressBytes}/$kEepromSize B)',
              _MsgTone.info,
            );
          });
        });
        if (job.dumpId == null || job.dumpId!.isEmpty) {
          throw EepromApiException(
            job.errorMessage ?? 'Read ${job.status} on ${eepromChipHex(chip)}.',
          );
        }
        final bytes = await _service.downloadDumpBytes(
          dumpId: job.dumpId!,
          format: 'txt',
          name: label,
        );
        await saveOrShareEepromFile(
          bytes: bytes,
          fileName: '$label${eepromChipIndex(chip)}.txt',
          mimeType: 'text/plain; charset=utf-8',
        );
        if (job.status != 'completed') {
          warnings.add('${eepromChipHex(chip)}: ${job.errorMessage ?? job.status}');
        }
      }
      if (!mounted) return;
      setState(() {
        _dlMsg = warnings.isNotEmpty
            ? _StatusMsg(
                'Downloaded with warnings:\n${warnings.join('\n')}',
                _MsgTone.warn,
              )
            : _StatusMsg(
                chips.length == 2
                    ? 'Both files saved & archived to Cloud History (CRC32 verified).'
                    : 'File saved & archived to Cloud History (CRC32 verified).',
                _MsgTone.ok,
              );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _dlMsg = _StatusMsg('Download failed: $e', _MsgTone.err));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _dlProgress = null;
          _activeJobId = null;
        });
        await _refreshStatus(silent: true);
      }
    }
  }

  Future<void> _pickFileForChip(int chip) async {
    try {
      final picked = await pickEepromTextFile();
      if (picked == null || !mounted) return;
      setState(() {
        if (chip == 81) {
          _file51 = picked;
          _status51 = _StatusMsg('Selected: ${picked.name}', _MsgTone.info);
        } else {
          _file50 = picked;
          _status50 = _StatusMsg('Selected: ${picked.name}', _MsgTone.info);
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        final msg = _StatusMsg('File picker error: $e', _MsgTone.err);
        if (chip == 81) {
          _status51 = msg;
        } else {
          _status50 = msg;
        }
      });
    }
  }

  Future<void> _pasteHexForChip(int chip) async {
    final ctrl = TextEditingController();
    final pasted = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Paste .txt Hex (${eepromChipHex(chip)})'),
        content: SizedBox(
          width: 480,
          child: TextField(
            controller: ctrl,
            maxLines: 10,
            decoration: const InputDecoration(
              hintText: '0000: AA AA 55 55 ...',
              border: OutlineInputBorder(),
            ),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Use Content'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (pasted == null || pasted.trim().isEmpty || !mounted) return;
    final picked = PickedEepromFile(
      name: 'pasted_${chip == 81 ? '51' : '50'}.txt',
      content: pasted,
    );
    setState(() {
      if (chip == 81) {
        _file51 = picked;
        _status51 = _StatusMsg('Loaded pasted text (${pasted.length} chars)', _MsgTone.info);
      } else {
        _file50 = picked;
        _status50 = _StatusMsg('Loaded pasted text (${pasted.length} chars)', _MsgTone.info);
      }
    });
  }

  void _setChipStatus(int chip, _StatusMsg msg) {
    if (chip == 81) {
      _status51 = msg;
    } else {
      _status50 = msg;
    }
  }

  Future<void> _uploadOne(EepromDevice dev, int chip, PickedEepromFile file) async {
    setState(() {
      _setChipStatus(
        chip,
        _StatusMsg('Validating ${file.name} for ${eepromChipHex(chip)}...', _MsgTone.info),
      );
    });
    final parsed = parseEepromHexDump(file.content);
    if (!parsed.isValid) {
      setState(() {
        _setChipStatus(
          chip,
          _StatusMsg(
            'Refusing to flash ${eepromChipHex(chip)}: ${parsed.errorSummary}.',
            _MsgTone.err,
          ),
        );
      });
      return;
    }

    final label = sanitizeEepromLabel(
      file.name.replaceAll(RegExp(r'\.txt$', caseSensitive: false), ''),
    );
    setState(() {
      _ulProgress = 0;
      _setChipStatus(
        chip,
        _StatusMsg(
          'Uploading ${eepromChipHex(chip)} (CRC32 ${parsed.crc32})...',
          _MsgTone.info,
        ),
      );
    });

    final created = await _service.queueWriteJob(
      deviceId: dev.id,
      chipAddr: chip,
      label: label,
      crc32: parsed.crc32,
      bytes: parsed.bytes,
    );
    if (!mounted) return;
    setState(() => _activeJobId = created.id);

    final job = await _waitForJob(created.id, (j) {
      final pct = j.progressBytes / kEepromSize;
      setState(() {
        _ulProgress = pct.clamp(0.0, 1.0);
        _setChipStatus(
          chip,
          _StatusMsg(
            j.status == 'pending'
                ? 'Waiting for ESP8266 to write ${eepromChipHex(chip)}...'
                : 'Writing ${eepromChipHex(chip)}... ${(pct * 100).round()}% (${j.progressBytes}/$kEepromSize B)${pct >= 1.0 ? ' — verifying CRC32...' : ''}',
            _MsgTone.info,
          ),
        );
      });
    });

    if (!mounted) return;
    setState(() {
      if (job.status == 'completed') {
        _setChipStatus(
          chip,
          _StatusMsg(
            'Success: 32,768 bytes written & verified on ${eepromChipHex(chip)} (CRC32 ${job.resultCrc32 ?? parsed.crc32}).',
            _MsgTone.ok,
          ),
        );
      } else {
        _setChipStatus(
          chip,
          _StatusMsg(
            job.errorMessage ?? 'Write ${job.status} on ${eepromChipHex(chip)}.',
            _MsgTone.err,
          ),
        );
      }
    });
  }

  Future<void> _runUpload(List<int> chips) async {
    final dev = _selectedDevice;
    if (dev == null) {
      setState(() => _globalMsg = const _StatusMsg('Register a device first.', _MsgTone.err));
      return;
    }
    final want50 = chips.contains(80);
    final want51 = chips.contains(81);
    final f50 = want50 ? _file50 : null;
    final f51 = want51 ? _file51 : null;

    if (chips.length == 1 && want50 && f50 == null) {
      setState(() => _status50 = const _StatusMsg('Choose a file for Chip 0x50 first.', _MsgTone.err));
      return;
    }
    if (chips.length == 1 && want51 && f51 == null) {
      setState(() => _status51 = const _StatusMsg('Choose a file for Chip 0x51 first.', _MsgTone.err));
      return;
    }
    if (f50 == null && f51 == null) {
      setState(() => _status50 = const _StatusMsg('Choose at least one file first.', _MsgTone.err));
      return;
    }

    final targets = <String>[
      if (f50 != null) '0x50 (${f50.name})',
      if (f51 != null) '0x51 (${f51.name})',
    ];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Overwrite EEPROM?'),
        content: Text('Write to ${targets.join(' and ')}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Write'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() {
      _busy = true;
      if (want50) _status50 = null;
      if (want51) _status51 = null;
    });
    var activeChip = f50 != null ? 80 : 81;
    try {
      if (f50 != null) {
        activeChip = 80;
        await _uploadOne(dev, 80, f50);
      }
      if (f51 != null) {
        activeChip = 81;
        await _uploadOne(dev, 81, f51);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _setChipStatus(activeChip, _StatusMsg('Error: $e', _MsgTone.err)));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _ulProgress = null;
          _activeJobId = null;
        });
        await _refreshStatus(silent: true);
      }
    }
  }

  Future<void> _saveDump(EepromDump dump, String format) async {
    try {
      final label = sanitizeEepromLabel(dump.label);
      final bytes = await _service.downloadDumpBytes(
        dumpId: dump.id,
        format: format,
        name: label,
      );
      await saveOrShareEepromFile(
        bytes: bytes,
        fileName: '$label${eepromChipIndex(dump.chipAddr)}.$format',
        mimeType: format == 'bin'
            ? 'application/octet-stream'
            : 'text/plain; charset=utf-8',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _historyMsg = _StatusMsg('Save failed: $e', _MsgTone.err));
    }
  }

  Future<void> _verifyDump(EepromDump dump) async {
    final dev = _selectedDevice;
    if (dev == null) return;
    setState(() {
      _busy = true;
      _historyMsg = _StatusMsg(
        'Queueing verify for ${eepromChipHex(dump.chipAddr)} (${dump.label})...',
        _MsgTone.info,
      );
    });
    try {
      final created = await _service.queueVerifyJob(
        deviceId: dev.id,
        dumpId: dump.id,
        chipAddr: dump.chipAddr,
      );
      setState(() => _activeJobId = created.id);
      final job = await _waitForJob(created.id, (j) {
        final pct = ((j.progressBytes / kEepromSize) * 100).round();
        setState(() {
          _historyMsg = _StatusMsg(
            'Verifying ${eepromChipHex(dump.chipAddr)}... $pct%',
            _MsgTone.info,
          );
        });
      });
      if (!mounted) return;
      setState(() {
        _historyMsg = job.status == 'completed'
            ? _StatusMsg(
                'Verified OK: ${eepromChipHex(dump.chipAddr)} matches CRC32 ${job.resultCrc32 ?? dump.crc32}.',
                _MsgTone.ok,
              )
            : _StatusMsg(
                job.errorMessage ?? 'Verify ${job.status}.',
                _MsgTone.err,
              );
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _historyMsg = _StatusMsg('Verify failed: $e', _MsgTone.err));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _activeJobId = null;
        });
        await _refreshStatus(silent: true);
      }
    }
  }

  Future<void> _deleteDump(EepromDump dump) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Dump?'),
        content: Text(
          'Delete "${dump.label}" (${eepromChipHex(dump.chipAddr)}) from Cloud History?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _service.deleteDump(dump.id);
      if (!mounted) return;
      setState(() => _historyMsg = const _StatusMsg('Deleted.', _MsgTone.info));
      await _refreshStatus(silent: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _historyMsg = _StatusMsg('Delete failed: $e', _MsgTone.err));
    }
  }

  Widget _buildCard({required String title, required List<Widget> children}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.silverLight),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  Widget _buildStatusText(_StatusMsg? msg) {
    if (msg == null || msg.text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Text(
        msg.text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: _toneColor(msg.tone),
        ),
      ),
    );
  }

  Widget _buildMetaTile(String k, String v, double width) {
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.surfaceSilver,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: AppColors.silverLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              k,
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 2),
            Text(
              v,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChipUploadBlock(int chip, PickedEepromFile? file, _StatusMsg? status) {
    final hex = eepromChipHex(chip);
    return Container(
      padding: const EdgeInsets.all(10),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceSilver,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.silverLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Chip $hex file${file != null ? ': ${file.name}' : ' (none selected)'}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _pickFileForChip(chip),
                icon: const Icon(Icons.upload_file_rounded, size: 16),
                label: Text('Choose $hex'),
              ),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _pasteHexForChip(chip),
                icon: const Icon(Icons.content_paste_rounded, size: 16),
                label: const Text('Paste'),
              ),
              FilledButton.icon(
                onPressed: _busy ? null : () => _runUpload([chip]),
                icon: const Icon(Icons.memory_rounded, size: 16),
                label: Text('Upload $hex'),
              ),
            ],
          ),
          _buildStatusText(status),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.isAdmin) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Access Restricted. Only admins can use EEPROM Tool.'),
        ),
      );
    }

    if (_checkingSession) {
      return const Center(child: CircularProgressIndicator());
    }

    if (!_signedIn) {
      return Container(
        color: AppColors.background,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: _buildCard(
                title: 'Connect eeprom-tool Account',
                children: [
                  const Text(
                    'Sign in once with your eeprom-tool email and password (saved securely on this device).',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'eeprom-tool email',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _passCtrl,
                    obscureText: true,
                    onSubmitted: (_) => _signingIn ? null : _signInEeprom(),
                    decoration: const InputDecoration(
                      labelText: 'Password',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _signingIn ? null : _signInEeprom,
                    icon: const Icon(Icons.lock_open_rounded, size: 18),
                    label: Text(_signingIn ? 'Signing in...' : 'Connect'),
                  ),
                  _buildStatusText(_authMsg),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final dev = _selectedDevice;
    final previewName = sanitizeEepromLabel(_dlNameCtrl.text);

    return Container(
      color: AppColors.background,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 560;
          final innerMaxW = constraints.maxWidth > 760 ? 760.0 : constraints.maxWidth;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: innerMaxW),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── Device Card ──────────────────────────────────────────
                    _buildCard(
                      title: 'ESP8266 Device (24LC256 • 0x50 & 0x51)',
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: (dev?.online ?? false)
                                    ? AppColors.successLight
                                    : AppColors.errorLight,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                dev == null
                                    ? 'No Device'
                                    : (dev.online ? 'Online' : 'Offline'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: (dev?.online ?? false)
                                      ? AppColors.success
                                      : AppColors.error,
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: _loading ? null : () => _refreshStatus(),
                              icon: const Icon(Icons.refresh_rounded, size: 16),
                              label: const Text('Refresh'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _busy || dev == null ? null : _probeChips,
                              icon: const Icon(Icons.sensors_rounded, size: 16),
                              label: const Text('Probe Chips'),
                            ),
                            if (_activeJobId != null)
                              OutlinedButton.icon(
                                onPressed: _cancelActiveJob,
                                icon: const Icon(Icons.cancel_outlined, size: 16),
                                label: const Text('Cancel Job'),
                              ),
                          ],
                        ),
                        if (_loading && _devices.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 16),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                        if (dev != null) ...[
                          const SizedBox(height: 12),
                          if (_devices.length > 1) ...[
                            DropdownButtonFormField<String>(
                              initialValue: dev.id,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Active ESP8266',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: _devices
                                  .map(
                                    (d) => DropdownMenuItem<String>(
                                      value: d.id,
                                      child: Text(
                                        '${d.name} (${d.deviceKey})',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _selectedDeviceId = val);
                                }
                              },
                            ),
                            const SizedBox(height: 10),
                          ],
                          LayoutBuilder(
                            builder: (context, gridC) {
                              final tileW = isWide || gridC.maxWidth >= 320
                                  ? (gridC.maxWidth - 8) / 2
                                  : gridC.maxWidth;
                              return Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  _buildMetaTile(
                                    'Connection',
                                    dev.online
                                        ? 'Online (${_formatAgo(dev.lastSeenAgoMs)})'
                                        : 'Offline (${_formatAgo(dev.lastSeenAgoMs)})',
                                    tileW,
                                  ),
                                  _buildMetaTile(
                                    'Chips Detected',
                                    '${dev.chip50Present ? '0x50 OK' : '0x50 missing'} / ${dev.chip51Present ? '0x51 OK' : '0x51 missing'}',
                                    tileW,
                                  ),
                                  _buildMetaTile(
                                    'Wi-Fi / LAN IP',
                                    '${dev.wifiRssi != null ? '${dev.wifiRssi} dBm' : '-'}${dev.localIp != null && dev.localIp!.isNotEmpty ? ' (${dev.localIp})' : ''}',
                                    tileW,
                                  ),
                                  _buildMetaTile(
                                    'Free Heap / FW',
                                    '${dev.freeHeap != null ? '${(dev.freeHeap! / 1024).round()} KB' : '-'}${dev.firmwareVersion != null && dev.firmwareVersion!.isNotEmpty ? ' / ${dev.firmwareVersion}' : ''}',
                                    tileW,
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton(
                                onPressed: _busy ? null : _rotateToken,
                                child: const Text('Rotate Device Token'),
                              ),
                              OutlinedButton(
                                onPressed: () => setState(
                                  () => _showAddDevice = !_showAddDevice,
                                ),
                                child: Text(
                                  _showAddDevice
                                      ? 'Hide Add Device'
                                      : '+ Add Device',
                                ),
                              ),
                              OutlinedButton(
                                onPressed: _busy ? null : _signOutEeprom,
                                child: const Text('Disconnect EEPROM'),
                              ),
                            ],
                          ),
                        ],
                        if (_showAddDevice) ...[
                          const Divider(height: 22),
                          TextField(
                            controller: _newKeyCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Device key (letters, numbers, _ or -)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _newNameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Friendly name',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: 8),
                          FilledButton(
                            onPressed: _busy ? null : _createDevice,
                            child: const Text('Create Device & Token'),
                          ),
                        ],
                        if (_secretKey != null && _secretToken != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF7ED),
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                              border: Border.all(color: const Color(0xFFFDBA74)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Save now — shown only once:',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 6),
                                SelectableText(
                                  'const char* DEVICE_KEY   = "$_secretKey";\nconst char* DEVICE_TOKEN = "$_secretToken";',
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 11.5,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    OutlinedButton(
                                      onPressed: () {
                                        Clipboard.setData(
                                          ClipboardData(
                                            text:
                                                'const char* DEVICE_KEY   = "$_secretKey";\nconst char* DEVICE_TOKEN = "$_secretToken";',
                                          ),
                                        );
                                        setState(() => _globalMsg = const _StatusMsg(
                                              'Copied DEVICE_KEY & DEVICE_TOKEN.',
                                              _MsgTone.ok,
                                            ));
                                      },
                                      child: const Text('Copy Lines'),
                                    ),
                                    OutlinedButton(
                                      onPressed: () => setState(() {
                                        _secretKey = null;
                                        _secretToken = null;
                                      }),
                                      child: const Text('Done'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                        _buildStatusText(_globalMsg),
                      ],
                    ),

                    // ── Download Card ────────────────────────────────────────
                    _buildCard(
                      title: 'Download From EEPROM',
                      children: [
                        TextField(
                          controller: _dlNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'File name',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Will save as: ${previewName}1.txt & ${previewName}2.txt',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed:
                                  _busy ? null : () => _downloadChips([80, 81]),
                              icon: const Icon(Icons.download_rounded, size: 18),
                              label: const Text('Download Both'),
                            ),
                            OutlinedButton(
                              onPressed: _busy ? null : () => _downloadChips([80]),
                              child: const Text('0x50 only'),
                            ),
                            OutlinedButton(
                              onPressed: _busy ? null : () => _downloadChips([81]),
                              child: const Text('0x51 only'),
                            ),
                          ],
                        ),
                        if (_dlProgress != null) ...[
                          const SizedBox(height: 10),
                          LinearProgressIndicator(value: _dlProgress),
                        ],
                        _buildStatusText(_dlMsg),
                      ],
                    ),

                    // ── Upload Card ──────────────────────────────────────────
                    _buildCard(
                      title: 'Upload & Write To EEPROM',
                      children: [
                        _buildChipUploadBlock(80, _file50, _status50),
                        _buildChipUploadBlock(81, _file51, _status51),
                        FilledButton.icon(
                          onPressed: _busy ? null : () => _runUpload([80, 81]),
                          icon: const Icon(Icons.flash_on_rounded, size: 18),
                          label: const Text('Upload Both & Write'),
                        ),
                        if (_ulProgress != null) ...[
                          const SizedBox(height: 10),
                          LinearProgressIndicator(value: _ulProgress),
                        ],
                      ],
                    ),

                    // ── Cloud History Card ───────────────────────────────────
                    _buildCard(
                      title: 'Cloud Dump History',
                      children: [
                        _buildStatusText(_historyMsg),
                        if (_dumps.isEmpty)
                          const Padding(
                            padding: EdgeInsets.only(top: 6),
                            child: Text(
                              'No saved dumps yet.',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          )
                        else
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _dumps.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final d = _dumps[index];
                              final dateStr = d.createdAt != null
                                  ? DateFormat('dd MMM yyyy, HH:mm')
                                      .format(d.createdAt!)
                                  : '';
                              final dirLabel = d.direction == 'read_from_chip'
                                  ? 'Read'
                                  : 'Uploaded';
                              return Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceSilver,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.sm),
                                  border:
                                      Border.all(color: AppColors.silverLight),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${d.label} • ${eepromChipHex(d.chipAddr)} ($dirLabel)',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'CRC32: ${d.crc32} • ${d.byteLength} B${dateStr.isNotEmpty ? ' • $dateStr' : ''}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        OutlinedButton(
                                          onPressed: () => _saveDump(d, 'txt'),
                                          child: const Text('Save .txt'),
                                        ),
                                        OutlinedButton(
                                          onPressed: () => _saveDump(d, 'bin'),
                                          child: const Text('Save .bin'),
                                        ),
                                        OutlinedButton(
                                          onPressed: _busy
                                              ? null
                                              : () => _verifyDump(d),
                                          child: const Text('Verify on Chip'),
                                        ),
                                        OutlinedButton(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: AppColors.error,
                                          ),
                                          onPressed: () => _deleteDump(d),
                                          child: const Text('Delete'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
