import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:thai_provinces_flutter/thai_provinces_flutter.dart';

/// Which inner widget a [FormBuilderThaiAddress] renders.
enum FormBuilderThaiAddressMode {
  /// Three cascading dropdowns (province → district → subdistrict) plus an
  /// optional read-only postcode field, via [ThaiAddressPicker].
  cascading,

  /// A single type-ahead field that resolves free text to a full selection,
  /// via [ThaiAddressAutocompleteField].
  autocomplete,
}

/// A [flutter_form_builder](https://pub.dev/packages/flutter_form_builder)
/// field that picks a Thai province/district/subdistrict address.
///
/// It wraps the dependency-free
/// [thai_provinces_flutter](https://pub.dev/packages/thai_provinces_flutter)
/// widgets ([ThaiAddressPicker] / [ThaiAddressAutocompleteField]) in a public
/// [FormBuilderField], so the selection participates in `FormBuilder` state:
/// `saveAndValidate()`, `patchValue()`, `reset()` and `fields['name'].value`
/// all work as expected. The value type is [ThaiAddressSelection].
///
/// ```dart
/// final formKey = GlobalKey<FormBuilderState>();
///
/// FormBuilder(
///   key: formKey,
///   child: FormBuilderThaiAddress(
///     name: 'address',
///     validator: ThaiAddressValidators.required(),
///   ),
/// );
///
/// // later:
/// if (formKey.currentState!.saveAndValidate()) {
///   final ThaiAddressSelection? value =
///       formKey.currentState!.value['address'] as ThaiAddressSelection?;
/// }
/// ```
///
/// Pick the UI with [mode]: [FormBuilderThaiAddressMode.cascading] (default)
/// renders cascading dropdowns; [FormBuilderThaiAddressMode.autocomplete]
/// renders a single type-ahead field.
class FormBuilderThaiAddress extends StatelessWidget {
  /// Creates a `flutter_form_builder` Thai address field named [name].
  const FormBuilderThaiAddress({
    super.key,
    required this.name,
    this.initialValue,
    this.validator,
    this.onChanged,
    this.enabled = true,
    this.language = ThaiAddressLanguage.thai,
    this.mode = FormBuilderThaiAddressMode.cascading,
    this.decoration,
    this.autovalidateMode,
    this.showPostcode = true,
  });

  /// The field name used to reference this field within the `FormBuilder`
  /// (e.g. `formKey.currentState!.fields[name]`).
  final String name;

  /// The initial selection. Also the value restored by `FormBuilder.reset()`.
  final ThaiAddressSelection? initialValue;

  /// An optional validator. Use [ThaiAddressValidators.required] for a built-in
  /// "select a complete address" rule.
  final FormFieldValidator<ThaiAddressSelection>? validator;

  /// Called whenever the selection changes, with the new value (`null` when the
  /// field is reset to a `null` initial value).
  final ValueChanged<ThaiAddressSelection?>? onChanged;

  /// Whether the field is interactive. When `false`, the inner widget is
  /// disabled.
  final bool enabled;

  /// Language used for the inner widget's labels. Defaults to
  /// [ThaiAddressLanguage.thai].
  final ThaiAddressLanguage language;

  /// Which inner widget to render. Defaults to
  /// [FormBuilderThaiAddressMode.cascading].
  final FormBuilderThaiAddressMode mode;

  /// Base [InputDecoration] forwarded to the inner widget. The current
  /// validation error is surfaced once below the picker (not injected into this
  /// decoration), so callers do not need to wire it themselves.
  final InputDecoration? decoration;

  /// When to auto-validate the field. Forwarded to the underlying
  /// [FormBuilderField].
  final AutovalidateMode? autovalidateMode;

  /// Whether to show the read-only postcode field. Only applies in
  /// [FormBuilderThaiAddressMode.cascading]. Defaults to `true`.
  final bool showPostcode;

