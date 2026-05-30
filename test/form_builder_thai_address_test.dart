// test/form_builder_thai_address_test.dart
//
// BLIND test suite for `form_builder_thai_provinces` — authored from the public
// API contract only (no peek at lib/). Drives the field through a real
// FormBuilder + GlobalKey<FormBuilderState>, the same way a consumer would.
//
// GROUND TRUTH (read from thai_provinces 0.2.0 dataset, areas_data.g.dart):
//   - Subdistrict 100101 = "พระบรมมหาราชวัง" / "Phra Borom Maha Ratchawang",
//     district 1001, province 10, postcode 10200.
//   - District 1001  = "เขตพระนคร" / "Khet Phra Nakhon", province 10.
//   - Province 10    = "กรุงเทพมหานคร" / "Bangkok".
//   - Subdistrict 500101 = "ศรีภูมิ" / "Si Phum", district 5001, province 50,
//     postcode 50200.
//   - District 5001  = "เมืองเชียงใหม่" / "Mueang Chiang Mai".
//   - Province 50    = "เชียงใหม่" / "Chiang Mai".
//   These are used so `fromCodes(subdistrictCode: 100101)` derives a COMPLETE
//   selection whose province.code == 10 and province.nameTh == "กรุงเทพมหานคร".
//
// Default validator message (ThaiAddressLanguage.thai) = "กรุณาเลือกที่อยู่ให้ครบ".

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';

// Single barrel: re-exports the core (ThaiAddressSelection / picker / etc.).
import 'package:form_builder_thai_provinces/form_builder_thai_provinces.dart';

