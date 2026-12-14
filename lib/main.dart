import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:local_auth/local_auth.dart';

import 'data/reminders.dart';
import 'data/store.dart';
import 'ui/academic.dart';
import 'ui/common.dart';
import 'ui/planner.dart';
import 'ui/settings.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Startup());
}

class Startup extends StatefulWidget {
  const Startup({super.key});
  @override
  State<Startup> createState() => _StartupState();
}

class _StartupState extends State<Startup> {
  late Future<CampusStore> loading = CampusStore.open();
  final reminders = Reminders();
  late final Future<void> reminderSetup = reminders.init().catchError(
    (Object _) {},
  );
  CampusStore? store;

  @override
  Widget build(BuildContext c) => FutureBuilder(
    future: loading,
    builder: (context, snapshot) {
      final data = snapshot.data;
      if (data != null) {
        if (!identical(store, data)) {
          store = data;
          unawaited(
            reminderSetup.then((_) {
              data.notificationPermission = reminders.permission;
              data.onSaved = () => reminders.reschedule(data);
              reminders.reschedule(data);
            }),
          );
        }
        return CampusApp(store: data, reminders: reminders);
      }
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('fa'),
        supportedLocales: const [Locale('fa')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: campusTheme(false, true),
        home: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CampusLogo(size: 120),
                const SizedBox(height: 12),
                const Text(
                  'کمپس‌لایف',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
                ),
                const Text('CampusLife'),
                const SizedBox(height: 25),
                if (snapshot.hasError)
                  OutlinedButton(
                    onPressed: () =>
                        setState(() => loading = CampusStore.open()),
                    child: const Text('تلاش دوباره'),
                  )
                else
                  const CircularProgressIndicator(),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class CampusApp extends StatelessWidget {
  const CampusApp({required this.store, required this.reminders, super.key});
  final CampusStore store;
  final Reminders reminders;

  @override
  Widget build(BuildContext context) => CampusScope(
    store: store,
    child: AnimatedBuilder(
      animation: store,
      builder: (_, _) {
        return MaterialApp(
          title: '403106498',
          debugShowCheckedModeBanner: false,
          locale: Locale(store.fa ? 'fa' : 'en'),
          supportedLocales: const [Locale('fa'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: campusTheme(false, store.fa),
          darkTheme: campusTheme(true, store.fa),
          themeMode: switch (store.settings['theme']) {
            'dark' => ThemeMode.dark,
            'system' => ThemeMode.system,
            _ => ThemeMode.light,
          },
          builder: (c, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: Theme.of(c).brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark,
            child: child ?? const SizedBox.shrink(),
          ),
          home: CampusHome(reminders: reminders),
        );
      },
    ),
  );
}

class CampusLogo extends StatelessWidget {
  const CampusLogo({this.size = 100, super.key});
  final double size;
  @override
  Widget build(BuildContext c) => ClipRRect(
    borderRadius: BorderRadius.circular(22),
    child: Image.asset(
      'assets/CampusLife_Logo.png',
      width: size,
      height: size,
      fit: BoxFit.cover,
    ),
  );
}

class CampusHome extends StatefulWidget {
  const CampusHome({required this.reminders, super.key});
  final Reminders reminders;
  @override
  State<CampusHome> createState() => _CampusHomeState();
}

class _CampusHomeState extends State<CampusHome> {
  int tab = 0;
  bool? locked;
  bool authBusy = false;
  bool authError = false;

  Future<void> unlock(BuildContext c) async {
    if (authBusy) return;
    setState(() => authBusy = true);
    try {
      final useBio = c.campus.settings['lock'] == 'bio';
      final ok = await LocalAuthentication().authenticate(
        localizedReason: c.tr(
          'برای باز کردن کمپس‌لایف هویت خود را تأیید کنید.',
          'Verify your identity to open CampusLife.',
        ),
        biometricOnly: useBio,
      );
      if (mounted) {
        setState(() {
          if (ok) locked = false;
          authError = !ok;
        });
      }
    } catch (_) {
      if (mounted) setState(() => authError = true);
    } finally {
      if (mounted) setState(() => authBusy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final store = c.campus;
    if (store.settings['onboarded'] != true) {
      return Onboarding(reminders: widget.reminders);
    }
    locked ??= ['bio', 'device', 'pin'].contains(store.settings['lock']);
    if (locked == true) {
      if (store.settings['lock'] == 'pin') {
        return PinLockScreen(
          expectedHash: store.settings['pinHash'] as String? ?? '',
          onUnlock: () => setState(() => locked = false),
          onBiometric: authBusy ? null : () => unlock(c),
        );
      }
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CampusLogo(),
                  const SizedBox(height: 17),
                  Text(
                    c.tr('کمپس‌لایف قفل است', 'CampusLife is locked'),
                    style: Theme.of(c).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: authBusy ? null : () => unlock(c),
                    icon: Icon(
                      store.settings['lock'] == 'bio'
                          ? Icons.fingerprint
                          : Icons.lock_outline,
                    ),
                    label: Text(c.tr('باز کردن برنامه', 'Unlock')),
                  ),
                  if (authError) ...[
                    Small(
                      c.tr(
                        'احراز هویت انجام نشد. دوباره تلاش کنید.',
                        'Authentication failed. Try again.',
                      ),
                    ),
                    if (store.settings['lock'] == 'bio')
                      TextButton(
                        onPressed: authBusy
                            ? null
                            : () async {
                                setState(() => authBusy = true);
                                try {
                                  final ok = await LocalAuthentication()
                                      .authenticate(
                                        localizedReason: c.tr(
                                          'رمز دستگاه را تأیید کنید.',
                                          'Verify your device credential.',
                                        ),
                                      );
                                  if (ok && mounted) {
                                    setState(() => locked = false);
                                  }
                                } catch (_) {
                                  if (mounted) setState(() => authError = true);
                                } finally {
                                  if (mounted) setState(() => authBusy = false);
                                }
                              },
                        child: Text(
                          c.tr(
                            'استفاده از قفل دستگاه',
                            'Use device credential',
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }
    final pages = [
      Dashboard((i) => setState(() => tab = i)),
      const Timetable(),
      const CourseList(),
      const CalendarPage(),
      ProfilePage(requestNotifications: widget.reminders.permission),
    ];
    const icons = [
      Icons.home_outlined,
      Icons.calendar_view_week_outlined,
      Icons.book_outlined,
      Icons.calendar_month_outlined,
      Icons.person_outline,
    ];
    final labels = [
      c.tr('خانه', 'Home'),
      c.tr('برنامه', 'Timetable'),
      c.tr('دروس', 'Courses'),
      c.tr('تقویم', 'Calendar'),
      c.tr('پروفایل', 'Profile'),
    ];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(index: tab, children: pages),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: c.card,
          border: Border(top: BorderSide(color: c.border)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 70,
            child: Row(
              children: [
                for (var i = 0; i < labels.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 7,
                      ),
                      child: Semantics(
                        selected: i == tab,
                        button: true,
                        child: Material(
                          color: i == tab
                              ? c.blue.withValues(alpha: .12)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => setState(() => tab = i),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  icons[i],
                                  size: 20,
                                  color: i == tab ? c.blue : c.muted,
                                ),
                                const SizedBox(height: 3),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    labels[i],
                                    style: TextStyle(
                                      fontSize: c.fa ? 12 : 10,
                                      color: i == tab ? c.blue : c.muted,
                                      fontWeight: i == tab
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class Onboarding extends StatefulWidget {
  const Onboarding({required this.reminders, super.key});
  final Reminders reminders;
  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  bool setup = false;
  bool saving = false;
  Future<void> finish(BuildContext c) async {
    if (saving) return;
    setState(() => saving = true);
    await c.campus.updateSettings({'onboarded': true});
  }

  @override
  Widget build(BuildContext c) {
    final store = c.campus;
    final language = store.fa ? 0 : 1;
    final theme = [
      'light',
      'dark',
      'system',
    ].indexOf(store.settings['theme'] as String? ?? 'light');
    if (!setup) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: CampusLogo(size: 114)),
                    const SizedBox(height: 16),
                    Text(
                      c.tr('کمپس‌لایف', 'CampusLife'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      c.tr(
                        'مدیریت آفلاین زندگی دانشگاهی',
                        'Manage your academic life offline',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        color: c.blue,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      c.tr(
                        'کلاس‌ها، تکالیف، پروژه‌ها و امتحان‌های خود را یک‌جا مدیریت کنید.',
                        'Organize your classes, assignments, projects, and exams in one place.',
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 28),
                    FilledButton(
                      onPressed: () => setState(() => setup = true),
                      child: Text(c.tr('شروع', 'Start')),
                    ),
                    OutlinedButton(
                      onPressed: saving ? null : () => finish(c),
                      child: Text(c.tr('ورود بدون تنظیمات', 'Skip setup')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Body([
          Heading(c.tr('زبان و پوسته', 'Language and appearance')),
          Small(
            c.tr(
              'زبان و ظاهر برنامه را انتخاب کنید.',
              'Choose your language and appearance.',
            ),
          ),
          const SizedBox(height: 16),
          for (final (index, title, caption) in [
            (0, 'فارسی', 'تقویم شمسی • راست‌چین'),
            (1, 'English', 'Gregorian • Left to right'),
          ])
            Panel(
              onTap: () =>
                  store.updateSettings({'language': index == 0 ? 'fa' : 'en'}),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [Text(title), Small(caption)],
                    ),
                  ),
                  Icon(
                    language == index
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: c.blue,
                  ),
                ],
              ),
            ),
          Heading(c.tr('پوسته برنامه', 'App appearance')),
          Options(
            labels: [
              c.tr('روشن', 'Light'),
              c.tr('تاریک', 'Dark'),
              c.tr('سیستم', 'System'),
            ],
            value: theme,
            onChange: (i) => store.updateSettings({
              'theme': ['light', 'dark', 'system'][i],
            }),
            equal: true,
          ),
          const SizedBox(height: 25),
          FilledButton(
            onPressed: saving ? null : () => finish(c),
            child: Text(c.tr('شروع استفاده', 'Continue')),
          ),
          TextButton(
            onPressed: () => setState(() => setup = false),
            child: Text(c.tr('بازگشت', 'Back')),
          ),
        ]),
      ),
    );
  }
}

class PinLockScreen extends StatefulWidget {
  const PinLockScreen({
    required this.expectedHash,
    required this.onUnlock,
    this.onBiometric,
    super.key,
  });
  final String expectedHash;
  final VoidCallback onUnlock;
  final VoidCallback? onBiometric;

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  String entered = '';
  bool wrong = false;

  void pressDigit(String digit) {
    if (entered.length >= 4) return;
    final next = '$entered$digit';
    if (next.length < 4) {
      setState(() {
        entered = next;
        wrong = false;
      });
      return;
    }
    if (hashPin(next) == widget.expectedHash) {
      widget.onUnlock();
    } else {
      setState(() {
        entered = '';
        wrong = true;
      });
    }
  }

  void backspace() {
    if (entered.isEmpty) return;
    setState(() {
      entered = entered.substring(0, entered.length - 1);
      wrong = false;
    });
  }

  Widget _keyButton(BuildContext c, String label, VoidCallback onTap) =>
      SizedBox(
        width: 72,
        height: 58,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            padding: EdgeInsets.zero,
          ),
          onPressed: onTap,
          child: Text(
            c.num(label),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
        ),
      );

  @override
  Widget build(BuildContext c) {
    final errorColor = Theme.of(c).colorScheme.error;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CampusLogo(size: 84),
                  const SizedBox(height: 14),
                  Text(
                    c.tr('ورود به کمپس‌لایف', 'Unlock CampusLife'),
                    style: Theme.of(c).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Small(
                    wrong
                        ? c.tr('پین نادرست است. دوباره تلاش کنید.', 'Incorrect PIN. Try again.')
                        : c.tr('پین ۴ رقمی را وارد کنید', 'Enter 4-digit PIN'),
                    color: wrong ? errorColor : null,
                  ),
                  const SizedBox(height: 18),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: 14,
                      children: [
                        for (var i = 0; i < 4; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: wrong
                                  ? errorColor.withValues(alpha: .25)
                                  : i < entered.length
                                  ? c.blue
                                  : Colors.transparent,
                              border: Border.all(
                                color: wrong
                                    ? errorColor
                                    : i < entered.length
                                    ? c.blue
                                    : c.border,
                                width: 1.8,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Column(
                      spacing: 10,
                      children: [
                        for (final row in const [
                          ['1', '2', '3'],
                          ['4', '5', '6'],
                          ['7', '8', '9'],
                        ])
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            spacing: 12,
                            children: [
                              for (final d in row)
                                _keyButton(c, d, () => pressDigit(d)),
                            ],
                          ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          spacing: 12,
                          children: [
                            SizedBox(
                              width: 72,
                              height: 58,
                              child: IconButton(
                                tooltip: c.tr('پاک کردن', 'Clear'),
                                onPressed: entered.isEmpty
                                    ? null
                                    : () => setState(() {
                                        entered = '';
                                        wrong = false;
                                      }),
                                icon: const Icon(Icons.close),
                              ),
                            ),
                            _keyButton(c, '0', () => pressDigit('0')),
                            SizedBox(
                              width: 72,
                              height: 58,
                              child: IconButton(
                                tooltip: c.tr('حذف رقم', 'Backspace'),
                                onPressed: entered.isEmpty ? null : backspace,
                                icon: const Icon(Icons.backspace_outlined),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (widget.onBiometric != null) ...[
                    const SizedBox(height: 14),
                    TextButton.icon(
                      onPressed: widget.onBiometric,
                      icon: const Icon(Icons.fingerprint),
                      label: Text(
                        c.tr('ورود با اثر انگشت', 'Use biometrics'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