  @override
  Widget build(BuildContext context) {
    // A bridge that lets the FormBuilderField's onReset reach the inner body's
    // controller. The body installs its handler here on build; FormBuilderField
    // invokes onReset synchronously inside FormFieldState.reset(), which is the
    // only deterministic hook for a reset (the builder is not reliably rebuilt
    // by a reset when the inner cascading picker is present).
    final resetBridge = _ResetBridge();
    return FormBuilderField<ThaiAddressSelection>(
      name: name,
      initialValue: initialValue,
      validator: validator,
      enabled: enabled,
      autovalidateMode: autovalidateMode,
      onChanged: onChanged,
      onReset: () => resetBridge.handler?.call(),
      builder: (FormFieldState<ThaiAddressSelection> field) {
        return _ThaiAddressFieldBody(
          field: field,
          enabled: enabled,
          language: language,
          mode: mode,
          decoration: decoration,
          showPostcode: showPostcode,
          resetBridge: resetBridge,
        );
      },
    );
  }
}

/// Carries the inner body's reset handler up to the [FormBuilderField.onReset]
/// callback. Recreated on each outer build; the body re-installs its handler on
/// each of its own builds, so the reference stays current.
class _ResetBridge {
  /// The handler the body installs; invoked by `FormBuilderField.onReset`.
  VoidCallback? handler;
}

/// The stateful body rendered inside the [FormBuilderField] builder.
///
/// It owns a [ThaiAddressController] (so it can be disposed) and keeps it in
/// lock-step with the form field value in both directions:
///
///  * UI → form: a controller change calls [FormFieldState.didChange], guarded
///    so it only fires when the values actually differ (no feedback loop).
///  * form → UI: a `patchValue`/`initialValue` change rebuilds the builder, so
///    [build] installs the new value into the controller; a `reset()` is
///    signalled through [FormBuilderField.onReset] (via [_ResetBridge]) and
///    likewise installed. Either way a loop guard ([_syncingFromForm]) stops
///    the inner widget's transient reaction from bouncing back.
class _ThaiAddressFieldBody extends StatefulWidget {
  const _ThaiAddressFieldBody({
    required this.field,
    required this.enabled,
    required this.language,
    required this.mode,
    required this.decoration,
    required this.showPostcode,
    required this.resetBridge,
  });

  final FormFieldState<ThaiAddressSelection> field;
  final bool enabled;
  final ThaiAddressLanguage language;
  final FormBuilderThaiAddressMode mode;
  final InputDecoration? decoration;
  final bool showPostcode;
  final _ResetBridge resetBridge;

  @override
  State<_ThaiAddressFieldBody> createState() => _ThaiAddressFieldBodyState();
}

class _ThaiAddressFieldBodyState extends State<_ThaiAddressFieldBody> {
  late final ThaiAddressController _controller;

  /// Bumped on every form-driven sync. Used as the inner widget's key so an
  /// external form change (reset/patchValue) rebuilds a *fresh* picker subtree
  /// seeded from the (already-updated) controller. Without this, the old
  /// dropdowns transiently fire `onChanged` while their option lists swap —
  /// clearing children and bouncing a stale value back into the form.
  int _syncEpoch = 0;

  /// True while a form-driven value is being installed into the controller and
  /// the inner widget is rebuilding against it. While set, the controller
  /// listener does not propagate changes back to the form, so the rebuild's
  /// transient churn cannot clobber the form value.
  bool _syncingFromForm = false;

  /// The value we are currently installing from the form. While
  /// [_syncingFromForm] is set, any controller drift away from this (the inner
  /// picker's transitional dropdown churn) is corrected rather than propagated.
  ThaiAddressSelection _syncTarget = ThaiAddressSelection.empty;

  @override
  void initState() {
    super.initState();
    _controller = ThaiAddressController(
      initial: widget.field.value ?? ThaiAddressSelection.empty,
    );
    _controller.addListener(_onControllerChanged);
    widget.resetBridge.handler = _onFormReset;
  }

  /// Invoked synchronously by `FormBuilderField.onReset` (inside
  /// `FormFieldState.reset()`, after the field value has been restored to the
  /// initial value). Installs that value into the controller so the inner
  /// widget reflects the reset, with the loop guard active.
  void _onFormReset() {
    _installFromForm(widget.field.value ?? ThaiAddressSelection.empty);
  }

