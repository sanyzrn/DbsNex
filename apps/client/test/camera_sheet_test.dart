import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/screens/camera_sheet.dart';

const _back = CameraDescription(
  name: '0',
  lensDirection: CameraLensDirection.back,
  sensorOrientation: 90,
);
const _front = CameraDescription(
  name: '1',
  lensDirection: CameraLensDirection.front,
  sensorOrientation: 270,
);

/// Opens the camera from a button and records how it ended.
class _Opener extends StatefulWidget {
  const _Opener({
    required this.cameras,
    required this.onDone,
    this.video = false,
  });

  final Future<List<CameraDescription>> Function() cameras;
  final bool video;
  final void Function(Object? outcome) onDone;

  @override
  State<_Opener> createState() => _OpenerState();
}

class _OpenerState extends State<_Opener> {
  @override
  Widget build(BuildContext context) => Center(
    child: TextButton(
      onPressed: () async {
        try {
          widget.onDone(
            await showNexCamera(
              context,
              cameras: widget.cameras,
              video: widget.video,
            ),
          );
        } on NexCameraUnavailable catch (error) {
          widget.onDone(error);
        }
      },
      child: const Text('open'),
    ),
  );
}

Future<List<Object?>> _open(
  WidgetTester tester,
  Future<List<CameraDescription>> Function() cameras, {
  bool video = false,
}) async {
  final outcomes = <Object?>[];
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: _Opener(cameras: cameras, onDone: outcomes.add, video: video),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return outcomes;
}

/// Lets the panel's give-up timer run out, so no test ends with it pending.
Future<void> _drain(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 9));

void _mockCamera(
  WidgetTester tester, {
  required Future<Object?> Function(MethodCall) capture,
}) {
  const camera = MethodChannel('plugins.flutter.io/camera');
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(camera, (call) async {
    switch (call.method) {
      case 'create':
        return {'cameraId': 1};
      case 'initialize':
        await messenger.handlePlatformMessage(
          'flutter.io/cameraPlugin/camera1',
          const StandardMethodCodec().encodeMethodCall(
            const MethodCall('initialized', {
              'previewWidth': 480.0,
              'previewHeight': 640.0,
              'exposureMode': 'auto',
              'exposurePointSupported': false,
              'focusMode': 'auto',
              'focusPointSupported': false,
            }),
          ),
          null,
        );
        return <String, Object?>{};
      default:
        return capture(call);
    }
  });
  addTearDown(() => messenger.setMockMethodCallHandler(camera, null));
}

Finder get _shutter => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == 'Take photo',
);

