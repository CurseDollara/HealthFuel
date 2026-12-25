import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../cubit/auth_cubit.dart';
import '../repositories/auth_repository.dart';
import '../cubit/auth_state.dart';
import '../widgets/hf_ui.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hidden = true;

  @override
  void dispose() { _email.dispose(); _password.dispose(); super.dispose(); }

  void _login() {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    context.read<AuthCubit>().login(email: _email.text.trim(), password: _password.text);
  }

  @override
  Widget build(BuildContext context) => BlocListener<AuthCubit, AuthState>(
    listener: (context, state) {
      if (state is AuthFailure) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.message)));
    },
    child: Scaffold(
      body: SafeArea(child: Center(child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
        child: Form(key: _form, child: AutofillGroup(child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const HfBrand(),
            const SizedBox(height: 6),
            Text('Дневник питания', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
            if (context.read<AuthRepository>().apiClient.usesLocalSession)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text('Первый вход и регистрация требуют подключения к серверу',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: HfColors.muted)),
              ),
            const SizedBox(height: 32),
            Text('Вход', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 14),
            TextFormField(controller: _email, keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email], textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Электронная почта', prefixIcon: Icon(Icons.mail_outline_rounded)),
              validator: (value) => value == null || value.trim().isEmpty ? 'Введите email' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _password, obscureText: _hidden,
              autofillHints: const [AutofillHints.password], textInputAction: TextInputAction.done,
              decoration: InputDecoration(labelText: 'Пароль', prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(tooltip: _hidden ? 'Показать пароль' : 'Скрыть пароль',
                  icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _hidden = !_hidden))),
              validator: (value) => value == null || value.isEmpty ? 'Введите пароль' : null,
              onFieldSubmitted: (_) { if (context.read<AuthCubit>().state is! AuthLoading) _login(); },
            ),
            const SizedBox(height: 18),
            BlocBuilder<AuthCubit, AuthState>(builder: (context, state) {
              final busy = state is AuthLoading;
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                FilledButton(onPressed: busy ? null : _login,
                  child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Войти')),
                const SizedBox(height: 14),
                OutlinedButton(onPressed: busy ? null : () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const RegisterScreen())),
                  child: const Text('Создать аккаунт')),
              ]);
            }),
          ],
        ))),
      ))),
    ),
  );
}