  /// UI → form. Only push when the value actually changed (no feedback loop).
  ///
  /// While installing a form-driven value ([_syncingFromForm]), the inner
  /// cascading picker transiently drives its dropdowns' `onChanged` (clearing
  /// children before the new option lists settle), which would otherwise bounce
  /// a stale value back into the form. During that window we instead re-assert
  /// the sync target, so the controller converges on the intended value rather
  /// than the picker's transient churn.
  void _onControllerChanged() {
    if (_syncingFromForm) {
      if (_controller.value != _syncTarget) {
        _controller.value = _syncTarget;
      }
      return;
    }
    if (_controller.value != widget.field.value) {
      widget.field.didChange(_controller.value);
    }
  }

  /// form → UI. Installs [value] (the current form field value) into the
  /// controller and rebuilds a fresh inner widget so it reflects the change.
  ///
  /// Called from [build] (for `patchValue`/`initialValue`-driven changes, which
  /// do rebuild the builder) and from [_onFormReset] (for `reset()`, which is
  /// signalled through [FormBuilderField.onReset]). Bumps [_syncEpoch] so the
  /// inner picker rebuilds fresh dropdowns instead of churning stale ones, and
  /// raises [_syncingFromForm] for the transitional frames so the inner widget's
  /// transient `onChanged` cannot bounce a stale value back into the form.
  void _installFromForm(ThaiAddressSelection value) {
    if (_controller.value == value && !_syncingFromForm) return;
    _syncingFromForm = true;
    _syncTarget = value;
    _syncEpoch++;
    _controller.value = value;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Make sure the controller settled on the target before re-enabling
      // propagation; correct any residual churn first.
      if (_controller.value != _syncTarget) {
        _controller.value = _syncTarget;
      }
      _syncingFromForm = false;
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  /// The caller's decoration, untouched. The validation error is NOT injected
  /// here: doing so forwards it into every sub-field of the inner picker (three
  /// dropdowns + the postcode field), rendering the message several times. The
  /// error is instead surfaced exactly once below the picker, in [build].
  InputDecoration _baseDecoration() {
    return widget.decoration ?? const InputDecoration();
  }

  @override
  Widget build(BuildContext context) {
    // Keep the reset bridge pointing at this state's handler (the outer build
    // recreates the bridge each frame).
    widget.resetBridge.handler = _onFormReset;
    // Reconcile the controller with any externally-driven form value
    // (patchValue / a new initialValue). reset() is handled via the bridge.
    if (!_syncingFromForm) {
      _installFromForm(widget.field.value ?? ThaiAddressSelection.empty);
    }
    final Widget inner;
    switch (widget.mode) {
      case FormBuilderThaiAddressMode.cascading:
        // Key the picker on the sync epoch so an external form change rebuilds
        // fresh dropdowns seeded from the controller, instead of letting stale
        // dropdowns churn their cascade and bounce a wrong value back. (The
        // autocomplete field, below, has no such churn and must NOT be re-keyed
        // — re-keying it would tear down its options overlay mid-life.)
        inner = ThaiAddressPicker(
          key: ValueKey<int>(_syncEpoch),
          controller: _controller,
          language: widget.language,
          decoration: _baseDecoration(),
          enabled: widget.enabled,
          showPostcode: widget.showPostcode,
        );
      case FormBuilderThaiAddressMode.autocomplete:
        inner = ThaiAddressAutocompleteField(
          controller: _controller,
          language: widget.language,
          decoration: _baseDecoration(),
          enabled: widget.enabled,
        );
    }

    // Surface the validation error exactly once, below the picker — never by
    // injecting errorText into the inner widget's decoration (which would
    // multiply it across the picker's sub-fields).
    final Widget body = widget.field.hasError
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              inner,
              const SizedBox(height: 8),
              Text(
                widget.field.errorText!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ],
          )
        : inner;

    // Wrap the rendered body in its OWN Form. This creates a fresh FormState
    // scope, so the cascading picker's internal DropdownButtonFormFields
    // register to THIS inner Form — not the outer FormBuilder. As a result the
    // outer FormBuilder.reset() does not cascade into the dropdowns and reset
    // them out of order (district before province), which would otherwise trip
    // the controller's province/district guard assertion. Reset is instead
    // driven deterministically through FormBuilderField.onReset (the bridge),
    // which re-seeds the controller and re-keys the picker.
    return Form(child: body);
  }
}
