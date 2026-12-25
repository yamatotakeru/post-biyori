import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/home_shell.dart';
import 'services/letter_repository.dart';
import 'theme/pop_theme.dart';
import 'widgets/web_phone_frame.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
  }
  runApp(const PostBiyoriApp());
}

class PostBiyoriApp extends StatefulWidget {
  const PostBiyoriApp({
    super.key,
    this.repository,
  });

  final LetterRepository? repository;

  @override
  State<PostBiyoriApp> createState() => _PostBiyoriAppState();
}

class _PostBiyoriAppState extends State<PostBiyoriApp> {
  late final LetterRepository _repository;
  PopThemeId _themeId = PopThemeId.sunny;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? LetterRepository();
    _loadInitialTheme();
  }

  Future<void> _loadInitialTheme() async {
    final saved = await _repository.loadTheme();
    if (mounted) {
      setState(() => _themeId = saved);
    }
  }

  Future<void> _handleThemeChanged(PopThemeId next) async {
    setState(() => _themeId = next);
    await _repository.saveTheme(next);
  }

  @override
  Widget build(BuildContext context) {
    final spec = kPopThemes[_themeId]!;
    return WebPhoneFrame(
      theme: spec,
      child: MaterialApp(
        title: 'ポスト日和',
        debugShowCheckedModeBanner: false,
        theme: spec.toMaterialTheme(),
        builder: WebPhoneFrame.constrainMediaQuery,
        home: HomeShell(
          repository: _repository,
          themeId: _themeId,
          onThemeChanged: _handleThemeChanged,
        ),
      ),
    );
  }
}
