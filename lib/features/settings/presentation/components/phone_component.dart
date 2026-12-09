import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/user_entity.dart';
import 'package:mride/features/settings/presentation/bloc/settings_cubit.dart';

class PhoneSection extends StatefulWidget {
  final SettingsUserProfile user;

  const PhoneSection({super.key, required this.user});

  @override
  State<PhoneSection> createState() => _PhoneSectionState();
}

class _PhoneSectionState extends State<PhoneSection> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _verificationCodeController = TextEditingController();
  bool _isEditing = false;
  bool _isWaitingForVerification = false;
  String? _pendingPhone;

  @override
  void initState() {
    super.initState();
    _phoneController.text = widget.user.phone ?? '';
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _verificationCodeController.dispose();
    super.dispose();
  }

  void _toggleEdit() {
    setState(() {
      _isEditing = !_isEditing;
      _isWaitingForVerification = false;
      _pendingPhone = null;
      if (!_isEditing) {
        _phoneController.text = widget.user.phone ?? '';
        _verificationCodeController.clear();
      }
    });
  }

  Future<void> _requestPhoneUpdate() async {
    if (_formKey.currentState?.validate() ?? false) {
      final newPhone = _phoneController.text.trim();
      if (newPhone != widget.user.phone) {
        await context.read<SettingsCubit>().requestPhoneUpdate(
          newPhone: newPhone,
        );
        setState(() {
          _isWaitingForVerification = true;
          _pendingPhone = newPhone;
        });
      }
    }
  }

  Future<void> _confirmPhoneUpdate() async {
    if (_verificationCodeController.text.trim().isNotEmpty &&
        _pendingPhone != null) {
      await context.read<SettingsCubit>().confirmPhoneUpdate(
        newPhone: _pendingPhone!,
        verificationCode: _verificationCodeController.text.trim(),
      );
      _toggleEdit();
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SettingsCubit, SettingsState>(
      listener: (context, state) {
        if (state is PhoneVerificationSent) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: Colors.green,
            ),
          );
        } else if (state is PhoneUpdateSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Phone number updated successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
      },
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.phone, color: Colors.green, size: 24),
                  const SizedBox(width: 12),
                  const Text(
                    'Phone Number',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  const Spacer(),
                  if (_isEditing) ...[
                    TextButton(
                      onPressed: _toggleEdit,
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    if (_isWaitingForVerification)
                      ElevatedButton(
                        onPressed: _confirmPhoneUpdate,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text('Verify'),
                      )
                    else
                      ElevatedButton(
                        onPressed: _requestPhoneUpdate,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text('Update'),
                      ),
                  ] else
                    IconButton(
                      onPressed: _toggleEdit,
                      icon: const Icon(Icons.edit, size: 20),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              if (_isEditing) ...[
                Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _phoneController,
                        enabled: !_isWaitingForVerification,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: 'Phone Number',
                          prefixIcon: const Icon(Icons.phone_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          filled: _isWaitingForVerification,
                          fillColor: _isWaitingForVerification
                              ? Colors.grey[100]
                              : null,
                        ),
                        validator: (value) {
                          if (value?.trim().isEmpty ?? true) {
                            return 'Phone number is required';
                          }
                          if (!RegExp(r'^\+?[\d\s\-\(\)]+$').hasMatch(value!)) {
                            return 'Enter a valid phone number';
                          }
                          return null;
                        },
                      ),
                      if (_isWaitingForVerification) ...[
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _verificationCodeController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Verification Code',
                            prefixIcon: const Icon(Icons.security_outlined),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            helperText:
                                'Enter the code sent to ${_pendingPhone}',
                          ),
                          validator: (value) {
                            if (value?.trim().isEmpty ?? true) {
                              return 'Verification code is required';
                            }
                            return null;
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ] else ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey[300]!),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.phone_outlined, color: Colors.grey),
                      const SizedBox(width: 12),
                      Text(
                        widget.user.phone ?? 'No phone number set',
                        style: TextStyle(
                          fontSize: 16,
                          color: widget.user.phone != null
                              ? Colors.black87
                              : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
