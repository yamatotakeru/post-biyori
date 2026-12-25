import 'dart:math' as math;
import 'package:confetti/confetti.dart';
import 'package:material_ui/material_ui.dart';

import '../config/app_info.dart';
import '../models/letter.dart';
import '../services/letter_repository.dart';
import '../template/app_about_screen.dart';
import '../theme/pop_theme.dart';
import '../widgets/mailbox_illustration.dart';
import 'letter_detail_sheet.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.repository,
    required this.themeId,
    required this.onThemeChanged,
  });

  final LetterRepository repository;
  final PopThemeId themeId;
  final ValueChanged<PopThemeId> onThemeChanged;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _genres = ['すべて', 'ほっこり', 'シュール', 'ふしぎ', 'ミニゲーム'];

  late final ConfettiController _confetti;

  int _tabIndex = 0;
  String _selectedGenre = 'すべて';
  bool _loading = true;

  List<Letter> _letters = const [];
  Set<String> _readIds = {};
  Map<String, Letter> _favorites = {};
  String? _mailboxLetterId;

  PopThemeSpec get _theme => kPopThemes[widget.themeId]!;

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(milliseconds: 950));
    _bootstrap();
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final letters = await widget.repository.loadLocalLetters();
    final readIds = await widget.repository.loadReadIds();
    final favorites = await widget.repository.loadSavedFavorites();
    final remoteUrl = await widget.repository.loadRemoteUrl();

    if (!mounted) return;
    setState(() {
      _letters = letters;
      _readIds = readIds;
      _favorites = favorites;
      _mailboxLetterId = letters.isNotEmpty ? letters.first.id : null;
      _loading = false;
    });

    if (remoteUrl.isNotEmpty) {
      await _syncRemote();
    }
  }

  Future<void> _syncRemote({bool showFeedback = false}) async {
    final result = await widget.repository.syncRemoteCatalog();
    if (!mounted) return;
    setState(() {
      _letters = result.letters;
      final hasCurrent = _letters.any((l) => l.id == _mailboxLetterId);
      if (!hasCurrent) {
        _mailboxLetterId = _letters.isNotEmpty ? _letters.first.id : null;
      }
    });
    if (showFeedback) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message)),
      );
    }
  }

  Letter? get _mailboxLetter {
    if (_letters.isEmpty) return null;
    for (final l in _letters) {
      if (l.id == _mailboxLetterId) return l;
    }
    return _letters.first;
  }

  int get _unreadCount =>
      _letters.where((l) => !_readIds.contains(l.id)).length;

  Future<void> _openLetter(Letter letter) async {
    var targetLetter = letter;

    // On-demand individual package download when catalog holds only summary metadata
    if (targetLetter.needsDownload) {
      if (!mounted) return;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierColor: const Color(0x661E1B2E),
        builder: (_) => Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
            decoration: BoxDecoration(
              color: _theme.cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _theme.border, width: 2.2),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: _theme.primary),
                const SizedBox(height: 12),
                Text(
                  'お手紙をダウンロード中…',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: _theme.ink,
                    decoration: TextDecoration.none,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      final fetchResult =
          await widget.repository.fetchLetterDetail(targetLetter);
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();

      if (!fetchResult.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              fetchResult.message ?? 'ダウンロードできませんでした',
            ),
          ),
        );
        return;
      }

      targetLetter = fetchResult.letter;
      setState(() {
        _letters = _letters
            .map((item) => item.id == targetLetter.id ? targetLetter : item)
            .toList();
      });
    }

    final wasUnread = !_readIds.contains(targetLetter.id);
    if (wasUnread) {
      setState(() {
        _readIds = {..._readIds, targetLetter.id};
      });
      await widget.repository.saveReadIds(_readIds);
      _confetti.play();
    }

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierColor: const Color(0x8C1E1B2E),
      builder: (_) => LetterDetailSheet(
        letter: targetLetter,
        theme: _theme,
        isFavorite: _favorites.containsKey(targetLetter.id),
        onToggleFavorite: () => _toggleFavorite(targetLetter),
      ),
    );
  }

  Future<void> _toggleFavorite(Letter letter) async {
    final updated = Map<String, Letter>.from(_favorites);
    if (updated.containsKey(letter.id)) {
      updated.remove(letter.id);
    } else {
      updated[letter.id] = letter;
    }
    setState(() {
      _favorites = updated;
    });
    await widget.repository.saveFavoritesMap(updated);
  }

  Future<void> _openAboutScreen() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AppAboutScreen(
          config: kPostBiyoriInfo,
          theme: _theme,
        ),
      ),
    );
  }

  Future<void> _openSettingsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final t = kPopThemes[widget.themeId]!;
            return Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              decoration: BoxDecoration(
                color: t.cardBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                border: Border.all(color: t.border, width: t.borderWidth),
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 5,
                        decoration: BoxDecoration(
                          color: t.border.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '🎨 メニュー・テーマ設定',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: t.ink,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'ポップ配色テーマ',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: t.subInk,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final spec in kPopThemes.values) ...[
                      GestureDetector(
                        onTap: () {
                          widget.onThemeChanged(spec.id);
                          setSheetState(() {});
                        },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: widget.themeId == spec.id
                                ? spec.secondary.withValues(alpha: 0.45)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: widget.themeId == spec.id
                                  ? spec.primary
                                  : t.border.withValues(alpha: 0.35),
                              width: widget.themeId == spec.id ? 2.5 : 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      spec.name,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w900,
                                        color: t.ink,
                                      ),
                                    ),
                                    Text(
                                      spec.description,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: t.subInk,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Row(
                                children: [
                                  for (final c in spec.swatches)
                                    Container(
                                      width: 14,
                                      height: 14,
                                      margin: const EdgeInsets.only(left: 4),
                                      decoration: BoxDecoration(
                                        color: c,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.black26,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: t.primary,
                          foregroundColor: t.primaryText,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(color: t.border, width: 2),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                        onPressed: () async {
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          await _syncRemote(showFeedback: true);
                        },
                        child: const Text(
                          '🔄 いま新しいお手紙を確認する',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: t.cardBg,
                          foregroundColor: t.ink,
                          side: BorderSide(color: t.border, width: 2),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () async {
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          await _openAboutScreen();
                        },
                        child: const Text(
                          '📖 このアプリについて・クレジット・ライセンス',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = _theme;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: t.backgroundGradient),
        child: SafeArea(
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Column(
                children: [
                  _buildHeader(t),
                  Expanded(
                    child: _loading
                        ? Center(
                            child: CircularProgressIndicator(color: t.primary),
                          )
                        : IndexedStack(
                            index: _tabIndex,
                            children: [
                              _buildMailboxTab(t),
                              _buildArchiveTab(t),
                              _buildFavoritesTab(t),
                            ],
                          ),
                  ),
                  _buildBottomNav(t),
                ],
              ),
              IgnorePointer(
                child: ConfettiWidget(
                  confettiController: _confetti,
                  blastDirection: math.pi / 2,
                  blastDirectionality: BlastDirectionality.explosive,
                  shouldLoop: false,
                  numberOfParticles: 28,
                  colors: const [
                    Color(0xFFFF6B57),
                    Color(0xFFFFD95A),
                    Color(0xFF4CC9B0),
                    Color(0xFF5C9BFF),
                    Color(0xFFFF85A1),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(PopThemeSpec t) {
    final now = DateTime.now();
    const weekdays = ['月', '火', '水', '木', '金', '土', '日'];
    final todayLabel =
        '${now.month}月${now.day}日(${weekdays[now.weekday - 1]}) のひとやすみ';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: t.secondary,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.border, width: t.borderWidth),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(11.5),
              child: Image.asset(
                'assets/branding/app_icon_512.png',
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ポスト日和',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    color: t.ink,
                    height: 1.15,
                  ),
                ),
                Text(
                  todayLabel,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: t.subInk,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _unreadCount > 0 ? t.primary : t.cardBg,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: t.border, width: 2),
            ),
            child: Text(
              _unreadCount > 0 ? '✨ 新着 $_unreadCount通' : '☕ ひとやすみ中',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w900,
                color: _unreadCount > 0 ? t.primaryText : t.subInk,
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _openSettingsSheet,
            child: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: t.cardBg,
                shape: BoxShape.circle,
                border: Border.all(color: t.border, width: 2),
              ),
              child: const Text('🎨', style: TextStyle(fontSize: 16)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMailboxTab(PopThemeSpec t) {
    final current = _mailboxLetter;
    final hasUnread = current != null && !_readIds.contains(current.id);

    return RefreshIndicator(
      color: t.primary,
      onRefresh: () => _syncRemote(showFeedback: true),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
        child: Column(
          children: [
            // Speech Bubble Banner
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: t.cardBg,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: t.border, width: t.borderWidth),
                boxShadow: t.cardShadow,
              ),
              child: hasUnread
                  ? Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: current.envelopeColor,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: t.border, width: 1.5),
                          ),
                          child: Text(
                            '${current.stampIcon} ${current.genre} のお手紙がとどいたよ！',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                              color: t.ink,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '「${current.title}」',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: t.ink,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        Text(
                          'きょうのお手紙は開封ずみ！',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: t.ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'また次の便がとどくのをお楽しみに♪',
                          style: TextStyle(
                            fontSize: 12,
                            color: t.subInk,
                          ),
                        ),
                      ],
                    ),
            ),

            const SizedBox(height: 12),

            // Interactive Mailbox Tap Stage
            GestureDetector(
              onTap: current == null ? null : () => _openLetter(current),
              child: Column(
                children: [
                  MailboxIllustration(
                    theme: t,
                    hasUnread: hasUnread,
                    letter: current,
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      color: hasUnread ? t.primary : t.secondary,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: t.border, width: t.borderWidth),
                      boxShadow: t.buttonShadow,
                    ),
                    child: Text(
                      hasUnread
                          ? '📬 ポストを開けて読む！'
                          : '📖 きょうの手紙をもういちど読む',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                        color: hasUnread ? t.primaryText : t.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 22),

            // Calm entry to Concept, Credits & Open-Source Licenses
            GestureDetector(
              onTap: _openAboutScreen,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: t.cardBg.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: t.border.withValues(alpha: 0.5),
                    width: 1.8,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('📖', style: TextStyle(fontSize: 14)),
                    const SizedBox(width: 6),
                    Text(
                      '${kPostBiyoriInfo.appName}について・クレジット ›',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: t.subInk,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildArchiveTab(PopThemeSpec t) {
    final filtered = _selectedGenre == 'すべて'
        ? _letters
        : _letters.where((l) => l.genre == _selectedGenre).toList();

    return Column(
      children: [
        // Genre Filter Chips
        SizedBox(
          height: 44,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                for (int idx = 0; idx < _genres.length; idx++) ...[
                  if (idx > 0) const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => setState(() => _selectedGenre = _genres[idx]),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _selectedGenre == _genres[idx]
                            ? t.primary
                            : t.cardBg,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: t.border, width: 2),
                      ),
                      child: Text(
                        _genres[idx],
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: _selectedGenre == _genres[idx]
                              ? t.primaryText
                              : t.ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
            itemCount: filtered.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, idx) {
              final l = filtered[idx];
              final isUnread = !_readIds.contains(l.id);
              final isFav = _favorites.containsKey(l.id);

              return GestureDetector(
                onTap: () => _openLetter(l),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: t.cardBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: t.border, width: t.borderWidth),
                    boxShadow: t.cardShadow,
                  ),
                  child: Row(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 56,
                            height: 48,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: l.envelopeColor,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: t.border, width: 2),
                            ),
                            child: Text(
                              l.stampIcon,
                              style: const TextStyle(fontSize: 22),
                            ),
                          ),
                          if (isUnread)
                            Positioned(
                              top: -7,
                              left: -7,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: t.primary,
                                  borderRadius: BorderRadius.circular(99),
                                  border:
                                      Border.all(color: t.border, width: 1.5),
                                ),
                                child: Text(
                                  'NEW',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w900,
                                    color: t.primaryText,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: l.envelopeColor,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    l.genre,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: t.ink,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  l.displayDate,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: t.subInk,
                                  ),
                                ),
                                if (l.needsDownload) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: t.secondary,
                                      borderRadius: BorderRadius.circular(99),
                                      border: Border.all(
                                        color: t.border,
                                        width: 1.2,
                                      ),
                                    ),
                                    child: Text(
                                      '☁️ ${l.sizeKb}KB',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w900,
                                        color: t.ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              l.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w900,
                                color: t.ink,
                              ),
                            ),
                            Text(
                              l.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: t.subInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isFav ? '⭐' : '›',
                        style: TextStyle(
                          fontSize: isFav ? 18 : 22,
                          color: t.subInk,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFavoritesTab(PopThemeSpec t) {
    final favList = _favorites.values.toList()
      ..sort((a, b) => '${b.date}_${b.id}'.compareTo('${a.date}_${a.id}'));
    final totalKb = favList.fold<int>(0, (sum, l) => sum + l.sizeKb);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: t.secondary,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: t.border, width: t.borderWidth),
            boxShadow: t.cardShadow,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '⭐ たからばこ（端末内に永続保存）',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: t.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'オフラインでもずっと見返せます',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: t.ink.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${favList.length} 通',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: t.ink,
                    ),
                  ),
                  Text(
                    '$totalKb KB',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: t.ink,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (favList.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: t.cardBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: t.border, width: 2),
            ),
            child: Column(
              children: [
                const Text('📦', style: TextStyle(fontSize: 38)),
                const SizedBox(height: 8),
                Text(
                  'まだたからばこは空っぽです',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: t.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '気に入った手紙を開いて「とっておく」スタンプを押すと、本文やミニゲームごとスマホに永続保存されます！',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: t.subInk,
                  ),
                ),
              ],
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: favList.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.96,
            ),
            itemBuilder: (_, idx) {
              final l = favList[idx];
              return GestureDetector(
                onTap: () => _openLetter(l),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: l.envelopeColor,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: t.border, width: t.borderWidth),
                    boxShadow: t.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: t.border, width: 1.6),
                            ),
                            child: Text(
                              l.stampIcon,
                              style: const TextStyle(fontSize: 19),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              '保存済',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: t.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              height: 1.3,
                              color: t.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${l.displayDate}・${l.sizeKb}KB',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: t.ink.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildBottomNav(PopThemeSpec t) {
    final items = [
      (icon: '📮', label: 'ポスト', badge: 0),
      (icon: '💌', label: 'とどいた', badge: _unreadCount),
      (icon: '⭐', label: 'たからばこ', badge: _favorites.length),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: t.navBg,
        border: Border(top: BorderSide(color: t.border, width: 2.2)),
      ),
      child: Row(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _tabIndex = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: _tabIndex == i ? t.secondary : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _tabIndex == i ? t.border : Colors.transparent,
                      width: 2,
                    ),
                    boxShadow: _tabIndex == i ? t.cardShadow : const [],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            items[i].icon,
                            style: const TextStyle(fontSize: 18),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            items[i].label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              color: _tabIndex == i ? t.ink : t.subInk,
                            ),
                          ),
                        ],
                      ),
                      if (items[i].badge > 0)
                        Positioned(
                          top: -4,
                          right: 14,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: t.primary,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              '${items[i].badge}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: t.primaryText,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (i < items.length - 1) const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}
