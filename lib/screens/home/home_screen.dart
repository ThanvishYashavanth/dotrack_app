import 'package:dotrack_app/providers/auth_provider.dart';
import 'package:dotrack_app/providers/task_provider.dart';
import 'package:dotrack_app/widgets/task_dialog.dart';
import 'package:dotrack_app/widgets/task_tile.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Color primaryGreen = Color(0xFF198754);
const Color darkGreen = Color(0xFF14532D);
const Color lightGreen = Color(0xFFE8F5E9);
const Color pageBackground = Color(0xFFF4FAF5);
const Color mainText = Color(0xFF1F2937);
const Color secondaryText = Color(0xFF6B7280);
const Color borderColor = Color(0xFFE5E7EB);
const Color errorColor = Color(0xFFDC2626);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const String _lastVisitKey = 'dotrack_last_home_visit_ms';
  static const Duration _welcomeInterval = Duration(days: 7);

  bool _showWelcome = false;
  bool _welcomeChecked = false;

  @override
  void initState() {
    super.initState();
    _checkWelcomeVisibility();
  }

  Future<void> _checkWelcomeVisibility() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final now = DateTime.now();
      final lastVisitMilliseconds = preferences.getInt(_lastVisitKey);

      bool shouldShowWelcome = false;

      if (lastVisitMilliseconds == null) {
        shouldShowWelcome = true;
      } else {
        final lastVisit = DateTime.fromMillisecondsSinceEpoch(
          lastVisitMilliseconds,
        );

        final timeSinceLastVisit = now.difference(lastVisit);

        if (timeSinceLastVisit >= _welcomeInterval) {
          shouldShowWelcome = true;
        }
      }

      await preferences.setInt(_lastVisitKey, now.millisecondsSinceEpoch);

      if (!mounted) return;

      setState(() {
        _showWelcome = shouldShowWelcome;
        _welcomeChecked = true;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _showWelcome = false;
        _welcomeChecked = true;
      });
    }
  }

  void _dismissWelcome() {
    if (!_showWelcome) return;

    setState(() {
      _showWelcome = false;
    });
  }

  Future<void> _openAddTask() async {
    final taskProvider = context.read<TaskProvider>();

    await showDialog<void>(
      context: context,
      builder: (_) => TaskDialog(taskProvider: taskProvider),
    );
  }

  Future<void> _logout() async {
    final auth = context.read<AuthProvider>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          'Logout?',
          style: TextStyle(color: mainText, fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Are you sure you want to logout from DoTrack?',
          style: TextStyle(color: secondaryText, height: 1.5),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel', style: TextStyle(color: secondaryText)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: primaryGreen,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final error = await auth.logout();

    if (!mounted || error == null) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(error), backgroundColor: errorColor));
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isDesktop = size.width >= 1000;

    return Scaffold(
      backgroundColor: pageBackground,
      drawer: isDesktop ? null : _buildMobileDrawer(),
      body: SafeArea(
        child: isDesktop
            ? Row(
                children: [
                  SizedBox(width: 260, child: _buildDesktopSidebar()),
                  Expanded(child: _buildMainContent()),
                ],
              )
            : _buildMainContent(showMenuButton: true),
      ),
      floatingActionButton: isDesktop
          ? null
          : FloatingActionButton.extended(
              onPressed: _openAddTask,
              backgroundColor: primaryGreen,
              foregroundColor: Colors.white,
              elevation: 4,
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Add New Task',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
    );
  }

  // Main responsive content. Existing providers remain unchanged.
  Widget _buildMainContent({bool showMenuButton = false}) {
    return Consumer2<AuthProvider, TaskProvider>(
      builder: (context, auth, tasks, child) {
        return LayoutBuilder(
          builder: (context, constraints) {
            double horizontalPadding = 20;

            if (constraints.maxWidth >= 1200) {
              horizontalPadding = 48;
            } else if (constraints.maxWidth >= 700) {
              horizontalPadding = 32;
            }

            return Column(
              children: [
                _buildTopBar(auth, showMenuButton: showMenuButton),
                Expanded(
                  child: RefreshIndicator(
                    color: primaryGreen,
                    onRefresh: () => tasks.refreshTasks(),
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        horizontalPadding,
                        24,
                        horizontalPadding,
                        110,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1180),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Keep the original welcome-card behavior.
                              if (_welcomeChecked && _showWelcome) ...[
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 250),
                                  child: _buildHeroHeader(auth),
                                ),
                                const SizedBox(height: 28),
                              ],
                              _buildTaskSectionHeader(tasks),
                              const SizedBox(height: 20),
                              _buildTaskArea(tasks),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Green branded header on mobile and a compact header on desktop.
  Widget _buildTopBar(AuthProvider auth, {required bool showMenuButton}) {
    if (showMenuButton) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [darkGreen, primaryGreen],
          ),
          borderRadius: BorderRadius.only(
            bottomLeft: Radius.circular(26),
            bottomRight: Radius.circular(26),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Builder(
                  builder: (context) => IconButton(
                    tooltip: 'Menu',
                    onPressed: () {
                      Scaffold.of(context).openDrawer();
                    },
                    icon: const Icon(
                      Icons.menu_rounded,
                      color: Colors.white,
                      size: 27,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                _buildSmallLogo(),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'DoTrack',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Plan it. Track it. Get it done.',
                        style: TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                _buildTopAvatar(auth),
              ],
            ),
            const SizedBox(height: 22),
            Text(
              _getGreeting(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 25,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'Let’s make today productive.',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.82),
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      height: 76,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: Row(
        children: [
          _buildSmallLogo(),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DoTrack',
                  style: TextStyle(
                    color: mainText,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'My Tasks',
                  style: TextStyle(color: secondaryText, fontSize: 12),
                ),
              ],
            ),
          ),
          _buildDesktopTopProfile(auth),
        ],
      ),
    );
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;

    if (hour < 12) {
      return 'Good morning! 👋';
    }

    if (hour < 17) {
      return 'Good afternoon! 👋';
    }

    return 'Good evening! 👋';
  }

  Widget _buildSmallLogo() {
    return Container(
      height: 42,
      width: 42,
      decoration: BoxDecoration(
        color: primaryGreen,
        borderRadius: BorderRadius.circular(13),
      ),
      child: const Icon(Icons.check_rounded, color: Colors.white, size: 27),
    );
  }

  Widget _buildTopAvatar(AuthProvider auth) {
    final email = auth.userEmail ?? '';
    String letter = 'U';

    if (email.isNotEmpty) {
      letter = email[0].toUpperCase();
    }

    return PopupMenuButton<String>(
      tooltip: 'Account',
      offset: const Offset(0, 50),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: (value) {
        if (value == 'logout') {
          _logout();
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          value: 'account',
          enabled: false,
          child: Row(
            children: [
              _avatar(letter, size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  email.isEmpty ? 'Account' : email,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem<String>(
          value: 'logout',
          child: Row(
            children: [
              Icon(Icons.logout_rounded, size: 20, color: errorColor),
              SizedBox(width: 12),
              Text('Logout'),
            ],
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white70, width: 2),
        ),
        child: _avatar(letter, size: 38),
      ),
    );
  }

  Widget _buildDesktopTopProfile(AuthProvider auth) {
    final email = auth.userEmail ?? '';
    String letter = 'U';

    if (email.isNotEmpty) {
      letter = email[0].toUpperCase();
    }

    return Row(
      children: [
        Container(width: 1, height: 30, color: borderColor),
        const SizedBox(width: 16),
        _avatar(letter, size: 40),
        const SizedBox(width: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 180),
          child: Text(
            email.isEmpty ? 'User' : email,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: mainText,
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: 'Logout',
          onPressed: _logout,
          icon: const Icon(
            Icons.logout_rounded,
            size: 21,
            color: secondaryText,
          ),
        ),
      ],
    );
  }

  Widget _avatar(String letter, {required double size}) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: primaryGreen,
        shape: BoxShape.circle,
        border: Border.all(color: lightGreen, width: 2),
      ),
      child: Text(
        letter,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.40,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  // Original welcome card retained, with both dismiss buttons.
  Widget _buildHeroHeader(AuthProvider auth) {
    final email = auth.userEmail ?? '';
    String name = 'there';

    if (email.contains('@')) {
      name = email.split('@').first;
    }

    String displayName = 'there';

    if (name.isNotEmpty) {
      displayName = '${name[0].toUpperCase()}${name.substring(1)}';
    }

    return Container(
      key: const ValueKey<String>('welcome-card'),
      width: double.infinity,
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [darkGreen, primaryGreen, Color(0xFF36A66A)],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: primaryGreen.withValues(alpha: 0.16),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Welcome back 👋',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Dismiss welcome card',
                onPressed: _dismissWelcome,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                icon: const Icon(
                  Icons.close_rounded,
                  color: Colors.white,
                  size: 23,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hello, $displayName!',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.7,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Let’s make today productive.',
                      style: TextStyle(color: Colors.white70, fontSize: 15),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Container(
                height: 64,
                width: 64,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: const Icon(
                  Icons.task_alt_rounded,
                  color: Colors.white,
                  size: 36,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            'Welcome to DoTrack',
            style: TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Create tasks, keep track of your work, and mark them '
            'complete when you are done.',
            style: TextStyle(color: Colors.white70, fontSize: 14, height: 1.4),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _dismissWelcome,
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: Colors.white54),
                ),
              ),
              child: const Text(
                'Got it',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTaskSectionHeader(TaskProvider tasks) {
    String taskCountLabel = 'tasks';

    if (tasks.totalTasks == 1) {
      taskCountLabel = 'task';
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Today’s Tasks',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  color: mainText,
                  letterSpacing: -0.4,
                ),
              ),
              SizedBox(height: 5),
              Text(
                'Stay focused and get things done.',
                style: TextStyle(color: secondaryText, fontSize: 14),
              ),
            ],
          ),
        ),
        if (tasks.totalTasks > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            decoration: BoxDecoration(
              color: lightGreen,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFD0EAD5)),
            ),
            child: Text(
              '${tasks.totalTasks} $taskCountLabel',
              style: const TextStyle(
                color: darkGreen,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildTaskArea(TaskProvider tasks) {
    if (tasks.loading) {
      return _buildLoadingState();
    }

    if (tasks.errorMessage != null) {
      return _buildErrorState(tasks);
    }

    if (tasks.tasks.isEmpty) {
      return _buildEmptyState();
    }

    return Column(
      children: [
        for (int index = 0; index < tasks.tasks.length; index++) ...[
          TaskTile(task: tasks.tasks[index]),
          if (index != tasks.tasks.length - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _buildLoadingState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 70),
      child: const Column(
        children: [
          SizedBox(
            height: 32,
            width: 32,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: primaryGreen,
            ),
          ),
          SizedBox(height: 18),
          Text(
            'Loading your tasks...',
            style: TextStyle(color: secondaryText, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(TaskProvider tasks) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7F7),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Column(
        children: [
          Container(
            height: 58,
            width: 58,
            decoration: BoxDecoration(
              color: const Color(0xFFFEE2E2),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.error_outline_rounded,
              color: errorColor,
              size: 30,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Unable to load tasks',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: mainText,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            tasks.errorMessage ?? 'Something went wrong. Please try again.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: secondaryText),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: tasks.refreshTasks,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try Again'),
            style: OutlinedButton.styleFrom(
              foregroundColor: darkGreen,
              side: const BorderSide(color: primaryGreen),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 42, 24, 42),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: darkGreen.withValues(alpha: 0.035),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            height: 82,
            width: 82,
            decoration: BoxDecoration(
              color: lightGreen,
              borderRadius: BorderRadius.circular(26),
            ),
            child: const Icon(
              Icons.checklist_rounded,
              color: primaryGreen,
              size: 42,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'You’re all clear!',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: mainText,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'No tasks yet. Add your first task and\nstart getting things done.',
            textAlign: TextAlign.center,
            style: TextStyle(color: secondaryText, height: 1.5, fontSize: 14),
          ),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: _openAddTask,
            icon: const Icon(Icons.add_rounded),
            label: const Text(
              'Create your first task',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: primaryGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopSidebar() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: borderColor)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 28),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Row(
              children: [
                _buildSmallLogo(),
                const SizedBox(width: 12),
                const Text(
                  'DoTrack',
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    color: mainText,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Plan it. Track it. Get it done.',
                style: TextStyle(color: secondaryText, fontSize: 11),
              ),
            ),
          ),
          const SizedBox(height: 42),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: lightGreen,
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Row(
                children: [
                  Icon(Icons.task_alt_rounded, color: primaryGreen),
                  SizedBox(width: 12),
                  Text(
                    'My Tasks',
                    style: TextStyle(
                      color: darkGreen,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 22),
            child: Consumer<AuthProvider>(
              builder: (context, auth, child) {
                final email = auth.userEmail ?? '';
                String letter = 'U';

                if (email.isNotEmpty) {
                  letter = email[0].toUpperCase();
                }

                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: _logout,
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: pageBackground,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        _avatar(letter, size: 42),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Account',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: secondaryText,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                email.isEmpty ? 'User' : email,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: mainText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.logout_rounded,
                          size: 19,
                          color: secondaryText,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileDrawer() {
    return Drawer(
      width: 290,
      backgroundColor: Colors.white,
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  _buildSmallLogo(),
                  const SizedBox(width: 13),
                  const Text(
                    'DoTrack',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: mainText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Plan it. Track it. Get it done.',
                  style: TextStyle(color: secondaryText, fontSize: 11),
                ),
              ),
            ),
            const SizedBox(height: 35),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
                decoration: BoxDecoration(
                  color: lightGreen,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.task_alt_rounded, color: primaryGreen),
                    SizedBox(width: 12),
                    Text(
                      'My Tasks',
                      style: TextStyle(
                        color: darkGreen,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(14),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
                leading: const Icon(Icons.logout_rounded, color: errorColor),
                title: const Text(
                  'Logout',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _logout();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
