import 'dart:typed_data';

import 'package:engineer_schedule_app/models/profile_model.dart';
import 'package:engineer_schedule_app/models/user_permissions_model.dart';
import 'package:engineer_schedule_app/providers/auth_provider.dart';
import 'package:engineer_schedule_app/services/eeprom_service.dart';
import 'package:engineer_schedule_app/utils/eeprom_hex_codec.dart';
import 'package:engineer_schedule_app/widgets/eeprom_tool_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeAuthProvider extends ChangeNotifier implements AuthProvider {
  final ProfileModel _fakeProfile;

  _FakeAuthProvider({required String role})
      : _fakeProfile = ProfileModel(
          id: 'u-1',
          email: role == 'admin' ? 'admin@example.com' : 'user@example.com',
          fullName: role == 'admin' ? 'Admin User' : 'Regular User',
          role: role,
          permissions: UserPermissions.defaultForRole(role),
        );

  @override
  ProfileModel? get profile => _fakeProfile;

  @override
  bool get isAuthenticated => true;

  @override
  bool get isAdmin => _fakeProfile.isAdmin;

  @override
  bool get isLoading => false;

  @override
  String? get error => null;

  @override
  String get currentUserId => _fakeProfile.id;

  @override
  bool canView(AppTab tab) => _fakeProfile.canView(tab);

  @override
  bool canEdit(AppTab tab) => _fakeProfile.canEdit(tab);

  @override
  bool canDelete(AppTab tab) => _fakeProfile.canDelete(tab);

  @override
  void updateProfileLocally(ProfileModel updated) {}

  @override
  Future<bool> signIn(String email, String password) async => true;

  @override
  Future<void> signOut() async {}

  @override
  Future<void> loadProfile() async {}

  @override
  void clearError() {}
}

class _FakeEepromService extends EepromService {
  final bool _signedIn;

  _FakeEepromService({bool signedIn = true}) : _signedIn = signedIn;

  @override
  bool get isSignedIn => _signedIn;

  @override
  Future<bool> restoreSession() async => _signedIn;

  @override
  Future<void> signIn(String email, String password) async {}

  @override
  Future<void> signOut() async {}

  @override
  Future<EepromStatusSnapshot> fetchStatus() async {
    return EepromStatusSnapshot(
      devices: const [
        EepromDevice(
          id: 'd-1',
          deviceKey: 'agr',
          name: 'amar',
          chip50Present: true,
          chip51Present: true,
          wifiRssi: -45,
          localIp: '192.168.1.50',
          firmwareVersion: 'supa-v1',
          freeHeap: 38568,
          online: true,
          lastSeenAgoMs: 3000,
        ),
      ],
      jobs: const [],
      dumps: [
        EepromDump(
          id: 'dump-1',
          deviceId: 'd-1',
          chipAddr: 81,
          direction: 'read_from_chip',
          label: 'backup',
          byteLength: 32768,
          crc32: 'CDF64A97',
          createdAt: DateTime(2026, 12, 30, 14, 0),
        ),
      ],
    );
  }
}

void main() {
  test('parseEepromHexDump parses valid 32768-byte dump and computes CRC32', () {
    final buf = StringBuffer();
    buf.writeln('# EEPROM dump (0x50) - 32768 bytes');
    for (var addr = 0; addr < kEepromSize; addr += 16) {
      final hexAddr = addr.toRadixString(16).toUpperCase().padLeft(4, '0');
      buf.write('$hexAddr:');
      for (var i = 0; i < 16; i++) {
        buf.write(' FF');
      }
      buf.writeln();
    }
    final parsed = parseEepromHexDump(buf.toString());
    expect(parsed.isValid, isTrue);
    expect(parsed.uniqueCount, kEepromSize);
    expect(parsed.duplicates, 0);
    expect(parsed.outOfRange, 0);
    expect(parsed.oddNibbles, 0);
    expect(parsed.crc32, eepromCrc32Hex(Uint8List.fromList(List.filled(kEepromSize, 0xFF))));
  });

  test('parseEepromHexDump rejects incomplete, duplicate, and odd-nibble files', () {
    final bad = parseEepromHexDump('0000: AA BB C\n0000: DD EE\n8000: 11');
    expect(bad.isValid, isFalse);
    expect(bad.duplicates, 2);
    expect(bad.outOfRange, 1);
    expect(bad.oddNibbles, 1);
  });

  for (final size in const [Size(360, 800), Size(800, 600)]) {
    testWidgets(
      'EepromToolView renders cleanly for admin at ${size.width.toInt()}x${size.height.toInt()}',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ChangeNotifierProvider<AuthProvider>.value(
            value: _FakeAuthProvider(role: 'admin'),
            child: MaterialApp(
              home: Scaffold(
                body: EepromToolView(
                  service: _FakeEepromService(),
                  enableAutoRefresh: false,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Device'), findsOneWidget);
        expect(find.text('Download'), findsOneWidget);
        expect(find.text('Upload'), findsOneWidget);
        expect(find.text('Cloud Dump History'), findsNothing);
        expect(find.text('Probe Chips'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Download'));
        await tester.pumpAndSettle();
        expect(find.text('Download Both'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('Upload'));
        await tester.pumpAndSettle();
        expect(find.text('Upload 0x50'), findsOneWidget);
        expect(find.text('Upload 0x51'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('EepromToolView shows eeprom-tool login card when signed out', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: _FakeAuthProvider(role: 'admin'),
        child: MaterialApp(
          home: Scaffold(
            body: EepromToolView(
              service: _FakeEepromService(signedIn: false),
              enableAutoRefresh: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Connect eeprom-tool Account'), findsOneWidget);
    expect(find.text('Connect'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('EepromToolView denies non-admin users', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: _FakeAuthProvider(role: 'user'),
        child: MaterialApp(
          home: Scaffold(
            body: EepromToolView(
              service: _FakeEepromService(),
              enableAutoRefresh: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Access Restricted'), findsOneWidget);
    expect(find.text('Download Both'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
