import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../cubit/profile_cubit.dart';
import '../cubit/profile_state.dart';
import 'home_screen.dart';
import 'profile_setup_screen.dart';
import '../widgets/hf_ui.dart';

class ProfileGate extends StatefulWidget {
  const ProfileGate({super.key});

  @override
  State<ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<ProfileGate> {
  @override
  void initState() {
    super.initState();

    context.read<ProfileCubit>().loadProfile();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileCubit, ProfileState>(
      builder: (context, state) {
        if (state is ProfileInitial || state is ProfileLoading) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (state is ProfileNotCreated) {
          return const ProfileSetupScreen();
        }

        if (state is ProfileLoaded) {
          return const HomeScreen();
        }

        if (state is ProfileFailure) {
          return Scaffold(
            body: Center(child: HfEmpty(
              icon: Icons.cloud_off_outlined, title: 'Не удалось загрузить профиль',
              message: state.message,
              action: FilledButton(onPressed: () => context.read<ProfileCubit>().loadProfile(), child: const Text('Повторить')),
            )),
          );
        }

        return const SizedBox.shrink();
      },
    );
  }
}