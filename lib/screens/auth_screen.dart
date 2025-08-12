import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with TickerProviderStateMixin {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _isLogin = true;
  bool _loading = false;
  bool _obscure = true;
  String? _error;

  late final AnimationController _bgCtrl; // background gradient + blobs
  late final AnimationController _sheenCtrl; // button sheen
  late final AnimationController _enterCtrl; // card scale on first build

  @override
  void initState() {
    super.initState();
    _bgCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat(reverse: true);

    _sheenCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();

    _enterCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();
  }

  @override
  void dispose() {
    _bgCtrl.dispose();
    _sheenCtrl.dispose();
    _enterCtrl.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_isLogin) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _email.text.trim(),
          password: _password.text.trim(),
        );
      } else {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _email.text.trim(),
          password: _password.text.trim(),
        );
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message?.trim().isEmpty == true
          ? 'Authentication failed'
          : e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: AnimatedBuilder(
        animation: _bgCtrl,
        builder: (context, _) {
          final t = _bgCtrl.value;
          // Animate two gradients and cross-fade them
          final g1 = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(const Color(0xFF0EA5E9), const Color(0xFF6366F1), t)!,
              Color.lerp(const Color(0xFF22D3EE), const Color(0xFFA78BFA), t)!,
            ],
          );
          final g2 = LinearGradient(
            begin: Alignment.bottomRight,
            end: Alignment.topLeft,
            colors: [
              Color.lerp(const Color(0xFF10B981), const Color(0xFFF59E0B), t)!,
              Color.lerp(const Color(0xFF34D399), const Color(0xFFFB7185), t)!,
            ],
          );

          return Stack(
            fit: StackFit.expand,
            children: [
              // Animated sky
              Container(decoration: BoxDecoration(gradient: g1)),
              Opacity(
                opacity: 0.45,
                child: Container(decoration: BoxDecoration(gradient: g2)),
              ),

              // Floating blobs (radial gradients) gently moving
              _blob(
                size: 280,
                x: lerpDouble(-60, 40, math.sin(t * math.pi) * .5 + .5)!,
                y: lerpDouble(40, 120, math.cos(t * math.pi) * .5 + .5)!,
                color: const Color(0xFF60A5FA),
              ),
              _blob(
                size: 220,
                x: lerpDouble(280, 200, math.cos(t * 1.3 * math.pi) * .5 + .5)!,
                y: lerpDouble(520, 440, math.sin(t * 1.1 * math.pi) * .5 + .5)!,
                color: const Color(0xFFF472B6),
              ),
              _blob(
                size: 190,
                x: lerpDouble(-20, 60, math.sin(t * 1.7 * math.pi) * .5 + .5)!,
                y: lerpDouble(560, 480, math.cos(t * 1.5 * math.pi) * .5 + .5)!,
                color: const Color(0xFF34D399),
              ),

              // Center card
              Center(
                child: ScaleTransition(
                  scale: CurvedAnimation(
                      parent: _enterCtrl, curve: Curves.easeOutBack),
                  child: _GlassCard(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
                        child: Form(
                          key: _form,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Header logo + title
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: LinearGradient(colors: [
                                        cs.primary,
                                        cs.primary.withOpacity(.65),
                                      ]),
                                      boxShadow: [
                                        BoxShadow(
                                          color: cs.primary.withOpacity(.35),
                                          blurRadius: 24,
                                          offset: const Offset(0, 8),
                                        ),
                                      ],
                                    ),
                                    child: const Icon(Icons.lock_rounded,
                                        color: Colors.white),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    _isLogin
                                        ? 'Welcome back'
                                        : 'Create your account',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),

                              // Segmented toggle
                              _Segmented(
                                isLogin: _isLogin,
                                onChanged: (val) =>
                                    setState(() => _isLogin = val),
                              ),
                              const SizedBox(height: 16),

                              // Fields (animated swap keeps layout buttery)
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 250),
                                switchInCurve: Curves.easeOutCubic,
                                switchOutCurve: Curves.easeInCubic,
                                child: Column(
                                  key: ValueKey(_isLogin),
                                  children: [
                                    _GlowField(
                                      controller: _email,
                                      label: 'Email',
                                      icon: Icons.mail_rounded,
                                      keyboardType: TextInputType.emailAddress,
                                      validator: (v) =>
                                          (v == null || !v.contains('@'))
                                              ? 'Enter a valid email'
                                              : null,
                                    ),
                                    const SizedBox(height: 12),
                                    _GlowField(
                                      controller: _password,
                                      label: 'Password',
                                      icon: Icons.lock_outline_rounded,
                                      obscureText: _obscure,
                                      validator: (v) =>
                                          (v == null || v.length < 6)
                                              ? 'Minimum 6 characters'
                                              : null,
                                      trailing: IconButton(
                                        splashRadius: 18,
                                        onPressed: () => setState(
                                            () => _obscure = !_obscure),
                                        icon: Icon(
                                          _obscure
                                              ? Icons.visibility_rounded
                                              : Icons.visibility_off_rounded,
                                          color: Colors.white70,
                                        ),
                                      ),
                                    ),
                                    if (!_isLogin) ...[
                                      const SizedBox(height: 10),
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          'Use a strong password with letters and numbers',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: Colors.white70,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),

                              const SizedBox(height: 14),

                              // Error banner
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 200),
                                child: _error == null
                                    ? const SizedBox(height: 0)
                                    : Container(
                                        key: const ValueKey('err'),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 10),
                                        decoration: BoxDecoration(
                                          color: Colors.red.withOpacity(.15),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                              color:
                                                  Colors.red.withOpacity(.3)),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.error_outline,
                                                color: Colors.redAccent,
                                                size: 18),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                _error!,
                                                style: const TextStyle(
                                                    color: Colors.redAccent),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                              ),

                              const SizedBox(height: 16),

                              // Primary button with sheen
                              SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: _SheenButton(
                                  controller: _sheenCtrl,
                                  loading: _loading,
                                  label:
                                      _isLogin ? 'Sign In' : 'Create Account',
                                  onPressed: _loading ? null : _submit,
                                ),
                              ),

                              const SizedBox(height: 10),

                              TextButton(
                                onPressed: _loading
                                    ? null
                                    : () =>
                                        setState(() => _isLogin = !_isLogin),
                                child: Text(
                                  _isLogin
                                      ? "Don't have an account? Sign up"
                                      : 'Already have an account? Sign in',
                                  style: const TextStyle(color: Colors.white70),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // Decorative radial blob
  Widget _blob(
      {required double size,
      required double x,
      required double y,
      required Color color}) {
    return Positioned(
      left: x,
      top: y,
      child: IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [color.withOpacity(.35), color.withOpacity(0)],
              stops: const [.0, 1],
            ),
          ),
        ),
      ),
    );
  }
}