void main() {
  testWidgets('no camera at all falls back to the camera app', (tester) async {
    final outcomes = await _open(tester, () async => []);
    expect(outcomes.single, isA<NexCameraUnavailable>());
    expect(find.byType(NexCameraSheet), findsNothing);
    await _drain(tester);
  });

  testWidgets('a camera lookup that fails falls back too', (tester) async {
    final outcomes = await _open(tester, () async => throw StateError('x'));
    expect(outcomes.single, isA<NexCameraUnavailable>());
    await _drain(tester);
  });

  testWidgets(
    'the wait says so, and offers the system camera before giving up',
    (tester) async {
      // The panel is not black while the sensor is being asked for: a faint
      // skeleton and the words, in the same voice the microphone permission
      // bar speaks in.
      final outcomes = await _open(tester, () async => [_back]);
      expect(find.textContaining('Turning the camera on'), findsOneWidget);
      expect(find.byIcon(Icons.photo_camera_outlined), findsOneWidget);
      expect(find.text('Use the camera app'), findsNothing);
      // Six seconds in — two before the timeout — the way out arrives while
      // there is still time to take it.
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('Use the camera app'), findsOneWidget);
      await _drain(tester);
      expect(outcomes, isEmpty);
    },
  );

  testWidgets('a camera that will not open offers the camera app', (
    tester,
  ) async {
    // No camera plugin under test: opening it never answers, and the panel
    // gives up on it.
    final outcomes = await _open(tester, () async => [_back]);
    expect(find.textContaining("Nex can't open the camera"), findsNothing);
    await tester.pump(const Duration(seconds: 9));
    expect(find.byType(NexCameraSheet), findsOneWidget);
    expect(find.textContaining("Nex can't open the camera"), findsOneWidget);
    await tester.tap(find.text('Use the camera app'));
    await tester.pumpAndSettle();
    expect(outcomes.single, isA<NexCameraUnavailable>());
    await _drain(tester);
  });

  testWidgets('a failed still capture reports the error and enables a retry', (
    tester,
  ) async {
    var attempts = 0;
    _mockCamera(
      tester,
      capture: (call) async {
        if (call.method == 'takePicture' && ++attempts == 1) {
          throw PlatformException(code: 'capture_failed');
        }
        return call.method == 'takePicture' ? '/tmp/camera-test.jpg' : null;
      },
    );
    final outcomes = await _open(tester, () async => [_back]);
    expect(find.byType(CameraPreview), findsOneWidget);
    await tester.tap(_shutter);
    await tester.pumpAndSettle();
    expect(find.textContaining('Capture could not be stored'), findsOneWidget);
    expect(outcomes, isEmpty);

    await tester.tap(_shutter);
    await tester.pumpAndSettle();
    expect(outcomes.single, isA<NexCameraShot>());
    expect(attempts, 2);
    await _drain(tester);
  });

  testWidgets('Back and the scrim leave a recording open; Discard cancels it', (
    tester,
  ) async {
    var stops = 0;
    _mockCamera(
      tester,
      capture: (call) async {
        if (call.method != 'stopVideoRecording') return null;
        stops++;
        return '/tmp/camera-test.mp4';
      },
    );
    final outcomes = await _open(tester, () async => [_back], video: true);
    expect(find.byType(CameraPreview), findsOneWidget);
    final held = await tester.startGesture(tester.getCenter(_shutter));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.byTooltip('Discard'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    expect(outcomes, isEmpty);
    expect(stops, 0);

    await tester.tap(find.byTooltip('Discard'));
    await held.up();
    await tester.pumpAndSettle();
    expect(outcomes, [null]);
    expect(stops, 1);
    await _drain(tester);
  });

  testWidgets('the grab handle closes without taking a photo', (tester) async {
    final outcomes = await _open(tester, () async => [_back]);
    final handle = find.byKey(const ValueKey('nex-sheet-handle'));
    expect(handle, findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_down), findsNothing);
    await tester.tap(handle);
    await tester.pumpAndSettle();
    expect(find.byType(NexCameraSheet), findsNothing);
    expect(outcomes, [null]);
    await _drain(tester);
  });

  testWidgets('the menu switches camera and cycles the flash', (tester) async {
    await _open(tester, () async => [_back, _front]);
    await tester.tap(find.byTooltip('Camera options'));
    await tester.pumpAndSettle();
    expect(find.text('Switch camera'), findsOneWidget);
    expect(find.text('Flash off'), findsOneWidget);

    await tester.tap(find.text('Flash off'));
    await tester.pumpAndSettle();
    expect(find.text('Flash auto'), findsOneWidget);
    await tester.tap(find.text('Flash auto'));
    await tester.pumpAndSettle();
    expect(find.text('Flash on'), findsOneWidget);
    await tester.tap(find.text('Flash on'));
    await tester.pumpAndSettle();
    expect(find.text('Flash off'), findsOneWidget);

    // Tapping anywhere else on the panel puts the menu away.
    await tester.tapAt(tester.getCenter(find.byType(NexCameraSheet)));
    await tester.pumpAndSettle();
    final menu = tester.widget<IgnorePointer>(
      find
          .ancestor(
            of: find.text('Flash off'),
            matching: find.byType(IgnorePointer),
          )
          .first,
    );
    expect(menu.ignoring, isTrue);
    await _drain(tester);
  });

  testWidgets('one camera means no switch in the menu', (tester) async {
    await _open(tester, () async => [_back]);
    await tester.tap(find.byTooltip('Camera options'));
    await tester.pumpAndSettle();
    expect(find.text('Switch camera'), findsNothing);
    await _drain(tester);
  });

  testWidgets('the video panel says what a hold does, the photo one does not', (
    tester,
  ) async {
    await _open(tester, () async => [_back], video: true);
    expect(find.text('Hold the shutter to record a video'), findsOneWidget);
    // The hold is spoken with the shutter, not only drawn under it.
    final semantics = tester.ensureSemantics();
    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('Take photo'))).hint,
      'Hold the shutter to record a video',
    );
    semantics.dispose();
    await tester.tap(find.byTooltip('Close camera'));
    await tester.pumpAndSettle();
    await _drain(tester);

    await _open(tester, () async => [_back]);
    expect(find.text('Hold the shutter to record a video'), findsNothing);
    await _drain(tester);
  });

  testWidgets('pulled down, the panel closes', (tester) async {
    final outcomes = await _open(tester, () async => [_back]);
    await tester.fling(find.byType(NexCameraSheet), const Offset(0, 300), 1500);
    await tester.pumpAndSettle();
    expect(find.byType(NexCameraSheet), findsNothing);
    expect(outcomes, [null]);
    await _drain(tester);
  });
}
