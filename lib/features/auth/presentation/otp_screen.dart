import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lottie/lottie.dart';
import 'package:mride/core/network/dio_client.dart';
import 'package:mride/core/services/websocket.dart';
import 'package:mride/features/auth/presentation/components/animated_snackbar.dart';
import 'package:mride/features/auth/presentation/components/otp_input.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';

class OtpScreen extends StatefulWidget {
  final String email;
  final String token;

  const OtpScreen({super.key, required this.email, required this.token});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  String _otpValue = '';
  bool _isVerifying = false;
  bool _otpSent = false;
  final WebSocketService _webSocketService = WebSocketService();

  Future<void> _verifyOtp() async {
    if (_otpValue.length != 6) return;
    setState(() => _isVerifying = true);

    try {
      await DioClient().post(
        '/auth/verify-email-otp',
        data: {'email': widget.email, 'code': _otpValue},
        options: Options(headers: {'Authorization': 'Bearer ${widget.token}'}),
      );

      final position = await _getCurrentPosition();

      await DioClient().put(
        '/update/location',
        data: {'latitude': position.latitude, 'longitude': position.longitude},
        options: Options(headers: {'Authorization': 'Bearer ${widget.token}'}),
      );

      _webSocketService.enableReconnection();
      await Future.delayed(const Duration(milliseconds: 300));
      await _webSocketService.connect();

      if (mounted) {
        AnimatedSnackBar.show(
          context: context,
          title: 'Verified!',
          message: 'Email verification successful.',
          contentType: ContentType.success,
        );

        await Future.delayed(const Duration(milliseconds: 500));
        context.goNamed('home');
      }
    } catch (e) {
      if (mounted) {
        AnimatedSnackBar.show(
          context: context,
          title: 'Verification Failed',
          message: 'Invalid OTP code. Please try again.',
          contentType: ContentType.failure,
        );
      }
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_otpSent) {
        _sendOtp();
      }
    });
  }

  @override
  void dispose() {
    _webSocketService.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    if (_otpSent) return;

    setState(() => _otpSent = true);

    try {
      await DioClient().post(
        '/auth/send-email-otp',
        data: {'email': widget.email},
        options: Options(headers: {'Authorization': 'Bearer ${widget.token}'}),
      );

      if (mounted) {
        AnimatedSnackBar.show(
          context: context,
          title: 'OTP Sent',
          message: 'Verification code sent to your email.',
          contentType: ContentType.success,
        );
      }
    } catch (e) {
      setState(() => _otpSent = false);
      if (mounted) {
        AnimatedSnackBar.show(
          context: context,
          title: 'OTP Failed',
          message: 'Could not send verification code.',
          contentType: ContentType.failure,
        );
      }
    }
  }

  Future<void> _resendOtp() async {
    setState(() => _otpSent = false);
    await _sendOtp();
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
                  opacity: 0.3,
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
                    SizedBox(height: MediaQuery.of(context).size.height * 0.15),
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
                    Text(
                      'Verify your account',
                      textScaleFactor: 0.75,
                      style: shad.textTheme.h1,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Enter the 6-digit code sent to ${widget.email}',
                      style: shad.textTheme.p.copyWith(
                        color: shad.colorScheme.accentForeground,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 32),
                    OtpInputComponent(
                      onChanged: (value) => setState(() => _otpValue = value),
                      onCompleted: (value) => _verifyOtp(),
                      length: 6,
                    ),
                    const SizedBox(height: 32),
                    ShadButton(
                      width: 220,
                      onPressed: _isVerifying ? null : _verifyOtp,
                      child: _isVerifying
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              'VERIFY',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: _otpSent ? null : _resendOtp,
                      child: Text(
                        _otpSent ? 'OTP Sent' : 'Resend OTP',
                        style: TextStyle(
                          color: _otpSent
                              ? shad.colorScheme.mutedForeground
                              : shad.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('Wrong email? ', style: shad.textTheme.p),
                        GestureDetector(
                          onTap: () => context.goNamed('signUp'),
                          child: Text(
                            'Go back',
                            style: shad.textTheme.p.copyWith(
                              color: shad.colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 60),
                    Text(
                      'Don\'t share your OTP with others.\nMRIDE ensures users information is secure at all times.',
                      style: shad.textTheme.small,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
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
