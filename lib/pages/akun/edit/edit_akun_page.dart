import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:masjid_app/components/hudhud_play.dart';
import 'package:masjid_app/components/play_field.dart';
import 'package:masjid_app/pages/ibadah/component/ibadah_ui.dart';
import 'package:masjid_app/providers/akun_provider.dart';
import 'package:masjid_app/providers/auth_provider.dart';

class EditAkunPage extends ConsumerStatefulWidget {
  const EditAkunPage({super.key});

  @override
  ConsumerState<EditAkunPage> createState() => _EditAkunPageState();
}

class _EditAkunPageState extends ConsumerState<EditAkunPage> {
  final txtController = TextEditingController();
  final phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final picker = ImagePicker();

  File? newFile;
  String fileName = '';
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authNotifierProvider).valueOrNull;
    txtController.text = user?.name ?? '';
    phoneController.text = AkunRepository.savedPhone;
    _emailController.text = user?.email ?? '';
  }

  @override
  void dispose() {
    txtController.dispose();
    phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final image = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
      maxWidth: 1000,
    );
    if (image == null || !mounted) return;
    setState(() {
      newFile = File(image.path);
      fileName = image.name;
    });
  }

  Future<void> _save() async {
    if (isLoading) return;
    final name = txtController.text.trim();
    if (name.isEmpty) {
      showIbadahToast(context, 'Nama tidak boleh kosong');
      return;
    }

    setState(() => isLoading = true);
    final ok = await ref.read(akunRepositoryProvider).simpanProfile(
          nama: name,
          phone: phoneController.text.trim(),
          newFile: newFile,
          fileName: fileName,
        );
    if (!mounted) return;
    setState(() => isLoading = false);
    if (ok) {
      showIbadahToast(context, 'Profil berhasil diperbarui');
      context.pop();
    } else {
      showIbadahToast(context, 'Gagal menyimpan profil');
    }
  }

  static String _initials(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.take(2).map((e) => e[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authNotifierProvider).valueOrNull;
    final photo = user?.photo ?? '';
    final email = user?.email ?? '';
    ImageProvider? image;
    if (newFile != null) {
      image = FileImage(newFile!);
    } else if (photo.isNotEmpty) {
      image = NetworkImage(photo);
    }
    final initials = Center(
      child: Text(_initials(txtController.text),
          style: HudhudPlay.text(32,
              weight: FontWeight.w800,
              color: HC.onPrimaryFixed,
              height: 38 / 32)),
    );

    return Scaffold(
      backgroundColor: HudhudPlay.background,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: const BoxDecoration(
                border:
                    Border(bottom: BorderSide(color: HC.surfaceHigh, width: 2)),
              ),
              child: IbadahTopBar(
                title: 'Edit Profil',
                centerTitle: false,
                backStyle: BackStyle.circle,
                onBack: () => context.pop(),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
                children: [
                  PlayCard(
                    radius: 12,
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
                    child: Column(
                      children: [
                        Semantics(
                          button: true,
                          label: 'Ubah foto profil',
                          child: GestureDetector(
                            onTap: _pickPhoto,
                            child: SizedBox(
                              width: 104,
                              height: 104,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    width: 104,
                                    height: 104,
                                    decoration: BoxDecoration(
                                      color: HC.primaryFixed,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: HC.tertiaryFixedDim, width: 4),
                                    ),
                                    child: ClipOval(
                                      child: image == null
                                          ? initials
                                          : Image(
                                              image: image,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  initials),
                                    ),
                                  ),
                                  Positioned(
                                    right: -2,
                                    bottom: -2,
                                    child: Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: HudhudPlay.primary,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                            color: Colors.white, width: 3),
                                      ),
                                      child: const Icon(Icons.photo_camera,
                                          color: Colors.white, size: 18),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text('Ketuk foto untuk menggantinya',
                            style: hBody(13)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  PlayCard(
                    radius: 12,
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Data Diri',
                            style: hLabel(18, HudhudPlay.ink,
                                weight: FontWeight.w800)),
                        const SizedBox(height: 14),
                        PlayField(
                          label: 'Nama Lengkap',
                          hint: 'Masukkan nama kamu',
                          icon: Icons.person_outline,
                          controller: txtController,
                          keyboardType: TextInputType.name,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.name],
                        ),
                        const SizedBox(height: 14),
                        PlayField(
                          label: 'Nomor Handphone',
                          hint: '08xxxxxxxxxx',
                          icon: Icons.phone_outlined,
                          controller: phoneController,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.telephoneNumber],
                          onSubmitted: (_) => _save(),
                        ),
                        if (email.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          PlayField(
                            label: 'Email',
                            hint: '',
                            icon: Icons.mail_outline,
                            controller: _emailController,
                            readOnly: true,
                          ),
                          const SizedBox(height: 6),
                          Text('Email dipakai untuk masuk dan tidak bisa diubah.',
                              style: hBody(12)),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  PlayButton(
                    label: isLoading ? 'Menyimpan…' : 'Simpan Perubahan',
                    height: 52,
                    loading: isLoading,
                    leading: const Icon(Icons.check_rounded,
                        color: Colors.white, size: 22),
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
