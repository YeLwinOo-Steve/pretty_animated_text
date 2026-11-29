import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pretty_animated_text/pretty_animated_text.dart';

/// The glyph centers GravityText paints this frame, in pixels.
List<Offset> _glyphCenters(WidgetTester tester) {
  final paint = tester.renderObject<RenderCustomPaint>(find.descendant(
    of: find.byType(GravityText),
    matching: find.byType(CustomPaint),
  ));
  final canvas = TestRecordingCanvas();
  paint.painter!.paint(canvas, paint.size);
  return [
    for (final call in canvas.invocations)
      if (call.invocation.memberName == #translate)
        Offset(
          call.invocation.positionalArguments[0] as double,
          call.invocation.positionalArguments[1] as double,
        ),
  ];
}

Widget _host({String text = 'Hello'}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: SizedBox(
        width: 400,
        height: 300,
        child: GravityText(
          text: text,
          style: const TextStyle(fontSize: 20),
          // 1 ms per segment: every glyph is released almost immediately.
          config: const AnimationConfig(duration: Duration(milliseconds: 1)),
        ),
      ),
    ),
  );
}

void main() {
  // Runs twice to cover a second GravityText after Forge2D is initialised.
  for (final run in [1, 2]) {
    testWidgets('glyphs fall to the floor (run $run)', (tester) async {
      await tester.pumpWidget(_host());
      await tester.pump();
      final start = _glyphCenters(tester);
      expect(start, hasLength(5));

      for (var i = 0; i < 180; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final end = _glyphCenters(tester);
      expect(end, hasLength(5));

      for (var i = 0; i < start.length; i++) {
        // Text starts vertically centred (~150 px); the floor is at 300 px.
        expect(end[i].dy, greaterThan(start[i].dy + 60),
            reason: 'glyph $i did not fall');
        expect(end[i].dy, lessThanOrEqualTo(300));
      }

      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('glyphs are painted at their reading positions before falling',
      (tester) async {
    await tester.pumpWidget(_host(text: 'ab'));
    final centers = _glyphCenters(tester);
    expect(centers, hasLength(2));
    expect(centers[1].dx, greaterThan(centers[0].dx));
    expect(centers[0].dy, closeTo(centers[1].dy, 0.5));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('disposing mid-simulation destroys the world cleanly',
      (tester) async {
    await tester.pumpWidget(_host());
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
}
