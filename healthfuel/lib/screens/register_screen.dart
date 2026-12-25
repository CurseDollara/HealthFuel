import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';
import '../widgets/hf_ui.dart';
import '../api/registration_password.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hidden = true;

  @override
  void dispose() { _email.dispose(); _password.dispose(); super.dispose(); }

  void _register() {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    context.read<AuthCubit>().register(email: _email.text.trim(), password: _password.text);
  }

  @override
  Widget build(BuildContext context) => BlocListener<AuthCubit, AuthState>(
    listener: (context, state) {
      if (state is AuthFailure) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.message)));
      if (state is AuthAuthenticated) Navigator.popUntil(context, (route) => route.isFirst);
    },
    child: Scaffold(
      appBar: AppBar(title: const Text('Регистрация')),
      body: SafeArea(child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
        child: Form(key: _form, child: AutofillGroup(child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const HfBrand(),
            const SizedBox(height: 24),
            Text('Создать аккаунт', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 16),
            TextFormField(controller: _email, keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next, autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: 'Электронная почта', prefixIcon: Icon(Icons.mail_outline_rounded)),
              validator: (value) => value == null || value.trim().isEmpty ? 'Введите email' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _password, obscureText: _hidden,
              textInputAction: TextInputAction.done, autofillHints: const [AutofillHints.newPassword],
              decoration: InputDecoration(labelText: 'Пароль', prefixIcon: const Icon(Icons.lock_outline_rounded),
                helperText: registrationPasswordHint, helperMaxLines: 4,
                errorMaxLines: 3,
                suffixIcon: IconButton(tooltip: _hidden ? 'Показать пароль' : 'Скрыть пароль',
                  icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  onPressed: () => setState(() => _hidden = !_hidden))),
              validator: validateRegistrationPassword,
              onFieldSubmitted: (_) { if (context.read<AuthCubit>().state is! AuthLoading) _register(); },
            ),
            const SizedBox(height: 20),
            BlocBuilder<AuthCubit, AuthState>(builder: (context, state) {
              final busy = state is AuthLoading;
              return FilledButton(onPressed: busy ? null : _register,
                child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Зарегистрироваться'));
            }),
          ],
        ))),
      )),
    ),
  );
}