/// Frosted glass card shell
class _GlassCard extends StatelessWidget {
  const _GlassCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          margin: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(.10),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withOpacity(.20)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(.15),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Segmented switch for Sign In / Sign Up
class _Segmented extends StatelessWidget {
  const _Segmented({required this.isLogin, required this.onChanged});
  final bool isLogin;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final bg = Colors.white.withOpacity(.14);
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(.2)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                left: isLogin ? 4 : w / 2,
                right: isLogin ? w / 2 : 4,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: Colors.white.withOpacity(.2),
                  ),
                ),
              ),
              Row(
                children: [
                  _segBtn('Sign In',
                      active: isLogin, onTap: () => onChanged(true)),
                  _segBtn('Sign Up',
                      active: !isLogin, onTap: () => onChanged(false)),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Expanded _segBtn(String label,
      {required bool active, required VoidCallback onTap}) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Center(
          child: AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 200),
            style: TextStyle(
              color: active ? Colors.white : Colors.white70,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            ),
            child: Text(label),
          ),
        ),
      ),
    );
  }
}

/// Input with soft glow when focused
class _GlowField extends StatefulWidget {
  const _GlowField({
    required this.controller,
    required this.label,
    required this.icon,
    this.keyboardType,
    this.validator,
    this.obscureText = false,
    this.trailing,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final bool obscureText;
  final Widget? trailing;

  @override
  State<_GlowField> createState() => _GlowFieldState();
}

class _GlowFieldState extends State<_GlowField> {
  final _focus = FocusNode();
  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final focused = _focus.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(.25)),
        boxShadow: focused
            ? [
                BoxShadow(
                  color: Colors.white.withOpacity(.20),
                  blurRadius: 18,
                  spreadRadius: 1,
                ),
              ]
            : [],
        color: Colors.white.withOpacity(.10),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          Icon(widget.icon, color: Colors.white70),
          const SizedBox(width: 8),
          Expanded(
            child: TextFormField(
              focusNode: _focus,
              controller: widget.controller,
              keyboardType: widget.keyboardType,
              obscureText: widget.obscureText,
              validator: widget.validator,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: widget.label,
                labelStyle: const TextStyle(color: Colors.white70),
                border: InputBorder.none,
              ),
            ),
          ),
          if (widget.trailing != null) widget.trailing!,
        ],
      ),
    );
  }
}

/// Primary button with animated sheen
class _SheenButton extends StatelessWidget {
  const _SheenButton({
    required this.controller,
    required this.loading,
    required this.label,
    required this.onPressed,
  });

  final AnimationController controller;
  final bool loading;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final child = loading
        ? const SizedBox(
            width: 22,
            height: 22,
            child:
                CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
          )
        : Text(
            label,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w700),
          );

    final btn = ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: cs.primary.withOpacity(.85),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: onPressed,
      child: child,
    );

    // Sheen effect using ShaderMask; animated diagonal highlight
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final t = controller.value;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (rect) {
            final dx = rect.width * (t * 1.2 - .1); // sweep across
            return LinearGradient(
              begin: Alignment(-1, -1),
              end: Alignment(1, 1),
              colors: [
                Colors.white.withOpacity(.0),
                Colors.white.withOpacity(.25),
                Colors.white.withOpacity(.0),
              ],
              stops: const [0.35, 0.5, 0.65],
              transform: GradientRotation(35 * math.pi / 180),
            ).createShader(
                Rect.fromLTWH(dx - rect.width, 0, rect.width * 2, rect.height));
          },
          child: btn,
        );
      },
    );
  }
}
