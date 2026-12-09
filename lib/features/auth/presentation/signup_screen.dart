import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'package:lottie/lottie.dart';
import 'package:mride/features/auth/presentation/components/animated_snackbar.dart';
import 'package:mride/features/auth/presentation/components/custom_text_field.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import '../../../core/network/dio_client.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _agreeToTerms = false;

  String _formattedPhoneNumber = '';

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final formValid = _formKey.currentState?.validate() ?? false;
    if (!formValid || !_agreeToTerms) return;

    final fullName =
        '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}';

    try {
      final response = await DioClient().post(
        '/auth/signup',
        data: {
          'full_name': fullName,
          'email': _emailController.text.trim(),
          'password': _passwordController.text.trim(),
          'confirm_password': _confirmPasswordController.text.trim(),
          'phone': _formattedPhoneNumber,
        },
      );

      final data = response.data['data'];
      final token = data['token'] as String;
      await DioClient().saveTokens(token, data['refresh_token'] as String);

      if (!mounted) return;

      context.goNamed(
        'verifyOtp',
        extra: {'token': token, 'email': _emailController.text.trim()},
      );
    } catch (e) {
      debugPrint('Signup failed: $e');
      if (mounted) {
        AnimatedSnackBar.show(
          context: context,
          title: 'Signup Failed',
          message: e.toString(),
          contentType: ContentType.failure,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final shad = ShadTheme.of(context);
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: shad.colorScheme.background,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          top: false,
          child: Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                child: Opacity(
                  opacity: 0.4,
                  child: Lottie.asset(
                    'assets/lottie/auth.json',
                    width: 500,
                    height: 500,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    const SizedBox(height: 90),
                    Text(
                      'MRIDE',
                      style: shad.textTheme.h1Large.copyWith(
                        color: shad.colorScheme.foreground,
                        shadows: [
                          Shadow(
                            color: Colors.black.withOpacity(0.3),
                            blurRadius: 6,
                            offset: const Offset(1, 2),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            'Create your account',
                            textScaleFactor: 0.75,
                            style: shad.textTheme.h1,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Join our community of trusted travelers',
                            style: shad.textTheme.p.copyWith(
                              color: shad.colorScheme.accentForeground,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 24),
                          Row(
                            children: [
                              Expanded(
                                child: CustomTextFormField(
                                  label: 'First Name',
                                  hint: 'Sabyasachi',
                                  controller: _firstNameController,
                                  validator: (value) => value?.isEmpty == true
                                      ? 'First name is required'
                                      : null,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: CustomTextFormField(
                                  label: 'Last Name',
                                  hint: 'Chakraborty',
                                  controller: _lastNameController,
                                  validator: (value) => value?.isEmpty == true
                                      ? 'Last name is required'
                                      : null,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          CustomTextFormField(
                            label: 'Email',
                            hint: 'example@gmail.com',
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            validator: (value) {
                              if (value?.isEmpty == true) {
                                return 'Email is required';
                              }
                              if (!RegExp(
                                r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
                              ).hasMatch(value!)) {
                                return 'Invalid email';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            height: 80,
                            child: IntlPhoneField(
                              controller: _phoneController,
                              decoration: InputDecoration(
                                label: const Text('Phone Number'),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              initialCountryCode: 'IN',
                              onChanged: (phone) {
                                setState(() {
                                  _formattedPhoneNumber = phone.completeNumber;
                                });
                              },
                            ),
                          ),
                          CustomTextFormField(
                            label: 'Password',
                            hint: 'Create a Strong Password',
                            controller: _passwordController,
                            obscureText: !_isPasswordVisible,
                            suffixIcon: IconButton(
                              onPressed: () => setState(
                                () => _isPasswordVisible = !_isPasswordVisible,
                              ),
                              icon: Icon(
                                _isPasswordVisible
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                                size: 16,
                              ),
                            ),
                            validator: (value) =>
                                value != null && value.length < 8
                                ? 'Min 8 characters required'
                                : null,
                          ),
                          const SizedBox(height: 14),
                          CustomTextFormField(
                            label: 'Confirm Password',
                            hint: 'Confirm Password',
                            controller: _confirmPasswordController,
                            obscureText: !_isConfirmPasswordVisible,
                            suffixIcon: IconButton(
                              onPressed: () => setState(
                                () => _isConfirmPasswordVisible =
                                    !_isConfirmPasswordVisible,
                              ),
                              icon: Icon(
                                _isConfirmPasswordVisible
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                                size: 16,
                              ),
                            ),
                            validator: (value) =>
                                value != _passwordController.text
                                ? 'Passwords do not match'
                                : null,
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              ShadCheckbox(
                                value: _agreeToTerms,
                                onChanged: (val) =>
                                    setState(() => _agreeToTerms = val),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text.rich(
                                  TextSpan(
                                    text: 'I agree to the ',
                                    style: shad.textTheme.small,
                                    children: [
                                      TextSpan(
                                        text: 'Terms of Service',
                                        style: TextStyle(
                                          color: shad.colorScheme.primary,
                                          decoration: TextDecoration.underline,
                                        ),
                                      ),
                                      const TextSpan(text: ' & '),
                                      TextSpan(
                                        text: 'Privacy Policy',
                                        style: TextStyle(
                                          color: shad.colorScheme.primary,
                                          decoration: TextDecoration.underline,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          ShadButton(
                            width: double.infinity,
                            onPressed: _agreeToTerms ? _submit : null,
                            child: const Text(
                              'Create Account',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text("Already have an account? "),
                              GestureDetector(
                                onTap: () => context.goNamed('signIn'),
                                child: Text(
                                  'Sign In',
                                  style: TextStyle(
                                    color: shad.colorScheme.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
