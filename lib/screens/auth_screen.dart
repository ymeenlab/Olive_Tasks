import 'package:flutter/material.dart';

import '../models/user_model.dart';
import '../services/api_service.dart';
import '../services/sync_service.dart';
import '../theme/app_theme.dart';
import '../widgets/server_dialog.dart';
import 'validators.dart';

class AuthScreen extends StatelessWidget {
  const AuthScreen({super.key, required this.sync, required this.onSignedIn});

  final SyncService sync;
  final ValueChanged<AppUser> onSignedIn;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Olive Tasks'),
          actions: [
            IconButton(
              tooltip: 'Server address',
              icon: const Icon(Icons.dns_outlined),
              onPressed: () => showServerDialog(context, sync),
            ),
          ],
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: AppColors.sand,
            indicatorColor: Colors.white,
            tabs: [Tab(text: 'Login'), Tab(text: 'Sign up')],
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: TabBarView(
              children: [
                _AuthForm(isSignup: false, sync: sync, onSignedIn: onSignedIn),
                _AuthForm(isSignup: true, sync: sync, onSignedIn: onSignedIn),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AuthForm extends StatefulWidget {
  const _AuthForm({required this.isSignup, required this.sync, required this.onSignedIn});

  final bool isSignup;
  final SyncService sync;
  final ValueChanged<AppUser> onSignedIn;

  @override
  State<_AuthForm> createState() => _AuthFormState();
}

class _AuthFormState extends State<_AuthForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _hidden = true;
  String? _error;

  @override
  void dispose() {
    for (final controller in [_name, _email, _password, _confirm]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final email = _email.text.trim().toLowerCase();
      final user = widget.isSignup
          ? await widget.sync.signup(_name.text.trim(), email, _password.text)
          : await widget.sync.login(email, _password.text);
      if (mounted) widget.onSignedIn(user);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      debugPrint('Sign-in failed: $error');
      if (mounted) setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.isSignup ? 'Create your account' : 'Welcome back',
              style: Theme.of(context).textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            if (widget.isSignup) ...[
              TextFormField(
                controller: _name,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Full name'),
                validator: Validators.name,
              ),
              gap,
            ],
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Email'),
              validator: Validators.email,
            ),
            gap,
            TextFormField(
              controller: _password,
              obscureText: _hidden,
              decoration: InputDecoration(
                labelText: 'Password',
                suffixIcon: IconButton(
                  icon: Icon(_hidden ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => _hidden = !_hidden),
                ),
              ),
              validator: widget.isSignup
                  ? Validators.password
                  : (value) => (value?.isEmpty ?? true) ? 'Enter your password' : null,
              onFieldSubmitted: (_) {
                if (!widget.isSignup) _submit();
              },
            ),
            if (widget.isSignup) ...[
              gap,
              TextFormField(
                controller: _confirm,
                obscureText: _hidden,
                decoration: const InputDecoration(labelText: 'Confirm password'),
                validator: (value) => Validators.confirm(value, _password.text),
                onFieldSubmitted: (_) => _submit(),
              ),
            ],
            if (_error != null) ...[
              gap,
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_busy ? 'Please wait…' : (widget.isSignup ? 'Sign up' : 'Log in')),
            ),
          ],
        ),
      ),
    );
  }
}
