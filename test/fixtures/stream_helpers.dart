/// Lascia passare gli eventi in coda: i flussi broadcast li consegnano un
/// momento dopo che sono stati emessi.
Future<void> settle() => Future<void>.delayed(Duration.zero);

/// Raccoglie in una lista ciò che arriva su [stream] da questo momento.
List<T> collect<T>(Stream<T> stream) {
  final items = <T>[];
  stream.listen(items.add);
  return items;
}
