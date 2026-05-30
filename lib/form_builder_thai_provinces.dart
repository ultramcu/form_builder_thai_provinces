/// A [flutter_form_builder](https://pub.dev/packages/flutter_form_builder)
/// field for picking a Thai province/district/subdistrict address.
///
/// This package is a thin adapter: it carries the `flutter_form_builder`
/// dependency so the core
/// [thai_provinces_flutter](https://pub.dev/packages/thai_provinces_flutter)
/// package stays dependency-free. [FormBuilderThaiAddress] wraps the core
/// [ThaiAddressPicker] / [ThaiAddressAutocompleteField] widgets in a
/// [FormBuilderField], with two-way value synchronisation.
///
/// ```dart
/// import 'package:form_builder_thai_provinces/form_builder_thai_provinces.dart';
///
/// FormBuilder(
///   key: formKey,
///   child: FormBuilderThaiAddress(
///     name: 'address',
///     validator: ThaiAddressValidators.required(),
///   ),
/// );
/// ```
///
/// The core widgets, [ThaiAddressSelection], [ThaiAddressController],
/// [ThaiAddressLanguage] and [ThaiAddressValidators] are all re-exported here,
/// so a single import is enough.
library;

// Re-export the core library so consumers get ThaiAddressSelection,
// ThaiAddressController, ThaiAddressLanguage, ThaiAddressPicker,
// ThaiAddressAutocompleteField, ThaiAddressValidators (and the underlying
// Province/District/Subdistrict models) without a second import.
export 'package:thai_provinces_flutter/thai_provinces_flutter.dart';

export 'src/form_builder_thai_address.dart'
    show FormBuilderThaiAddress, FormBuilderThaiAddressMode;