void main() {
  // A complete Bangkok selection: province 10 / district 1001 / subdistrict 100101.
  final bangkok = ThaiAddressSelection.fromCodes(subdistrictCode: 100101);
  // A second, DIFFERENT complete selection: Chiang Mai, province 50.
  final chiangMai = ThaiAddressSelection.fromCodes(subdistrictCode: 500101);

  // Guard the ground-truth assumptions themselves, so a dataset change that
  // would silently invalidate the fixtures fails loudly here instead of in a
  // confusing downstream expect.
  group('ground-truth fixtures', () {
    test('fromCodes(100101) is a complete Bangkok selection', () {
      expect(bangkok.isComplete, isTrue);
      expect(bangkok.province!.code, 10);
      expect(bangkok.province!.nameTh, 'กรุงเทพมหานคร');
      expect(bangkok.district!.code, 1001);
      expect(bangkok.subdistrict!.code, 100101);
      expect(bangkok.postcode, 10200);
    });

    test('fromCodes(500101) is a complete Chiang Mai selection', () {
      expect(chiangMai.isComplete, isTrue);
      expect(chiangMai.province!.code, 50);
      expect(chiangMai.province!.nameTh, 'เชียงใหม่');
      expect(chiangMai != bangkok, isTrue);
    });
  });

  // Pumps a FormBuilder wrapping a single FormBuilderThaiAddress under `addr`.
  Future<void> pumpField(
    WidgetTester tester, {
    required GlobalKey<FormBuilderState> formKey,
    ThaiAddressSelection? initialValue,
    FormFieldValidator<ThaiAddressSelection>? validator,
    ValueChanged<ThaiAddressSelection?>? onChanged,
    bool enabled = true,
    FormBuilderThaiAddressMode mode = FormBuilderThaiAddressMode.cascading,
    AutovalidateMode? autovalidateMode,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FormBuilder(
            key: formKey,
            child: FormBuilderThaiAddress(
              name: 'addr',
              initialValue: initialValue,
              validator: validator,
              onChanged: onChanged,
              enabled: enabled,
              mode: mode,
              autovalidateMode: autovalidateMode,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('FormBuilderThaiAddress', () {
    // 1) initialValue seeds BOTH form state and the inner UI.
    // FAIL-BEFORE: a field that ignores initialValue, or registers under the
    // wrong `name`, makes fields['addr'] null or its value empty.
    testWidgets('initialValue seeds form state and UI', (tester) async {
      final k = GlobalKey<FormBuilderState>();
      await pumpField(tester, formKey: k, initialValue: bangkok);

      final field = k.currentState!.fields['addr'];
      expect(
        field,
        isNotNull,
        reason: 'field must be registered under its name "addr"',
      );
      final value = field!.value as ThaiAddressSelection;
      expect(value.isComplete, isTrue);
      expect(value.province!.code, 10);
      expect(value.subdistrict!.code, 100101);

      // The cascading picker should display the chosen province's Thai name.
      expect(
        find.text('กรุงเทพมหานคร'),
        findsWidgets,
        reason: 'inner picker must reflect the seeded selection',
      );
    });

    // 2) required validator: blocks empty, passes complete.
    // FAIL-BEFORE: a field that never wires `validator` into FormBuilder lets
    // saveAndValidate() return true on an empty/partial selection, and shows
    // no error.
    testWidgets('required validator blocks empty selection', (tester) async {
      final k = GlobalKey<FormBuilderState>();
      await pumpField(
        tester,
        formKey: k,
        validator: ThaiAddressValidators.required(),
      );

      expect(k.currentState!.saveAndValidate(), isFalse);
      await tester.pumpAndSettle();
      expect(find.text('กรุณาเลือกที่อยู่ให้ครบ'), findsOneWidget);
    });

    testWidgets('required validator passes a complete selection', (
      tester,
    ) async {
      final k = GlobalKey<FormBuilderState>();
      await pumpField(
        tester,
        formKey: k,
        initialValue: bangkok,
        validator: ThaiAddressValidators.required(),
      );

      expect(k.currentState!.saveAndValidate(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('กรุณาเลือกที่อยู่ให้ครบ'), findsNothing);
    });

    // 3) patchValue drives the field AND the inner UI (form -> UI sync).
    // FAIL-BEFORE: one-way binding (UI -> form only) — an external patchValue
    // updates fields['addr'].value but the inner controller/picker never
    // re-renders, so the province name does not appear.
    testWidgets('patchValue updates field value and inner UI', (tester) async {
      final k = GlobalKey<FormBuilderState>();
      await pumpField(tester, formKey: k); // start empty

      // Before: no Bangkok province text on screen.
      expect(find.text('กรุงเทพมหานคร'), findsNothing);

      k.currentState!.patchValue({'addr': bangkok});
      await tester.pumpAndSettle();

      final value =
          k.currentState!.fields['addr']!.value as ThaiAddressSelection;
      expect(value.isComplete, isTrue);
      expect(value.province!.code, 10);
      expect(
        find.text('กรุงเทพมหานคร'),
        findsWidgets,
        reason: 'external form update must reach the inner picker',
      );
    });

    // 4) reset restores initialValue.
    // FAIL-BEFORE: a field that drops onReset sync leaves the patched value in
    // place (or clears to empty) instead of returning to initialValue.
    testWidgets('reset restores the initial value', (tester) async {
      final k = GlobalKey<FormBuilderState>();
      await pumpField(tester, formKey: k, initialValue: bangkok);

      // Patch to a DIFFERENT complete selection.
      k.currentState!.patchValue({'addr': chiangMai});
      await tester.pumpAndSettle();
      expect(
        (k.currentState!.fields['addr']!.value as ThaiAddressSelection)
            .province!
            .code,
        50,
      );

      k.currentState!.reset();
      await tester.pumpAndSettle();

      final restored =
          k.currentState!.fields['addr']!.value as ThaiAddressSelection;
      expect(restored, bangkok);
      expect(restored.province!.code, 10);
      // UI back to Bangkok, no longer Chiang Mai.
      expect(find.text('กรุงเทพมหานคร'), findsWidgets);
      expect(find.text('เชียงใหม่'), findsNothing);
    });

    // 5) mode toggles the rendered inner widget.
    // FAIL-BEFORE: `mode` is ignored, so the same widget is rendered regardless.
    testWidgets('cascading mode renders a ThaiAddressPicker', (tester) async {
      final k = GlobalKey<FormBuilderState>();
      await pumpField(
        tester,
        formKey: k,
        mode: FormBuilderThaiAddressMode.cascading,
      );

      expect(find.byType(ThaiAddressPicker), findsAtLeastNWidgets(1));
      expect(find.byType(ThaiAddressAutocompleteField), findsNothing);
    });

    testWidgets('autocomplete mode renders a ThaiAddressAutocompleteField', (
      tester,
    ) async {
      final k = GlobalKey<FormBuilderState>();
      await pumpField(
        tester,
        formKey: k,
        mode: FormBuilderThaiAddressMode.autocomplete,
      );

      expect(find.byType(ThaiAddressAutocompleteField), findsOneWidget);
      expect(find.byType(ThaiAddressPicker), findsNothing);
    });

    // 6) onChanged fires when the value changes via an external patchValue.
    // FAIL-BEFORE: a field that never forwards FormBuilderField's onChanged
    // (or only fires it on internal UI taps) leaves the callback un-invoked.
    testWidgets('onChanged fires on patchValue', (tester) async {
      final k = GlobalKey<FormBuilderState>();
      ThaiAddressSelection? seen;
      var calls = 0;
      await pumpField(
        tester,
        formKey: k,
        onChanged: (v) {
          seen = v;
          calls++;
        },
      );

      k.currentState!.patchValue({'addr': chiangMai});
      await tester.pumpAndSettle();

      expect(calls, greaterThanOrEqualTo(1));
      expect(seen, isNotNull);
      expect(seen!.province!.code, 50);
    });

    // 7) enabled: false disables the inner field.
    // FAIL-BEFORE: a field that ignores `enabled` leaves the inner picker
    // interactive.
    testWidgets('enabled: false disables the inner picker', (tester) async {
      final k = GlobalKey<FormBuilderState>();
      await pumpField(
        tester,
        formKey: k,
        initialValue: bangkok,
        enabled: false,
      );

      final picker = tester.widget<ThaiAddressPicker>(
        find.byType(ThaiAddressPicker).first,
      );
      expect(picker.enabled, isFalse);
    });
  });
}
