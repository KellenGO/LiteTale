import 'dart:io';

import 'package:wild/methods.dart';

import 'screen_up_on_scroll_property.dart';

bool _screenKeepOn = false;

Future _setKeepScreenOn(bool keepScreenOn) async {
  if (!(Platform.isAndroid || Platform.isIOS)) {
    return;
  }
  if (_screenKeepOn == keepScreenOn) {
    return;
  }
  _screenKeepOn = keepScreenOn;
  try {
    await setKeepScreenOn(keepScreenOn);
  } catch (_) {
    if (_screenKeepOn == keepScreenOn) _screenKeepOn = !keepScreenOn;
    rethrow;
  }
}

final _readingOwners = <Object>{};
bool _keepScreenUpOnScroll = false;
bool _keepScreenUpOnComics = false;

bool get _shouldKeepScreenOn =>
    _readingOwners.isNotEmpty ||
    (_keepScreenUpOnScroll && currentScreenUpOnScroll) ||
    _keepScreenUpOnComics;

/// A comic reader owns this request only until it exits. Keep novel/scroll
/// requests independent so leaving comics cannot clear another active owner.
Future<void> setKeepScreenUpOnComics(bool enabled) async {
  if (_keepScreenUpOnComics == enabled) return;
  _keepScreenUpOnComics = enabled;
  await _setKeepScreenOn(_shouldKeepScreenOn);
}

// During a mode switch the new view may mount before the old one disposes.
Future<void> setKeepScreenUpOnReading(Object owner, bool enabled) async {
  if (enabled) {
    _readingOwners.add(owner);
  } else {
    _readingOwners.remove(owner);
  }
  await _setKeepScreenOn(_shouldKeepScreenOn);
}

Future setKeepScreenUpOnScroll(bool keepScreenUpOnScroll) async {
  if (_keepScreenUpOnScroll == keepScreenUpOnScroll) {
    return;
  }
  _keepScreenUpOnScroll = keepScreenUpOnScroll;
  await _setKeepScreenOn(_shouldKeepScreenOn);
}
