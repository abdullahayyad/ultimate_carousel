import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ultimate_carousel/ultimate_carousel.dart';

const List<(String, IndicatorEffect)> allIndicators =
    <(String, IndicatorEffect)>[
  ('worm', IndicatorEffect.worm()),
  ('thin worm', IndicatorEffect.worm(style: WormStyle.thin)),
  ('underground worm', IndicatorEffect.worm(style: WormStyle.underground)),
  (
    'thin underground worm',
    IndicatorEffect.worm(style: WormStyle.thinUnderground),
  ),
  ('expanding dots', IndicatorEffect.expandingDots()),
  ('jumping dot', IndicatorEffect.jumpingDot(verticalOffset: 6)),
  ('scrolling dots', IndicatorEffect.scrollingDots()),
  (
    'scrolling dots, fixed center',
    IndicatorEffect.scrollingDots(fixedCenter: true),
  ),
  ('slide', IndicatorEffect.slide()),
  ('slide underneath', IndicatorEffect.slide(underneath: true)),
  ('scale', IndicatorEffect.scale()),
  ('swap', IndicatorEffect.swap()),
  ('swap y', IndicatorEffect.swap(style: SwapStyle.yRotation)),
  ('swap z', IndicatorEffect.swap(style: SwapStyle.zRotation)),
  ('color transition', IndicatorEffect.colorTransition()),
  ('fill', IndicatorEffect.fill()),
  ('segments', IndicatorEffect.segments()),
  ('timed segments', IndicatorEffect.segments(timed: true)),
  ('line', IndicatorEffect.line()),
  ('line fill', IndicatorEffect.line(fill: true)),
  ('fraction', IndicatorEffect.fraction()),
  ('drop', IndicatorEffect.drop()),
  ('growing drop', IndicatorEffect.drop(dropScale: 1.3)),
  ('wave', IndicatorEffect.wave()),
  ('radio', IndicatorEffect.radio()),
  ('filled radio', IndicatorEffect.radio(paintStyle: PaintingStyle.fill)),
];

/// Records the clip rectangles an indicator paints through.
class _ClipRecorder implements Canvas {
  final List<Rect> clips = <Rect>[];

  @override
  void clipRect(
    Rect rect, {
    ui.ClipOp clipOp = ui.ClipOp.intersect,
    bool doAntiAlias = true,
  }) {
    clips.add(rect);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  test('every indicator paints a countdown at every position', () {
    for (final (String _, IndicatorEffect effect) in allIndicators) {
      for (int count = 1; count <= 6; count++) {
        final Size size = effect.calculateSize(count);
        for (double page = 0; page <= count; page += 0.1) {
          final ui.PictureRecorder recorder = ui.PictureRecorder();
          effect.paintCountdown(Canvas(recorder), size, page, count, 0.5);
          recorder.endRecording().dispose();
        }
      }
    }
  });

  test('timed segments fill the current bar with autoplay', () {
    const SegmentsIndicatorEffect effect = SegmentsIndicatorEffect(
      timed: true,
      dotWidth: 20,
      spacing: 0,
    );
    expect(effect.followsAutoPlay, isTrue);
    expect(const SegmentsIndicatorEffect().followsAutoPlay, isFalse);
    final Size size = effect.calculateSize(3);
    List<double> fills(double page, double progress) {
      final _ClipRecorder canvas = _ClipRecorder();
      effect.paintCountdown(canvas, size, page, 3, progress);
      return <double>[for (final Rect clip in canvas.clips) clip.width / 20];
    }

    // Resting on the second item: the first bar is full, the second fills.
    expect(fills(1, 0.25), <double>[1, 0.25]);
    // Moving on: the item being left counts as seen.
    expect(fills(1.5, 0), <double>[1, 1]);
    // Back at the start of a loop, only the first bar fills.
    expect(fills(0, 0.5), <double>[0.5]);
    expect(fills(2.5, 0), <double>[1, 1, 1]);
  });

  testWidgets('timed segments follow the autoplay countdown', (
    WidgetTester tester,
  ) async {
    final UltimateCarouselController controller = UltimateCarouselController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: <Widget>[
            SizedBox(
              width: 400,
              height: 200,
              child: UltimateCarousel(
                controller: controller,
                autoPlay: const CarouselAutoPlay(
                  interval: Duration(seconds: 2),
                ),
                children: <Widget>[
                  for (int i = 0; i < 3; i++) Text('$i'),
                ],
              ),
            ),
            CarouselIndicator(
              controller: controller,
              effect: const IndicatorEffect.segments(timed: true),
            ),
          ],
        ),
      ),
    );
    expect(controller.isAutoPlayWaiting, isTrue);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(controller.autoPlayProgress, closeTo(0.5, 0.05));

    // A touch pauses autoplay and ends the wait.
    final TestGesture gesture = await tester.startGesture(
      tester.getCenter(find.byType(UltimateCarousel)),
    );
    await tester.pump();
    expect(controller.isAutoPlayWaiting, isFalse);
    expect(controller.autoPlayProgress, 0);
    await gesture.up();
    await tester.pump();
    expect(controller.isAutoPlayWaiting, isTrue);

    controller.stopAutoPlay();
    await tester.pump();
    expect(controller.isAutoPlayWaiting, isFalse);
  });

  for (final (String name, IndicatorEffect effect) in allIndicators) {
    test('$name paints every position', () {
      for (int count = 1; count <= 12; count++) {
        final Size size = effect.calculateSize(count);
        expect(size.width, greaterThan(0));
        expect(size.height, greaterThan(0));
        for (double page = 0; page <= count; page += 0.05) {
          final ui.PictureRecorder recorder = ui.PictureRecorder();
          effect.paint(Canvas(recorder), size, page, count);
          recorder.endRecording().dispose();
        }
      }
    });
  }

  testWidgets('follows the carousel and moves it on tap', (
    WidgetTester tester,
  ) async {
    final UltimateCarouselController controller = UltimateCarouselController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: <Widget>[
            SizedBox(
              width: 400,
              height: 200,
              child: UltimateCarousel(
                controller: controller,
                children: <Widget>[
                  for (int i = 0; i < 5; i++) Text('$i'),
                ],
              ),
            ),
            CarouselIndicator(
              key: const ValueKey<String>('dots'),
              controller: controller,
              effect: const IndicatorEffect.slide(
                dotWidth: 10,
                spacing: 10,
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    final Finder dots = find.byKey(const ValueKey<String>('dots'));
    expect(tester.getSize(dots), const Size(90, 10));

    final Offset topLeft = tester.getTopLeft(dots);
    await tester.tapAt(topLeft + const Offset(65, 5));
    await tester.pumpAndSettle();
    expect(controller.currentIndex, 3);
  });

  testWidgets('works with a fixed page', (WidgetTester tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: Center(
          child: CarouselIndicator.value(
            page: 2.5,
            count: 6,
            axis: Axis.vertical,
            effect: IndicatorEffect.expandingDots(),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(CarouselIndicator), findsOneWidget);
  });
}
