import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as auth;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../config/profile_options.dart';
import '../models/story.dart';
import '../models/user.dart' as user_model;
import '../resources/auth_method.dart';
import '../services/cloudinary_service.dart';
import '../services/discover_feed_service.dart';
import '../services/story_service.dart';
import '../theme/theme.dart';
import '../utils/profile_completeness.dart';
import '../utils/text_utils.dart';
import '../widgets/boost_card.dart';
import '../widgets/patra_nav_bar.dart';
import '../widgets/photo_picker.dart';
import '../widgets/profile_photo_grid.dart';
import '../widgets/story_viewer.dart';
import '../widgets/ui/ui.dart';
import 'profile_modal.dart';
import 'services/share.dart';
import 'settings_page.dart';
import 'story_camera_page.dart';

/// The signed-in user's own profile: what others see, how complete it is,
/// and an editor for photos and details.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  static const int _maxBioLength = 500;

  user_model.User? _user;
  String? _loadError;

  bool _isEditing = false;
  bool _saving = false;

  // Edit fields. Photos are saved URLs (String) or new picks (XFile).
  List<Object> _photos = [];
  final _bio = TextEditingController();
  final _location = TextEditingController();
  List<String> _interests = [];
  List<String> _lookingFor = [];
  String? _gender;

  List<Story> _stories = [];
  StreamSubscription<List<Story>>? _storiesSubscription;

  final _scrollController = ScrollController();
  final Map<ProfileField, GlobalKey> _sectionKeys = {
    for (final field in ProfileField.values) field: GlobalKey(),
  };

  @override
  void initState() {
    super.initState();
    _loadUser();
    _listenToStories();
  }

  @override
  void dispose() {
    _storiesSubscription?.cancel();
    _bio.dispose();
    _location.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- data

  Future<void> _loadUser() async {
    try {
      final profile = await AuthMethods().getUserProfile();
      if (!mounted) return;
      if (profile == null) {
        setState(() => _loadError = 'We couldn\'t load your profile.');
        return;
      }
      setState(() {
        _loadError = null;
        _user = user_model.User.fromMap({
          ...profile,
          // Email lives in the private profile; use the signed-in account.
          'email': auth.FirebaseAuth.instance.currentUser?.email ?? '',
        });
        _resetEditFields();
      });
    } catch (e) {
      debugPrint('Error loading profile: $e');
      if (mounted) {
        setState(() => _loadError = 'We couldn\'t load your profile.');
      }
    }
  }

  void _listenToStories() {
    final uid = auth.FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    _storiesSubscription = StoryService.getStoriesByUser(uid).listen(
      (stories) {
        if (mounted) setState(() => _stories = stories);
      },
      onError: (Object e) => debugPrint('Error loading stories: $e'),
    );
  }

  /// Copies the saved profile into the edit fields (also used by discard).
  void _resetEditFields() {
    final user = _user;
    if (user == null) return;
    _bio.text = user.bio ?? '';
    _location.text = user.location ?? '';
    _interests = List.of(user.interests ?? const []);
    _lookingFor = List.of(user.orientation ?? const []);
    _gender = user.gender;
    _photos = (user.photoUrls ?? const <String>[])
        .where((url) => url.isNotEmpty)
        .take(ProfilePhotoGrid.maxPhotos)
        .cast<Object>()
        .toList();
  }

  bool get _hasChanges {
    final user = _user;
    if (user == null) return false;
    bool sameList(List<Object> a, List<Object>? b) {
      final other = b ?? const [];
      if (a.length != other.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (a[i] != other[i]) return false;
      }
      return true;
    }

    return _bio.text.trim() != (user.bio ?? '').trim() ||
        _location.text.trim() != (user.location ?? '').trim() ||
        _gender != user.gender ||
        !sameList(_photos, user.photoUrls) ||
        !sameList(_interests, user.interests) ||
        !sameList(_lookingFor, user.orientation);
  }

  ProfileCompleteness get _completeness {
    final user = _user!;
    return ProfileCompleteness.of(
      photoCount:
          (user.photoUrls ?? const []).where((u) => u.isNotEmpty).length,
      bio: user.bio,
      interests: user.interests,
      lookingFor: user.orientation,
      location: user.location,
      gender: user.gender,
    );
  }

  // ------------------------------------------------------------- editing

  void _startEditing({ProfileField? focus}) {
    setState(() {
      _resetEditFields();
      _isEditing = true;
    });
    if (focus == null) {
      if (_scrollController.hasClients) _scrollController.jumpTo(0);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _sectionKeys[focus]?.currentContext;
      if (target == null || !target.mounted) return;
      Scrollable.ensureVisible(
        target,
        duration: AppDurations.normal,
        alignment: 0.05,
      );
    });
  }

  Future<void> _discardChanges() async {
    if (_hasChanges) {
      final discard = await showAppConfirmDialog(
        context,
        title: 'Discard changes?',
        message: 'Your edits haven\'t been saved.',
        confirmLabel: 'Discard',
        cancelLabel: 'Keep editing',
        destructive: true,
      );
      if (!discard || !mounted) return;
    }
    setState(() {
      _resetEditFields();
      _isEditing = false;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);

    String? error;
    try {
      final photoUrls = await _uploadPhotos();
      final result = await AuthMethods().updateUserProfile(
        bio: _bio.text.trim(),
        location: _location.text.trim(),
        gender: _gender,
        interests: _interests,
        orientation: _lookingFor,
        photoUrls: photoUrls,
      );
      if (result != 'Success') error = result;
    } on _PhotoUploadException {
      error = 'Some photos didn\'t upload. Check your connection and try '
          'again.';
    } catch (e) {
      debugPrint('Failed to save profile: $e');
      error = 'Couldn\'t save your profile. Try again.';
    }
    if (!mounted) return;

    if (error != null) {
      setState(() => _saving = false);
      AppSnackbar.error(context, error);
      return;
    }

    await _loadUser();
    if (!mounted) return;
    setState(() {
      _saving = false;
      _isEditing = false;
    });
    AppSnackbar.success(context, 'Profile saved');
  }

  /// Uploads new photos and keeps saved URLs, in the order shown.
  Future<List<String>> _uploadPhotos() async {
    final uid = auth.FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) throw const _PhotoUploadException();
    final cloudinary = CloudinaryService();
    final urls = await Future.wait(_photos.map((photo) async {
      if (photo is String) return photo;
      return cloudinary.uploadImageFromXFile(
        photo as XFile,
        folder: CloudinaryService.profileFolder(uid),
      );
    }));
    if (urls.any((url) => url == null || url.isEmpty)) {
      throw const _PhotoUploadException();
    }
    return urls.cast<String>();
  }

  Future<void> _addPhoto() async {
    if (_photos.length >= ProfilePhotoGrid.maxPhotos) return;
    final picked = await pickProfilePhoto(context);
    if (picked == null || !mounted) return;
    setState(() => _photos = [..._photos, picked]);
  }

  Future<void> _showPhotoOptions(int index) async {
    final action = await showPhotoActions(context, isMain: index == 0);
    if (!mounted) return;
    switch (action) {
      case PhotoAction.makeMain:
        _movePhoto(index, 0);
      case PhotoAction.replace:
        final picked = await pickProfilePhoto(context);
        if (picked == null || !mounted || index >= _photos.length) return;
        setState(() => _photos = [..._photos]..[index] = picked);
      case PhotoAction.remove:
        _removePhoto(index);
      case null:
        break;
    }
  }

  void _movePhoto(int from, int to) {
    if (from == to) return;
    setState(() {
      final photos = [..._photos];
      final photo = photos.removeAt(from);
      photos.insert(to, photo);
      _photos = photos;
    });
  }

  void _removePhoto(int index) {
    setState(() => _photos = [..._photos]..removeAt(index));
  }

  void _toggleInterest(String interest) {
    final next = ProfileOptions.toggleInterest(_interests, interest);
    if (next == null) {
      AppSnackbar.show(context,
          'You can pick up to ${ProfileOptions.maxInterests} interests.');
      return;
    }
    setState(() => _interests = next);
  }

  // ---------------------------------------------------------- navigation

  Future<void> _openSettings() async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const SettingsPage()),
    );
    if (result == settingsResultEditProfile && mounted) _startEditing();
  }

  void _openPreview() {
    final user = _user;
    if (user == null) return;
    ProfileModal.show(context, user: user, isPreview: true);
  }

  void _openShare() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ShareProfile()),
    );
  }

  void _openStoryCamera() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const StoryCameraPage()),
    );
  }

  void _openStory() {
    if (_stories.isEmpty) return;
    final uid = auth.FirebaseAuth.instance.currentUser?.uid;
    // The stream is newest first; watch them in the order they were posted.
    final stories = [
      for (final story in _stories.reversed)
        DiscoverFeedService.toUserStory(story),
    ];
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => StoryViewer(stories: stories, viewerId: uid),
      ),
    );
  }

  Future<void> _showAvatarOptions() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_stories.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.play_circle_outline_rounded),
                title: const Text('View your story'),
                onTap: () => Navigator.pop(context, 'view'),
              ),
            ListTile(
              leading: const Icon(Icons.add_circle_outline_rounded),
              title: const Text('Add to your story'),
              onTap: () => Navigator.pop(context, 'add'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Edit your photos'),
              onTap: () => Navigator.pop(context, 'photos'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'view':
        _openStory();
      case 'add':
        _openStoryCamera();
      case 'photos':
        _startEditing(focus: ProfileField.photos);
    }
  }

  // --------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final user = _user;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        automaticallyImplyLeading: false,
        leading: _isEditing
            ? IconButton(
                tooltip: 'Discard changes',
                icon: const Icon(Icons.close_rounded),
                onPressed: _saving ? null : _discardChanges,
              )
            : null,
        title: Semantics(
          header: true,
          child: Text(
            _isEditing ? 'Edit profile' : 'Profile',
            style: _isEditing ? null : context.text.displaySmall,
          ),
        ),
        actions: [
          if (_isEditing)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: AppButton(
                label: 'Save',
                size: AppButtonSize.small,
                isLoading: _saving,
                onPressed: _save,
              ),
            )
          else if (user != null)
            IconButton(
              tooltip: 'Settings',
              icon: const Icon(Icons.settings_outlined),
              onPressed: _openSettings,
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    final user = _user;
    if (user == null) {
      if (_loadError != null) {
        return AppErrorState(
          message: _loadError!,
          onRetry: () {
            setState(() => _loadError = null);
            _loadUser();
          },
        );
      }
      return const _ProfileSkeleton();
    }

    final bottom = PatraNavBar.clearance(context) + AppSpacing.lg;
    return SingleChildScrollView(
      controller: _scrollController,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.sm,
        AppSpacing.screen,
        bottom,
      ),
      child: _isEditing ? _buildEditor() : _buildView(user),
    );
  }

  // ------------------------------------------------------------ view mode

  Widget _buildView(user_model.User user) {
    final completeness = _completeness;
    final photos = (user.photoUrls ?? const <String>[])
        .where((u) => u.isNotEmpty)
        .toList();
    final age = user.ageLabel;
    final gender = user.gender;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ProfileHeader(
          name: TextUtils.formatUsername(user.username),
          age: age,
          location: user.location,
          photoUrl: photos.isEmpty ? '' : photos.first,
          hasStory: _stories.isNotEmpty,
          onAvatarTap: _showAvatarOptions,
          onAddStory: _openStoryCamera,
        ),
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: 'Edit profile',
          icon: Icons.edit_outlined,
          expand: true,
          onPressed: () => _startEditing(),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: AppButton.secondary(
                label: 'Preview',
                icon: Icons.visibility_outlined,
                onPressed: _openPreview,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: AppButton.secondary(
                label: 'Share',
                icon: Icons.ios_share_rounded,
                onPressed: _openShare,
              ),
            ),
          ],
        ),
        if (!completeness.isComplete) ...[
          const SizedBox(height: AppSpacing.lg),
          ProfileCompletenessCard(
            completeness: completeness,
            onNudge: (field) => _startEditing(focus: field),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        const BoostCard(),
        _ViewSection(
          title: 'Photos',
          actionLabel: photos.isEmpty ? null : 'Edit',
          onAction: () => _startEditing(focus: ProfileField.photos),
          child: photos.isEmpty
              ? _AddPrompt(
                  text: 'Add photos so people can see who they\'re '
                      'talking to.',
                  label: 'Add photos',
                  onPressed: () => _startEditing(focus: ProfileField.photos),
                )
              : _PhotoStrip(photos: photos, onTap: _openPreview),
        ),
        _ViewSection(
          title: 'About me',
          actionLabel: (user.bio ?? '').trim().isEmpty ? null : 'Edit',
          onAction: () => _startEditing(focus: ProfileField.bio),
          child: (user.bio ?? '').trim().isEmpty
              ? _AddPrompt(
                  text: 'A line or two about you gives people something to '
                      'say first.',
                  label: 'Write a bio',
                  onPressed: () => _startEditing(focus: ProfileField.bio),
                )
              : Text(user.bio!.trim(), style: context.text.bodyLarge),
        ),
        _ViewSection(
          title: 'Looking for',
          actionLabel: (user.orientation ?? const []).isEmpty ? null : 'Edit',
          onAction: () => _startEditing(focus: ProfileField.lookingFor),
          child: (user.orientation ?? const []).isEmpty
              ? _AddPrompt(
                  text: 'Let people know what you\'re here for.',
                  label: 'Add',
                  onPressed: () =>
                      _startEditing(focus: ProfileField.lookingFor),
                )
              : _TagWrap(labels: user.orientation!),
        ),
        _ViewSection(
          title: 'Interests',
          actionLabel: (user.interests ?? const []).isEmpty ? null : 'Edit',
          onAction: () => _startEditing(focus: ProfileField.interests),
          child: (user.interests ?? const []).isEmpty
              ? _AddPrompt(
                  text: 'Shared interests are the easiest way to start a '
                      'chat.',
                  label: 'Pick interests',
                  onPressed: () => _startEditing(focus: ProfileField.interests),
                )
              : _TagWrap(labels: user.interests!),
        ),
        _ViewSection(
          title: 'Basics',
          actionLabel: 'Edit',
          onAction: () => _startEditing(focus: ProfileField.location),
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              if (age.isNotEmpty) AppTag(label: age, icon: Icons.cake_outlined),
              if ((gender ?? '').isNotEmpty)
                AppTag(label: gender!, icon: Icons.person_outline_rounded),
              if ((user.location ?? '').trim().isNotEmpty)
                AppTag(
                  label: user.location!.trim(),
                  icon: Icons.location_on_outlined,
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------ edit mode

  Widget _buildEditor() {
    final interestOptions =
        ProfileOptions.valuesWithSelected(ProfileOptions.interests, _interests);
    final lookingForOptions = ProfileOptions.valuesWithSelected(
        ProfileOptions.lookingFor, _lookingFor);
    final genderOptions = ProfileOptions.valuesWithSelected(
        ProfileOptions.genders, [if (_gender != null) _gender!]);
    final enabled = !_saving;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _EditSection(
          key: _sectionKeys[ProfileField.photos],
          title: 'Photos',
          subtitle: '${_photos.length}/${ProfilePhotoGrid.maxPhotos}. '
              'The first is your main photo. Hold and drag to reorder.',
          child: ProfilePhotoGrid(
            photos: _photos,
            enabled: enabled,
            onAdd: _addPhoto,
            onTapPhoto: _showPhotoOptions,
            onRemove: _removePhoto,
            onMove: _movePhoto,
          ),
        ),
        _EditSection(
          key: _sectionKeys[ProfileField.bio],
          title: 'About me',
          child: AppTextField(
            controller: _bio,
            hint: 'What would you want someone to know before saying hi?',
            enabled: enabled,
            minLines: 3,
            maxLines: 6,
            maxLength: _maxBioLength,
            showCounter: true,
            textCapitalization: TextCapitalization.sentences,
            keyboardType: TextInputType.multiline,
            onChanged: (_) => setState(() {}),
          ),
        ),
        _EditSection(
          key: _sectionKeys[ProfileField.interests],
          title: 'Interests',
          subtitle: '${_interests.length}/${ProfileOptions.maxInterests} '
              'picked',
          child: _ChipWrap(children: [
            for (final interest in interestOptions)
              AppSelectableChip(
                label: interest,
                selected: _interests.contains(interest),
                onSelected: enabled ? (_) => _toggleInterest(interest) : null,
              ),
          ]),
        ),
        _EditSection(
          key: _sectionKeys[ProfileField.lookingFor],
          title: 'Looking for',
          child: _ChipWrap(children: [
            for (final option in lookingForOptions)
              AppSelectableChip(
                label: option,
                selected: _lookingFor.contains(option),
                onSelected: enabled
                    ? (_) => setState(() => _lookingFor =
                        ProfileOptions.toggleLookingFor(_lookingFor, option))
                    : null,
              ),
          ]),
        ),
        _EditSection(
          key: _sectionKeys[ProfileField.location],
          title: 'Location',
          child: AppTextField(
            controller: _location,
            hint: 'e.g. Noida',
            prefixIcon: Icons.location_on_outlined,
            enabled: enabled,
            maxLength: 60,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() {}),
          ),
        ),
        _EditSection(
          key: _sectionKeys[ProfileField.gender],
          title: 'Gender',
          child: _ChipWrap(children: [
            for (final option in genderOptions)
              AppSelectableChip(
                label: option,
                selected: _gender == option,
                onSelected: enabled
                    ? (_) => setState(
                        () => _gender = _gender == option ? null : option)
                    : null,
              ),
          ]),
        ),
        _EditSection(
          title: 'Age',
          subtitle: 'Your age comes from your date of birth and can\'t be '
              'changed here.',
          child: AppTag(
            label: _user!.ageLabel.isEmpty ? 'Not set' : _user!.ageLabel,
            icon: Icons.cake_outlined,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        AppButton(
          label: 'Save changes',
          expand: true,
          isLoading: _saving,
          onPressed: _save,
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton.text(
          label: 'Discard changes',
          expand: true,
          onPressed: _saving ? null : _discardChanges,
        ),
      ],
    );
  }
}

class _PhotoUploadException implements Exception {
  const _PhotoUploadException();
}

// ------------------------------------------------------------------ parts

class _ProfileHeader extends StatelessWidget {
  final String name;
  final String age;
  final String? location;
  final String photoUrl;
  final bool hasStory;
  final VoidCallback onAvatarTap;
  final VoidCallback onAddStory;

  const _ProfileHeader({
    required this.name,
    required this.age,
    required this.location,
    required this.photoUrl,
    required this.hasStory,
    required this.onAvatarTap,
    required this.onAddStory,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const avatarSize = 112.0;
    final place = (location ?? '').trim();

    return Column(
      children: [
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          width: avatarSize + 8,
          height: avatarSize + 8,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Semantics(
                button: true,
                label: hasStory
                    ? 'Your photo. You have a story. Opens photo and story '
                        'options'
                    : 'Your photo. Opens photo and story options',
                child: GestureDetector(
                  onTap: onAvatarTap,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: hasStory
                          ? const LinearGradient(
                              colors: [AppColors.brandBright, AppColors.boost],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : null,
                      border: hasStory
                          ? null
                          : Border.all(color: colors.outlineVariant, width: 2),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.surface,
                      ),
                      child: ClipOval(
                        child: ExcludeSemantics(
                          child: AppNetworkPhoto(url: photoUrl),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: -8,
                bottom: -8,
                child: Tooltip(
                  message: 'Add to your story',
                  child: Semantics(
                    button: true,
                    label: 'Add to your story',
                    excludeSemantics: true,
                    child: InkResponse(
                      onTap: onAddStory,
                      radius: AppSizes.minTapTarget / 2,
                      child: SizedBox.square(
                        dimension: AppSizes.minTapTarget,
                        child: Center(
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: colors.primary,
                              shape: BoxShape.circle,
                              border:
                                  Border.all(color: colors.surface, width: 3),
                            ),
                            child: Icon(Icons.add_rounded,
                                size: 18, color: colors.onPrimary),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                age.isEmpty ? name : '$name, $age',
                style: context.text.headlineSmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            // Every account is a verified college email.
            const VerifiedMark(size: 20),
          ],
        ),
        if (place.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.location_on_outlined,
                  size: 16, color: context.patra.textSecondary),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  place,
                  style: context.text.bodyMedium
                      ?.copyWith(color: context.patra.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// "Profile 57% complete" with the next things to add.
class ProfileCompletenessCard extends StatelessWidget {
  final ProfileCompleteness completeness;
  final ValueChanged<ProfileField> onNudge;

  /// How many suggestions to show at once.
  final int maxNudges;

  const ProfileCompletenessCard({
    super.key,
    required this.completeness,
    required this.onNudge,
    this.maxNudges = 3,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final percent = completeness.percent;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: AppRadius.lgAll,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Your profile is $percent% complete',
                  style: context.text.titleMedium
                      ?.copyWith(color: colors.onPrimaryContainer),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Complete profiles get more likes.',
            style: context.text.bodyMedium
                ?.copyWith(color: colors.onPrimaryContainer),
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: AppRadius.pillAll,
            child: LinearProgressIndicator(
              value: percent / 100,
              minHeight: 8,
              backgroundColor: colors.surface,
              semanticsLabel: 'Profile completeness',
              semanticsValue: '$percent%',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final nudge in completeness.missing.take(maxNudges))
                ActionChip(
                  avatar: const Icon(Icons.add_rounded, size: 18),
                  label: Text(nudge.label),
                  onPressed: () => onNudge(nudge.field),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ViewSection extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget child;

  const _ViewSection({
    required this.title,
    required this.child,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(
          title: title,
          actionLabel: actionLabel,
          onAction: actionLabel == null ? null : onAction,
          padding: const EdgeInsets.only(
            top: AppSpacing.xl,
            bottom: AppSpacing.sm,
          ),
        ),
        child,
      ],
    );
  }
}

class _EditSection extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;

  const _EditSection({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: context.text.titleMedium),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              subtitle!,
              style: context.text.bodySmall
                  ?.copyWith(color: context.patra.textSecondary),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          child,
        ],
      ),
    );
  }
}

/// An empty section on the view page: why it matters, and a way to fill it.
class _AddPrompt extends StatelessWidget {
  final String text;
  final String label;
  final VoidCallback onPressed;

  const _AddPrompt({
    required this.text,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg, AppSpacing.md, AppSpacing.sm, AppSpacing.md),
      decoration: BoxDecoration(
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: context.text.bodyMedium
                  ?.copyWith(color: context.patra.textSecondary),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          AppButton(
            label: label,
            variant: AppButtonVariant.tonal,
            size: AppButtonSize.small,
            onPressed: onPressed,
          ),
        ],
      ),
    );
  }
}

class _PhotoStrip extends StatelessWidget {
  final List<String> photos;
  final VoidCallback onTap;

  const _PhotoStrip({required this.photos, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${photos.length} photo${photos.length == 1 ? '' : 's'}. '
          'Opens a preview of your profile',
      excludeSemantics: true,
      child: SizedBox(
        height: 160,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: photos.length,
          separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
          itemBuilder: (context, index) => GestureDetector(
            onTap: onTap,
            child: ClipRRect(
              borderRadius: AppRadius.mdAll,
              child: SizedBox(
                width: 120,
                child: AppNetworkPhoto(url: photos[index]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TagWrap extends StatelessWidget {
  final List<String> labels;

  const _TagWrap({required this.labels});

  @override
  Widget build(BuildContext context) {
    return _ChipWrap(children: [
      for (final label in labels) AppTag(label: label),
    ]);
  }
}

class _ChipWrap extends StatelessWidget {
  final List<Widget> children;

  const _ChipWrap({required this.children});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: children,
    );
  }
}

class _ProfileSkeleton extends StatelessWidget {
  const _ProfileSkeleton();

  @override
  Widget build(BuildContext context) {
    return AppSkeletonGroup(
      label: 'Loading your profile',
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.screen),
        child: Column(
          children: [
            AppSkeleton.circle(diameter: 112),
            const SizedBox(height: AppSpacing.lg),
            const AppSkeleton.line(width: 160, height: 20),
            const SizedBox(height: AppSpacing.xl),
            const AppSkeleton(height: 52, borderRadius: AppRadius.mdAll),
            const SizedBox(height: AppSpacing.xl),
            const AppSkeleton(height: 120, borderRadius: AppRadius.lgAll),
            const SizedBox(height: AppSpacing.xl),
            const AppSkeleton.line(),
            const SizedBox(height: AppSpacing.sm),
            const AppSkeleton.line(width: 220),
          ],
        ),
      ),
    );
  }
}
