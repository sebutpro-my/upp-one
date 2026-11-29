import 'package:material_ui/material_ui.dart';

import '../core/theme/app_typography.dart';
import '../core/utils/app_validators.dart';

import 'app_text_field.dart';
import 'app_dropdown.dart';
import 'app_date_field.dart';
import 'app_checkbox.dart';
import 'app_switch.dart';
import 'app_form_section.dart';
import 'app_button.dart';

class FormPreview extends StatefulWidget {
  const FormPreview({super.key});

  @override
  State<FormPreview> createState() =>
      _FormPreviewState();
}

class _FormPreviewState extends State<FormPreview> {
  final _formKey = GlobalKey<FormState>();

  final _referenceController =
      TextEditingController();

  final _titleController =
      TextEditingController();

  final _senderController =
      TextEditingController();

  final _emailController =
      TextEditingController();

  final _phoneController =
      TextEditingController();

  final _notesController =
      TextEditingController();

  String? _district;
  DateTime? _receivedDate;

  bool _confirmed = false;
  bool _notifications = true;

  int _formVersion = 0;

  static const List<String> _districts = [
    'Johor Bahru',
    'Batu Pahat',
    'Muar',
    'Kluang',
    'Kota Tinggi',
    'Pontian',
    'Segamat',
    'Mersing',
    'Kulai',
    'Tangkak',
  ];

  @override
  void dispose() {
    _referenceController.dispose();
    _titleController.dispose();
    _senderController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _notesController.dispose();

    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _submitForm() {
    FocusScope.of(context).unfocus();

    final bool isValid =
        _formKey.currentState?.validate() ?? false;

    if (!isValid) {
      _showMessage(
        'Sila lengkapkan maklumat yang diperlukan.',
      );
      return;
    }

    _showMessage(
      'Ujian pengesahan borang berjaya.',
    );
  }

  void _resetForm() {
    FocusScope.of(context).unfocus();

    _formKey.currentState?.reset();

    _referenceController.clear();
    _titleController.clear();
    _senderController.clear();
    _emailController.clear();
    _phoneController.clear();
    _notesController.clear();

    setState(() {
      _district = null;
      _receivedDate = null;
      _confirmed = false;
      _notifications = true;
      _formVersion++;
    });

    _showMessage('Borang telah dikosongkan.');
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        Theme.of(context).brightness == Brightness.dark;

    return Form(
      key: _formKey,
      child: Column(
        key: ValueKey(_formVersion),
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          Text(
            'Pengujian Komponen Borang',
            style: AppTypography.headingMedium(
              isDark,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'UPP ONE Design System',
            style: AppTypography.bodySmall(isDark),
          ),

          const SizedBox(height: 24),

          AppFormSection(
            title: 'Maklumat Surat',
            description: 'Butiran asas surat diterima.',
            icon: Icons.description_outlined,
            children: [
              AppTextField(
                label: 'No. Rujukan Surat',
                hint: 'Contoh: UPP/2026/001',
                controller: _referenceController,
                isRequired: true,
                prefixIcon: Icons.tag,
              ),

              AppTextField(
                label: 'Tajuk Surat',
                hint: 'Masukkan tajuk surat',
                controller: _titleController,
                isRequired: true,
                maxLines: 2,
              ),

              AppDropdown<String>(
                label: 'Daerah',
                hint: 'Pilih daerah',
                initialValue: _district,
                isRequired: true,
                prefixIcon: Icons.location_on_outlined,
                items: _districts.map((district) {
                  return DropdownMenuItem<String>(
                    value: district,
                    child: Text(district),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _district = value;
                  });
                },
              ),

              AppDateField(
                label: 'Tarikh Terima',
                value: _receivedDate,
                isRequired: true,
                onChanged: (value) {
                  setState(() {
                    _receivedDate = value;
                  });
                },
              ),

              AppTextField(
                label: 'Catatan',
                hint: 'Masukkan catatan tambahan',
                controller: _notesController,
                maxLines: 4,
                maxLength: 500,
              ),
            ],
          ),

          const SizedBox(height: 20),

          AppFormSection(
            title: 'Maklumat Pengirim',
            icon: Icons.person_outline,
            children: [
              AppTextField(
                label: 'Nama Pengirim',
                hint: 'Masukkan nama pengirim',
                controller: _senderController,
                isRequired: true,
              ),

              AppTextField(
                label: 'Alamat E-mel',
                hint: 'Contoh: upp@example.com',
                controller: _emailController,
                keyboardType:
                    TextInputType.emailAddress,
                prefixIcon: Icons.email_outlined,
                validator: AppValidators.email,
              ),

              AppTextField(
                label: 'No. Telefon',
                hint: 'Contoh: 0123456789',
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                prefixIcon: Icons.phone_outlined,
                validator: AppValidators.phone,
              ),
            ],
          ),

          const SizedBox(height: 20),

          AppFormSection(
            title: 'Pengesahan dan Tetapan',
            icon: Icons.fact_check_outlined,
            children: [
              AppCheckbox(
                label:
                    'Saya mengesahkan maklumat ini.',
                value: _confirmed,
                isRequired: true,
                onChanged: (value) {
                  setState(() {
                    _confirmed = value;
                  });
                },
              ),

              AppSwitch(
                label: 'Aktifkan Notifikasi',
                subtitle: 'Makluman tindakan susulan',
                icon: Icons.notifications_outlined,
                value: _notifications,
                onChanged: (value) {
                  setState(() {
                    _notifications = value;
                  });
                },
              ),
            ],
          ),

          const SizedBox(height: 24),

          AppButton(
            label: 'Simpan Borang',
            icon: Icons.save,
            onPressed: _submitForm,
          ),

          const SizedBox(height: 12),

          AppButton(
            label: 'Kosongkan Borang',
            icon: Icons.refresh,
            type: AppButtonType.secondary,
            onPressed: _resetForm,
          ),

          const SizedBox(height: 16),

          Text(
            'Borang simulasi. Tiada data disimpan.',
            textAlign: TextAlign.center,
            style: AppTypography.caption(isDark),
          ),
        ],
      ),
    );
  }
}
