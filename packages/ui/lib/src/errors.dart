import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Catches errors no screen handled, so a release build shows a calm message
/// instead of a red or grey box. Error details stay in the debug console;
/// nothing is sent anywhere (it could contain patient data).
void installErrorHandlers({void Function(Object error, StackTrace? stack)? onError}) {
  final report = onError ?? (e, s) => debugPrint('Unhandled error: $e\n$s');
  FlutterError.onError = (details) {
    if (kDebugMode) {
      FlutterError.presentError(details);
    } else {
      report(details.exception, details.stack);
    }
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    report(error, stack);
    return true;
  };
  if (!kDebugMode) ErrorWidget.builder = (_) => const FriendlyErrorBox();
}

/// Replaces a widget that failed to build.
class FriendlyErrorBox extends StatelessWidget {
  const FriendlyErrorBox({super.key});

  @override
  Widget build(BuildContext context) => const Directionality(
        textDirection: TextDirection.ltr,
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Something went wrong showing this part of the page. Go back and try again.',
            style: TextStyle(color: Color(0xFF5F6368), fontSize: 14),
          ),
        ),
      );
}
