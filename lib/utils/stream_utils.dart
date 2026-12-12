import 'dart:async';

/// Listens to several streams and emits [combine]'s result whenever any of
/// them emits. Cancelling the returned stream cancels all sources.
Stream<R> mergeStreams<T, R>(
  List<Stream<T>> sources,
  R Function(int index, T value) combine,
) {
  final subscriptions = <StreamSubscription<T>>[];
  late final StreamController<R> controller;
  controller = StreamController<R>(
    onListen: () {
      for (var i = 0; i < sources.length; i++) {
        subscriptions.add(sources[i].listen(
          (value) => controller.add(combine(i, value)),
          onError: controller.addError,
        ));
      }
    },
    onCancel: () async {
      for (final sub in subscriptions) {
        await sub.cancel();
      }
    },
  );
  return controller.stream;
}
