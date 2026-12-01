import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/providers/core_providers.dart';
import 'core/services/vtop/captcha_solver.dart';

part 'init_dependencies.main.dart';

/// Prepares everything before first frame and returns initialized ProviderContainer.
Future<ProviderContainer> initDependencies() => _initDependencies();
