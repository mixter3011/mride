import 'dart:io';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'package:lottie/lottie.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:mride/features/auth/presentation/components/animated_snackbar.dart';
import 'package:mride/features/auth/presentation/components/custom_text_field.dart';

import '../../../shared/widgets/stitch_components.dart';
import 'bloc/auth_bloc.dart';
import 'bloc/auth_event.dart';
import 'bloc/auth_state.dart';

class SigninScreen extends StatefulWidget {
  const SigninScreen({super.key});

  @override
  State<SigninScreen> createState() => _SigninScreenState();
}

class _SigninScreenState extends State<SigninScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _isPasswordVisible = false;
  String _formattedPhoneNumber = '';

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<Position> _getCurrentPosition() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) throw Exception('Location services are disabled');

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception('Location permissions are denied');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception('Location permissions are permanently denied');
    }

    return await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }

  Future<String> _getDeviceId() async {
    final deviceInfo = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      final androidInfo = await deviceInfo.androidInfo;
      return androidInfo.id;
    } else if (Platform.isIOS) {
      final iosInfo = await deviceInfo.iosInfo;
      return iosInfo.identifierForVendor ?? 'unknown_ios';
    }
    return 'unknown_device';
  }

  String _getPlatformType() {
    if (Platform.isAndroid) return 'android';
    if (Platform.isIOS) return 'ios';
    return 'unknown';
  }

  Future<void> _handleSignIn() async {
    final formValid = _formKey.currentState?.validate() ?? false;
    if (!formValid) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final phone = _formattedPhoneNumber.isNotEmpty
        ? _formattedPhoneNumber
        : '+91${_phoneController.text.trim()}';

    try {
      final deviceId = await _getDeviceId();
      final platform = _getPlatformType();

      if (!mounted) return;

      context.read<AuthBloc>().add(
        SignInRequested(
          email: email,
          password: password,
          phone: phone,
          getCurrentLocation: _getCurrentPosition,
          deviceId: deviceId,
          platform: platform,
        ),
      );
    } catch (e) {
      if (mounted) {
        AnimatedSnackBar.show(
          context: context,
          title: 'Sign In Failed',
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
        body: BlocConsumer<AuthBloc, AuthState>(
          listener: (context, state) {
            if (state is AuthAuthenticated) {
              AnimatedSnackBar.show(
                context: context,
                title: 'Welcome Back!',
                message: 'Successfully signed in.',
                contentType: ContentType.success,
              );

              Future.delayed(const Duration(milliseconds: 500), () {
                if (mounted) context.goNamed('home');
              });
            } else if (state is AuthError) {
              AnimatedSnackBar.show(
                context: context,
                title: 'Authentication Error',
                message: state.message,
                contentType: ContentType.failure,
              );
            }
          },
          builder: (context, state) {
            final isLoading = state is AuthLoading;

            return SafeArea(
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
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.15,
                        ),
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
                        const SizedBox(height: 30),
                        Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Text(
                                'Welcome back',
                                textScaleFactor: 0.75,
                                style: shad.textTheme.h1,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Sign in to your account to continue',
                                style: shad.textTheme.p.copyWith(
                                  color: shad.colorScheme.accentForeground,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 24),
                              CustomTextFormField(
                                label: 'Email',
                                hint: 'Enter your email',
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                validator: (value) {
                                  if (value?.isEmpty == true) {
                                    return 'Email is required';
                                  }
                                  if (!RegExp(
                                    r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
                                  ).hasMatch(value!)) {
                                    return 'Please enter a valid email';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 18),
                              CustomTextFormField(
                                label: 'Password',
                                hint: 'Enter your password',
                                controller: _passwordController,
                                obscureText: !_isPasswordVisible,
                                suffixIcon: IconButton(
                                  onPressed: () => setState(
                                    () => _isPasswordVisible =
                                        !_isPasswordVisible,
                                  ),
                                  icon: Icon(
                                    _isPasswordVisible
                                        ? Icons.visibility_off
                                        : Icons.visibility,
                                    size: 16,
                                  ),
                                ),
                                validator: (value) {
                                  if (value?.isEmpty == true) {
                                    return 'Password is required';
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
                                      _formattedPhoneNumber =
                                          phone.completeNumber;
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(height: 12),
                              ShadButton(
                                width: double.infinity,
                                onPressed: isLoading ? null : _handleSignIn,
                                child: isLoading
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Text(
                                        'Sign In',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                              ),
                              AppButton(
                                label: 'Forgot password?',
                                onPressed: isLoading
                                    ? null
                                    : () =>
                                          context.pushNamed('accountRecovery'),
                                secondary: true,
                              ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Text('Don\'t have an account? '),
                                  GestureDetector(
                                    onTap: () => context.goNamed('signUp'),
                                    child: Text(
                                      'Sign up',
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
            );
          },
        ),
      ),
    );
  }
}
