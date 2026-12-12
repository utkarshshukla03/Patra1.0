import 'package:cloud_firestore/cloud_firestore.dart';

import 'api_logger.dart';

/// Logged versions of the Firestore calls the app makes. Each one does
/// exactly what the plain Firestore method does and also prints the path,
/// the data sent and the data returned via [ApiLogger].
///
/// Use `ref.loggedGet()` instead of `ref.get()`, `ref.loggedSnapshots()`
/// instead of `ref.snapshots()`, and so on.

const _service = 'Firestore';

extension LoggedDocumentReference<T> on DocumentReference<T> {
  Future<DocumentSnapshot<T>> loggedGet([GetOptions? options]) =>
      ApiLogger.track(_service, 'get $path', () => get(options),
          describeResult: describeDoc);

  Future<void> loggedSet(T data, [SetOptions? options]) =>
      ApiLogger.track(_service, 'set $path', () => set(data, options),
          request: {
            if (options != null) 'merge': true,
            'data': clean(data),
          });

  Future<void> loggedUpdate(Map<Object, Object?> data) =>
      ApiLogger.track(_service, 'update $path', () => update(data),
          request: clean(data));

  Future<void> loggedDelete() =>
      ApiLogger.track(_service, 'delete $path', delete);

  Stream<DocumentSnapshot<T>> loggedSnapshots() =>
      ApiLogger.trackStream(_service, 'listen $path', snapshots(),
          describeEvent: describeDoc);
}

extension LoggedQuery<T> on Query<T> {
  Future<QuerySnapshot<T>> loggedGet([GetOptions? options]) => ApiLogger.track(
      _service, 'query ${describeQuery(this)}', () => get(options),
      describeResult: describeQuerySnapshot);

  Stream<QuerySnapshot<T>> loggedSnapshots() => ApiLogger.trackStream(
      _service, 'listen ${describeQuery(this)}', snapshots(),
      describeEvent: describeQuerySnapshot);
}

extension LoggedCollectionReference<T> on CollectionReference<T> {
  Future<DocumentReference<T>> loggedAdd(T data) =>
      ApiLogger.track(_service, 'add $path', () => add(data),
          request: clean(data), describeResult: (ref) => {'id': ref.id});
}

extension LoggedWriteBatch on WriteBatch {
  /// [label] says what the batch does, e.g. `sendMessage`.
  Future<void> loggedCommit(String label) =>
      ApiLogger.track(_service, 'batch $label', commit);
}

extension LoggedFirestore on FirebaseFirestore {
  /// [label] says what the transaction does, e.g. `likeUser`.
  Future<R> loggedTransaction<R>(
    String label,
    TransactionHandler<R> handler,
  ) =>
      ApiLogger.track(
          _service, 'transaction $label', () => runTransaction<R>(handler),
          describeResult: (r) => clean(r));
}

/// A readable summary of a single-document read.
Object? describeDoc(DocumentSnapshot<Object?> snap) => {
      'path': snap.reference.path,
      'exists': snap.exists,
      if (snap.metadata.isFromCache) 'fromCache': true,
      if (snap.exists) 'data': clean(snap.data()),
    };

/// A readable summary of a query result: the count plus each document.
/// For realtime updates only the documents that changed are listed.
Object? describeQuerySnapshot(QuerySnapshot<Object?> snap) {
  final changes = snap.docChanges;
  final onlyChanges = changes.length < snap.docs.length;
  return {
    'count': snap.size,
    if (snap.metadata.isFromCache) 'fromCache': true,
    if (onlyChanges)
      'changes': [
        for (final c in changes)
          {
            'type': c.type.name,
            'path': c.doc.reference.path,
            if (c.type != DocumentChangeType.removed)
              'data': clean(c.doc.data()),
          }
      ]
    else
      'docs': [
        for (final d in snap.docs)
          {'path': d.reference.path, 'data': clean(d.data())}
      ],
  };
}

/// The query's filters, ordering and limit (Firestore doesn't expose the
/// collection name of a filtered query; the result shows each doc's path).
String describeQuery(Query<Object?> query) {
  if (query is CollectionReference) return query.path;
  final p = query.parameters;
  final parts = <String>[
    for (final w in (p['where'] as List? ?? const [])) clean(w).toString(),
    if (p['filters'] != null) 'filters: ${clean(p['filters'])}',
    for (final o in (p['orderBy'] as List? ?? const [])) 'orderBy ${clean(o)}',
    if (p['limit'] != null) 'limit ${p['limit']}',
  ];
  return parts.isEmpty ? '(collection query)' : parts.join(', ');
}

/// Turns Firestore types (Timestamp, DocumentReference, FieldPath, ...) into
/// plain values that print well.
Object? clean(Object? value) {
  if (value == null || value is num || value is bool || value is String) {
    return value;
  }
  if (value is Timestamp) return value.toDate().toIso8601String();
  if (value is DateTime) return value.toIso8601String();
  if (value is DocumentReference) return 'ref:${value.path}';
  if (value is GeoPoint) return 'geo(${value.latitude}, ${value.longitude})';
  if (value is FieldPath) return value.components.join('.');
  if (value is Map) {
    return {for (final e in value.entries) '${clean(e.key)}': clean(e.value)};
  }
  if (value is Iterable) return [for (final v in value) clean(v)];
  return value.toString();
}
