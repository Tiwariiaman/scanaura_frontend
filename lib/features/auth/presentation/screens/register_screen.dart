import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/auth_notifier.dart';
import '../providers/auth_state.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() =>
      _RegisterScreenState();
}

class _RegisterScreenState
    extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _mobileController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _adminPinController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _mobileController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _adminPinController.dispose();

    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    final success = await ref
        .read(authNotifierProvider.notifier)
        .register(
      fullName: _fullNameController.text,
      email: _emailController.text,
      mobile: _mobileController.text,
      password: _passwordController.text,
      adminPin: _adminPinController.text,
    );

    if (!mounted) {
      return;
    }

    if (success) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Account created successfully. You can now sign in.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );

      context.go('/login');
    }
  }

  String? _validateFullName(String? value) {
    final name = value?.trim() ?? '';

    if (name.isEmpty) {
      return 'Full name is required';
    }

    if (name.length < 3) {
      return 'Name must be at least 3 characters';
    }

    if (name.length > 100) {
      return 'Name cannot exceed 100 characters';
    }

    return null;
  }

  String? _validateOptionalEmail(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) {
      return null;
    }

    final emailRegex = RegExp(
      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    );

    if (!emailRegex.hasMatch(email)) {
      return 'Enter a valid email address';
    }

    return null;
  }

  String? _validateMobile(String? value) {
    final mobile = value?.trim() ?? '';

    if (mobile.isEmpty) {
      return 'Mobile number is required';
    }

    final mobileRegex = RegExp(r'^[6-9]\d{9}$');

    if (!mobileRegex.hasMatch(mobile)) {
      return 'Enter a valid 10-digit Indian mobile number';
    }

    return null;
  }

  String? _validateAdminPin(String? value) {
    final pin = value?.trim().toUpperCase() ?? '';
    if (pin.isEmpty) return 'Admin PIN is required';
    if (!RegExp(r'^SA\d{4}$').hasMatch(pin)) {
      return 'Enter a valid Admin PIN (e.g. SA4827)';
    }
    return null;
  }

  bool _isAdminPinError(String message) {
    final normalized = message.toLowerCase();
    return normalized.contains('admin pin') ||
        normalized.contains('invalid pin') ||
        normalized.contains('registration pin') ||
        normalized.contains('active pin') ||
        normalized.contains('pin is required') ||
        normalized.contains('pin not found');
  }

  Future<void> _getAdminPin() async {
    final uri = Uri.parse(
      'https://wa.me/917056222557?text=${Uri.encodeComponent("Hi ScanAura Team, I want to register my account. Please provide me an Admin PIN.")}',
    );
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open WhatsApp. Please contact ScanAura support.')),
      );
    }
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';

    if (password.isEmpty) {
      return 'Password is required';
    }

    if (password.length < 8) {
      return 'Password must be at least 8 characters';
    }

    if (password.length > 20) {
      return 'Password cannot exceed 20 characters';
    }

    return null;
  }

  String? _validateConfirmPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password';
    }

    if (value != _passwordController.text) {
      return 'Passwords do not match';
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);
    final isLoading = authState.isLoading;

    ref.listen<AuthState>(
      authNotifierProvider,
          (previous, next) {
        if (next.status == AuthStatus.error &&
            next.errorMessage != null) {
          final message = next.errorMessage!;
          final invalidPin = _isAdminPinError(message);
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  invalidPin
                      ? 'An active Admin PIN issued by ScanAura is required. Get an Admin PIN using the button below.'
                      : message,
                ),
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 6),
                action: invalidPin
                    ? SnackBarAction(
                        label: 'Get Admin PIN',
                        onPressed: _getAdminPin,
                      )
                    : null,
              ),
            );
        }
      },
    );

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 480,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(context),

                    const SizedBox(height: 36),

                    Text(
                      'Create your account',
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      'Start managing your restaurant with ScanAura.',
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium,
                    ),

                    const SizedBox(height: 30),

                    TextFormField(
                      controller: _fullNameController,
                      textCapitalization:
                      TextCapitalization.words,
                      textInputAction:
                      TextInputAction.next,
                      enabled: !isLoading,
                      validator: _validateFullName,
                      decoration: const InputDecoration(
                        labelText: 'Full name',
                        hintText: 'Your full name',
                        prefixIcon: Icon(
                          Icons.person_outline_rounded,
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _emailController,
                      keyboardType:
                      TextInputType.emailAddress,
                      textInputAction:
                      TextInputAction.next,
                      enabled: !isLoading,
                      validator: _validateOptionalEmail,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        hintText: 'you@example.com',
                        prefixIcon: Icon(
                          Icons.email_outlined,
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _mobileController,
                      keyboardType: TextInputType.phone,
                      textInputAction:
                      TextInputAction.next,
                      maxLength: 10,
                      enabled: !isLoading,
                      validator: _validateMobile,
                      decoration: const InputDecoration(
                        labelText: 'Mobile number',
                        hintText: '10-digit mobile number',
                        prefixIcon: Icon(
                          Icons.phone_outlined,
                        ),
                        counterText: '',
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _adminPinController,
                      textCapitalization: TextCapitalization.characters,
                      textInputAction: TextInputAction.next,
                      enabled: !isLoading,
                      validator: _validateAdminPin,
                      maxLength: 6,
                      onChanged: (value) {
                        final normalized = value.toUpperCase().replaceAll(' ', '');
                        if (normalized != value) {
                          _adminPinController.value = TextEditingValue(
                            text: normalized,
                            selection: TextSelection.collapsed(offset: normalized.length),
                          );
                        }
                      },
                      decoration: const InputDecoration(
                        labelText: 'Admin PIN',
                        hintText: 'Enter your Admin PIN',
                        helperText: 'An active Admin PIN issued by ScanAura is required.',
                        prefixIcon: Icon(Icons.key_rounded),
                        counterText: '',
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: isLoading ? null : _getAdminPin,
                        icon: const Icon(Icons.chat_outlined, color: Colors.blue),
                        label: const Text('Get Admin PIN', style: TextStyle(color: Colors.blue)),
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      textInputAction:
                      TextInputAction.next,
                      enabled: !isLoading,
                      validator: _validatePassword,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        hintText: '8–20 characters',
                        prefixIcon: const Icon(
                          Icons.lock_outline_rounded,
                        ),
                        suffixIcon: IconButton(
                          onPressed: isLoading
                              ? null
                              : () {
                            setState(() {
                              _obscurePassword =
                              !_obscurePassword;
                            });
                          },
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons
                                .visibility_off_outlined,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller:
                      _confirmPasswordController,
                      obscureText:
                      _obscureConfirmPassword,
                      textInputAction:
                      TextInputAction.done,
                      enabled: !isLoading,
                      validator:
                      _validateConfirmPassword,
                      onFieldSubmitted: (_) {
                        if (!isLoading) {
                          _register();
                        }
                      },
                      decoration: InputDecoration(
                        labelText: 'Confirm password',
                        prefixIcon: const Icon(
                          Icons.lock_reset_outlined,
                        ),
                        suffixIcon: IconButton(
                          onPressed: isLoading
                              ? null
                              : () {
                            setState(() {
                              _obscureConfirmPassword =
                              !_obscureConfirmPassword;
                            });
                          },
                          icon: Icon(
                            _obscureConfirmPassword
                                ? Icons.visibility_outlined
                                : Icons
                                .visibility_off_outlined,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 28),

                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed:
                        isLoading ? null : _register,
                        child: isLoading
                            ? const SizedBox(
                          width: 22,
                          height: 22,
                          child:
                          CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                            : const Text(
                          'Create Account',
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                const SizedBox(height: 14),

                    Text.rich(
                      TextSpan(
                        text: 'By creating an account, you agree to ScanAura\'s ',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                        children: [
                          TextSpan(
                            text: 'Terms & Conditions',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Theme.of(context).colorScheme.primary,
                              decoration: TextDecoration.underline,
                            ),
                            recognizer: TapGestureRecognizer()
                              ..onTap = () {
                                context.push('/terms-and-conditions');
                              },
                          ),
                          const TextSpan(
                            text: ' and ',
                          ),
                          TextSpan(
                            text: 'Privacy Policy',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Theme.of(context).colorScheme.primary,
                              decoration: TextDecoration.underline,
                            ),
                            recognizer: TapGestureRecognizer()
                              ..onTap = () {
                                context.push('/privacy-policy');
                              },
                          ),
                          const TextSpan(
                            text: '.',
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment:
                      MainAxisAlignment.center,
                      children: [
                        const Text(
                          'Already have an account? ',
                        ),
                        TextButton(
                          onPressed: isLoading
                              ? null
                              : () {
                            context.go('/login');
                          },
                          child: const Text(
                            'Login',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Column(
      children: [
        Image.asset(
          'assets/images/scanaura_logo.png',
          width: 68,
          height: 68,
          fit: BoxFit.contain,
          errorBuilder: (
              context,
              error,
              stackTrace,
              ) {
            return const SizedBox(
              width: 68,
              height: 68,
              child: Icon(
                Icons.qr_code_rounded,
                size: 42,
              ),
            );
          },
        ),

        const SizedBox(
          height: 14,
        ),

        Text(
          'ScanAura',
          style: Theme.of(context)
              .textTheme
              .titleLarge
              ?.copyWith(
            fontWeight:
            FontWeight.w700,
          ),
        ),
      ],
    );
  }
}