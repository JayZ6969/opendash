import 'package:opendash/services/prefs_service.dart';
import 'package:opendash/state/terms.dart';

/// Seeded into the settings store of a test that pumps the dashboard, so
/// the terms prompt (`test/terms_test.dart`) does not cover what it taps.
const acceptedTerms = <String, Object>{PrefsKeys.termsAccepted: kTermsVersion};
