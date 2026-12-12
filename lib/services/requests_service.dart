import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import '../models/like_request.dart';
import '../utils/stream_utils.dart';
import 'like_service.dart';
import 'matches_service.dart';
import 'safety_service.dart';

/// Pending like requests for the current user.
///
/// A request is an incoming like or super like from someone the user has not
/// yet swiped on, matched with, or blocked. Accepting = liking back (which
/// creates the match); dismissing = a pass. Either way the request is gone.
class RequestsService {
  /// People already answered (liked, passed, matched or blocked), per
  /// signed-in user. Shared by every instance, so the nav badge and the
  /// Likes list agree.
  static final Map<String, Set<String>> _handledByUser = {};

  static Set<String> get _handledUserIds => _handledByUser.putIfAbsent(
      FirebaseAuth.instance.currentUser?.uid ?? '', () => <String>{});

  Stream<List<LikeRequest>> watchPendingRequests() {
    late final StreamController<List<LikeRequest>> controller;
    StreamSubscription<List<Map<String, dynamic>>>? subscription;
    StreamSubscription<String>? answeredSub;
    List<Map<String, dynamic>> latest = [];
    bool exclusionsLoaded = false;

    void emit() {
      if (!exclusionsLoaded) return;
      final requests = <LikeRequest>[];
      final seen = <String>{};
      for (final data in latest) {
        final fromUserId = data['fromUserId'];
        if (fromUserId is! String || _handledUserIds.contains(fromUserId)) {
          continue;
        }
        // Someone may have both liked and super liked; show one request.
        if (!seen.add(fromUserId)) continue;
        requests.add(LikeRequest.fromFirestore(data, data['id']));
      }
      controller.add(requests);
    }

    controller = StreamController<List<LikeRequest>>(
      onListen: () async {
        // Someone liked, passed or blocked anywhere in the app leaves the
        // list straight away.
        answeredSub = mergeStreams<String, String>(
          [LikeService.swipedUserIds, SafetyService.blockedUserIds],
          (_, userId) => userId,
        ).listen((userId) {
          if (_handledUserIds.add(userId)) emit();
        });
        subscription = LikeService.getLikesReceived().listen(
          (likes) {
            latest = likes;
            emit();
          },
          onError: controller.addError,
        );
        try {
          final exclusions = await Future.wait([
            LikeService.getSwipedUserIds(),
            MatchesService.getMatchedUserIds(),
            SafetyService.getBlockedUserIds(),
          ]);
          for (final ids in exclusions) {
            _handledUserIds.addAll(ids);
          }
          exclusionsLoaded = true;
          emit();
        } catch (e) {
          controller.addError(e);
        }
      },
      onCancel: () async {
        await answeredSub?.cancel();
        await subscription?.cancel();
      },
    );
    return controller.stream;
  }

  /// Like back. Returns true when the like was saved (the match and the
  /// match animation follow automatically).
  Future<bool> accept(LikeRequest request) async {
    final success = await LikeService.sendLike(request.fromUserId);
    if (success) _handledUserIds.add(request.fromUserId);
    return success;
  }

  Future<bool> dismiss(LikeRequest request) async {
    final success = await LikeService.sendDislike(request.fromUserId);
    if (success) _handledUserIds.add(request.fromUserId);
    return success;
  }
}
