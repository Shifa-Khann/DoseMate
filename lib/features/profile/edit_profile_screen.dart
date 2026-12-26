import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/signed_image.dart';
import '../../providers/profile_provider.dart';

/// Allows editing name, date of birth, and private avatar photo.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  DateTime? _dateOfBirth;
  Uint8List? _newAvatarBytes;
  bool _removeAvatar = false;

  @override
  void initState() {
    super.initState();
    final profile = context.read<ProfileProvider>().profile;
    _nameController = TextEditingController(text: profile?.name ?? '');
    _dateOfBirth = profile?.dateOfBirth;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickDateOfBirth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateOfBirth ?? DateTime(1985, 1, 1),
      firstDate: DateTime(1900, 1, 2),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (picked == null) return;
    setState(() => _dateOfBirth = AppDateUtils.dateOnly(picked));
  }

  Future<void> _chooseAvatar(ImageSource source) async {
    final bytes = await context.read<ProfileProvider>().pickAvatar(source);
    if (!mounted || bytes == null) return;
    setState(() {
      _newAvatarBytes = bytes;
      _removeAvatar = false;
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final dobError = Validators.dateOfBirth(_dateOfBirth);
    if (dobError != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(dobError)));
      return;
    }

    final ok = await context.read<ProfileProvider>().saveProfile(
      name: _nameController.text,
      dateOfBirth: _dateOfBirth,
      newAvatarBytes: _newAvatarBytes,
      removeAvatar: _removeAvatar,
    );
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile updated.')));
      context.pop();
    } else {
      final err = context.read<ProfileProvider>().error;
      if (err != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(err.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profileProvider = context.watch<ProfileProvider>();
    final hasExistingAvatar =
        !_removeAvatar &&
        (profileProvider.signedAvatarUrl != null ||
            (profileProvider.profile?.avatarPath?.isNotEmpty ?? false));

    Widget avatarWidget;
    if (_newAvatarBytes != null) {
      avatarWidget = Image.memory(
        _newAvatarBytes!,
        width: 96,
        height: 96,
        fit: BoxFit.cover,
      );
    } else if (_removeAvatar) {
      avatarWidget = Container(
        width: 96,
        height: 96,
        color: theme.colorScheme.surfaceContainerHighest,
        child: Icon(
          Icons.person_outline,
          size: 40,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    } else {
      avatarWidget = SignedImage(
        signedUrl: profileProvider.signedAvatarUrl,
        width: 96,
        height: 96,
        fallbackIcon: Icons.person_outline,
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: ClipOval(child: avatarWidget)),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    OutlinedButton.icon(
                      onPressed: profileProvider.isSaving
                          ? null
                          : () => _chooseAvatar(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: const Text('Camera'),
                    ),
                    OutlinedButton.icon(
                      onPressed: profileProvider.isSaving
                          ? null
                          : () => _chooseAvatar(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Gallery'),
                    ),
                    if (_newAvatarBytes != null || hasExistingAvatar)
                      TextButton.icon(
                        onPressed: profileProvider.isSaving
                            ? null
                            : () => setState(() {
                                _newAvatarBytes = null;
                                _removeAvatar = true;
                              }),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Remove'),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Full name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (v) =>
                      Validators.requiredText(v, fieldName: 'your name'),
                ),
                const SizedBox(height: AppSpacing.md),
                Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.xs,
                    ),
                    leading: const Icon(Icons.cake_outlined),
                    title: const Text('Date of birth'),
                    subtitle: Text(
                      _dateOfBirth == null
                          ? 'Not set'
                          : AppDateUtils.formatShortDate(_dateOfBirth!),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_dateOfBirth != null)
                          IconButton(
                            tooltip: 'Clear date of birth',
                            icon: const Icon(Icons.clear),
                            onPressed: () =>
                                setState(() => _dateOfBirth = null),
                          ),
                        const Icon(Icons.calendar_today_outlined),
                      ],
                    ),
                    onTap: _pickDateOfBirth,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: profileProvider.isSaving ? null : _save,
                  child: profileProvider.isSaving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save changes'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
