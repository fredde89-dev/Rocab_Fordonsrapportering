import 'package:flutter/material.dart';

import 'api_service.dart';
import 'models/app_user.dart';
import 'screens/dashboard_screen.dart';
import 'widgets/app_branding.dart';

void main() {
  runApp(const FordonsApp());
}

class FordonsApp extends StatelessWidget {
  const FordonsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Fordonsrapportering',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0B0B0B),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color.fromARGB(255, 255, 106, 0),
          brightness: Brightness.dark,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF101010),
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: const Color(0xFF171717),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF141414),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFF2A2A2A)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFF2A2A2A)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color.fromARGB(255, 255, 106, 0)),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color.fromARGB(255, 255, 106, 0),
            foregroundColor: Colors.black,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: Colors.white12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          ),
        ),
        useMaterial3: true,
      ),
      home: const StartupScreen(),
    );
  }
}

class StartupScreen extends StatefulWidget {
  const StartupScreen({super.key});

  @override
  State<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends State<StartupScreen> {
  late Future<_StartupResult> startupFuture;

  @override
  void initState() {
    super.initState();
    startupFuture = _loadStartup();
  }

  Future<_StartupResult> _loadStartup() async {
    final keepSignedIn = await ApiService.shouldKeepSignedIn();
    if (!keepSignedIn) {
      return const _StartupResult.loggedOut();
    }

    final token = await ApiService.getSavedToken();
    if (token == null || token.isEmpty) {
      return const _StartupResult.loggedOut();
    }

    try {
      final user = await ApiService.getCurrentUser(token);
      return _StartupResult.loggedIn(token, user);
    } catch (_) {
      await ApiService.clearSavedToken();
      return const _StartupResult.loggedOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_StartupResult>(
      future: startupFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final data = snapshot.data;
        if (data == null || data.token == null || data.user == null) {
          return const LoginScreen();
        }

        return DashboardScreen(
          token: data.token!,
          currentUser: data.user!,
        );
      },
    );
  }
}

class _StartupResult {
  final String? token;
  final AppUser? user;

  const _StartupResult._({this.token, this.user});

  const _StartupResult.loggedOut() : this._();

  const _StartupResult.loggedIn(String token, AppUser user)
      : this._(token: token, user: user);
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  String error = '';
  bool isLoading = false;
  bool rememberEmail = true;
  bool keepSignedIn = true;
  bool showPassword = false;

  @override
  void initState() {
    super.initState();
    _loadSavedLoginState();
  }

  Future<void> _loadSavedLoginState() async {
    final savedEmail = await ApiService.getSavedEmail();
    final savedKeepSignedIn = await ApiService.shouldKeepSignedIn();
    if (!mounted) return;
    setState(() {
      emailController.text = savedEmail ?? '';
      rememberEmail = (savedEmail ?? '').isNotEmpty;
      keepSignedIn = savedKeepSignedIn || savedEmail != null;
    });
  }

  Future<void> handleLogin() async {
    setState(() {
      isLoading = true;
      error = '';
    });

    try {
      final data = await ApiService.login(
        emailController.text.trim(),
        passwordController.text.trim(),
      );

      if (!mounted) return;

      final token = data['token']?.toString();
      if (token == null || token.isEmpty) {
        throw Exception('Ingen token från servern');
      }

      await ApiService.saveLoginPreferences(
        email: emailController.text.trim(),
        rememberEmail: rememberEmail,
        keepSignedIn: keepSignedIn,
      );

      if (keepSignedIn) {
        await ApiService.saveToken(token);
      } else {
        await ApiService.clearSavedToken();
      }

      final rawUser = data['user'];
      final user = rawUser is Map<String, dynamic>
          ? AppUser.fromJson(rawUser)
          : await ApiService.getCurrentUser(token);

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => DashboardScreen(
            token: token,
            currentUser: user,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isCompactMobile = width < 430;
    final formWidth = width > 900 ? 470.0 : isCompactMobile ? width - 20 : 420.0;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF060606), Color(0xFF121212), Color(0xFF1D0D04)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.08,
                  child: Image.asset(
                    BrandAssets.poster,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
            Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: isCompactMobile ? 10 : 20, vertical: isCompactMobile ? 14 : 20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: formWidth),
                  child: Container(
                    padding: EdgeInsets.all(isCompactMobile ? 16 : 24),
                    decoration: BoxDecoration(
                      color: const Color(0x99101010),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: Colors.white12),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x33000000),
                          blurRadius: 30,
                          offset: Offset(0, 16),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        BrandLogo(size: isCompactMobile ? 112 : 132, showBorder: true, radius: 0.16),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'Fordonsrapportering',
                              textAlign: TextAlign.center,
                              softWrap: false,
                              style: TextStyle(
                                fontSize: isCompactMobile ? 22 : 30,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'By ROCAB',
                          style: TextStyle(
                            color: Color.fromARGB(255, 255, 106, 0),
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                          ),
                        ),
                        SizedBox(height: isCompactMobile ? 10 : 12),
                        Text(
                          'Logga in för att rapportera fel, följa verkstad och hålla ordning på fordonsflottan.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white70,
                            height: 1.4,
                            fontSize: isCompactMobile ? 14 : 16,
                          ),
                        ),
                        const SizedBox(height: 24),
                        TextField(
                          controller: emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'E-post',
                            prefixIcon: Icon(Icons.mail_outline),
                          ),
                          onSubmitted: (_) => handleLogin(),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: passwordController,
                          obscureText: !showPassword,
                          decoration: InputDecoration(
                            labelText: 'Lösenord',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              onPressed: () => setState(() => showPassword = !showPassword),
                              icon: Icon(showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                              tooltip: showPassword ? 'Dölj lösenord' : 'Visa lösenord',
                            ),
                          ),
                          onSubmitted: (_) => handleLogin(),
                        ),
                        const SizedBox(height: 10),
                        CheckboxListTile(
                          value: rememberEmail,
                          onChanged: (value) => setState(() => rememberEmail = value ?? false),
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: const Text('Kom ihåg e-post på enheten', style: TextStyle(fontSize: 14)),
                        ),
                        CheckboxListTile(
                          value: keepSignedIn,
                          onChanged: (value) => setState(() => keepSignedIn = value ?? false),
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: const Text('Fortsätt vara inloggad på enheten', style: TextStyle(fontSize: 14)),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: isLoading ? null : handleLogin,
                            child: isLoading
                                ? const SizedBox(
                                    height: 22,
                                    width: 22,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Text(
                                    'Logga in',
                                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                                  ),
                          ),
                        ),
                        if (error.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text(
                            error,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.redAccent),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
