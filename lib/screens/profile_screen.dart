import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme/app_theme.dart';
import '../data/profile_store.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _imagePicker = ImagePicker();

  Uint8List? _photoBytes;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final preferences = await SharedPreferences.getInstance();
      final encodedProfile = preferences.getString(ProfileStore.storageKey);
      String username = '';
      Uint8List? photoBytes;

      if (encodedProfile != null) {
        final decodedProfile = jsonDecode(encodedProfile);
        if (decodedProfile is! Map<String, dynamic> ||
            decodedProfile['username'] is! String ||
            (decodedProfile['photoData'] != null &&
                decodedProfile['photoData'] is! String)) {
          throw const FormatException('Saved profile data is invalid.');
        }

        username = decodedProfile['username'] as String;
        final photoData = decodedProfile['photoData'] as String?;
        if (photoData != null) {
          photoBytes = base64Decode(photoData);
        }
      }

      if (!mounted) return;
      setState(() {
        _usernameController.text = username;
        _photoBytes = photoBytes;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Could not load your profile: $error';
      });
    }
  }

  Future<void> _selectPhoto() async {
    try {
      final pickedPhoto = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 75,
        maxWidth: 512,
        maxHeight: 512,
      );
      if (pickedPhoto == null || !mounted) return;

      final photoBytes = await pickedPhoto.readAsBytes();
      if (photoBytes.isEmpty) {
        throw const FormatException('The selected photo is empty.');
      }
      if (!mounted) return;

      setState(() {
        _photoBytes = photoBytes;
      });
    } catch (error) {
      if (!mounted) return;
      _showMessage('Could not select a profile photo: $error');
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final preferences = await SharedPreferences.getInstance();
      final didSave = await preferences.setString(
        ProfileStore.storageKey,
        jsonEncode({
          'username': _usernameController.text.trim(),
          'photoData': _photoBytes == null ? null : base64Encode(_photoBytes!),
        }),
      );
      if (!didSave) {
        throw StateError('The profile could not be saved to this device.');
      }

      if (!mounted) return;
      setState(() {
        _isSaving = false;
      });
      _showMessage('Profile saved on this device.');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
      });
      _showMessage('Could not save your profile: $error');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _avatarPlaceholder() {
    return Container(
      color: const Color(0xFFEAF5EF),
      alignment: Alignment.center,
      child: const Icon(Icons.person_rounded, color: AppTheme.green, size: 56),
    );
  }

  Widget _buildAvatar() {
    return Container(
      width: 116,
      height: 116,
      padding: const EdgeInsets.all(4),
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      child: ClipOval(
        child: _photoBytes == null
            ? _avatarPlaceholder()
            : Image.memory(
                _photoBytes!,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    _avatarPlaceholder(),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'My profile',
          style: TextStyle(
            color: AppTheme.ink,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        backgroundColor: AppTheme.background,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppTheme.green),
              )
            : _loadError != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _loadError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppTheme.ink),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton(
                        onPressed: _loadProfile,
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                ),
              )
            : Form(
                key: _formKey,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 26,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF5EF),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Column(
                          children: [
                            Stack(
                              children: [
                                _buildAvatar(),
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Material(
                                    color: AppTheme.green,
                                    shape: const CircleBorder(),
                                    child: IconButton(
                                      onPressed: _isSaving
                                          ? null
                                          : _selectPhoto,
                                      tooltip: 'Choose profile photo',
                                      icon: const Icon(
                                        Icons.camera_alt_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            TextButton.icon(
                              onPressed: _isSaving ? null : _selectPhoto,
                              icon: const Icon(
                                Icons.photo_library_outlined,
                                size: 18,
                              ),
                              label: const Text('Choose profile photo'),
                              style: TextButton.styleFrom(
                                foregroundColor: AppTheme.green,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),
                      const Text(
                        'Username',
                        style: TextStyle(
                          color: AppTheme.ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        key: const Key('profile_username_field'),
                        controller: _usernameController,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          hintText: 'Enter your name',
                          prefixIcon: const Icon(
                            Icons.person_outline_rounded,
                            color: AppTheme.muted,
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: const BorderSide(
                              color: Color(0xFFE8EFEB),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: const BorderSide(
                              color: Color(0xFFE8EFEB),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: const BorderSide(
                              color: AppTheme.green,
                              width: 1.5,
                            ),
                          ),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Enter a username'
                            : null,
                      ),
                      const SizedBox(height: 28),
                      SizedBox(
                        height: 52,
                        child: FilledButton.icon(
                          onPressed: _isSaving ? null : _saveProfile,
                          icon: _isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.check_rounded),
                          label: Text(_isSaving ? 'Saving...' : 'Save profile'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.green,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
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
