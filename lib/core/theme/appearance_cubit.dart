import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The appearance choice: System, Dark or Light, as a [ThemeMode]. Dark
/// until a choice is made (B30). B31 lets the user pick and keeps the pick
/// on the device.
class AppearanceCubit extends Cubit<ThemeMode> {
  AppearanceCubit() : super(ThemeMode.dark);
}
