import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../utils/constants.dart';
import '../../widgets/glass_container.dart';
import '../../widgets/scroll_edge_buttons.dart';

class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _locationController;
  bool _saving = false;
  Uint8List? _avatarBytes;
  bool _removeAvatar = false;

  @override
  void initState() {
    super.initState();
    final AuthProvider auth = context.read<AuthProvider>();
    _nameController = TextEditingController(text: auth.user?.name ?? '');
    _locationController = TextEditingController(
      text: auth.user?.location ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar(ImageSource source) async {
    try {
      final XFile? file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 82,
      );
      if (file == null) return;
      final Uint8List bytes = await file.readAsBytes();
      if (bytes.lengthInBytes > 2 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose an image smaller than 2 MB.')),
        );
        return;
      }
      if (!mounted) return;
      setState(() {
        _avatarBytes = bytes;
        _removeAvatar = false;
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('The photo could not be selected. Please try again.'),
        ),
      );
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final bool saved = await context.read<AuthProvider>().updateProfile(
      name: _nameController.text,
      location: _locationController.text,
      avatarBytes: _avatarBytes,
      removeAvatar: _removeAvatar,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved) {
      Navigator.of(context).pop();
    } else {
      final String message =
          context.read<AuthProvider>().errorMessage ??
          'Could not save your profile.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
        child: SafeArea(
          bottom: false,
          child: ScrollEdgeButtons.builder(
            bottomOffset: 24,
            builder: (ScrollController controller) => ListView(
              controller: controller,
              padding: const EdgeInsets.all(16),
              children: [
                GlassContainer(
                  borderRadius: 24,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Edit profile',
                        style: GoogleFonts.poppins(
                          color: AppColors.textPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Center(
                        child: Column(
                          children: <Widget>[
                            CircleAvatar(
                              radius: 52,
                              backgroundColor: AppColors.primaryGreen
                                  .withValues(alpha: 0.12),
                              backgroundImage: _removeAvatar
                                  ? null
                                  : _avatarBytes != null
                                  ? MemoryImage(_avatarBytes!)
                                  : (() {
                                      final String? avatar = context
                                          .read<AuthProvider>()
                                          .user
                                          ?.avatarBase64;
                                      if (avatar == null || avatar.isEmpty) {
                                        return null;
                                      }
                                      try {
                                        return MemoryImage(
                                          base64Decode(avatar),
                                        );
                                      } catch (_) {
                                        return null;
                                      }
                                    })(),
                              child:
                                  (_removeAvatar ||
                                      (_avatarBytes == null &&
                                          (context
                                                  .read<AuthProvider>()
                                                  .user
                                                  ?.avatarBase64
                                                  ?.isEmpty ??
                                              true)))
                                  ? const Icon(
                                      Icons.person,
                                      size: 48,
                                      color: AppColors.primaryGreen,
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 8,
                              runSpacing: 8,
                              children: <Widget>[
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      _pickAvatar(ImageSource.camera),
                                  icon: const Icon(Icons.photo_camera_outlined),
                                  label: const Text('Camera'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      _pickAvatar(ImageSource.gallery),
                                  icon: const Icon(
                                    Icons.photo_library_outlined,
                                  ),
                                  label: const Text('Gallery'),
                                ),
                                if (!_removeAvatar &&
                                    (_avatarBytes != null ||
                                        (context
                                                .read<AuthProvider>()
                                                .user
                                                ?.avatarBase64
                                                ?.isNotEmpty ??
                                            false)))
                                  TextButton.icon(
                                    onPressed: () => setState(() {
                                      _avatarBytes = null;
                                      _removeAvatar = true;
                                    }),
                                    icon: const Icon(Icons.delete_outline),
                                    label: const Text('Remove'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      TextField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(labelText: 'Name'),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _locationController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Location',
                          hintText: 'District, subcounty, or village',
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _saving ? null : _save,
                          child: Text(_saving ? 'Saving...' : 'Save profile'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
