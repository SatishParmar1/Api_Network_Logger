import 'package:flutter/foundation.dart';

/// Decides whether the debug overlay is shown.
///
/// `showOverlay` in the config never applies to release builds. Only an explicit
/// `enableOverlay: true` on the widget ([forced]) can show it there.
bool shouldShowOverlay({
  required bool? forced,
  required bool showOverlay,
  bool isReleaseBuild = kReleaseMode,
}) {
  return forced ?? (showOverlay && !isReleaseBuild);
}
