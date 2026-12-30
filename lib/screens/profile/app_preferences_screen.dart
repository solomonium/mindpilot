import 'package:mindpilot/export.dart';

class AppPreferencesScreen extends StatefulWidget {
  final bool onlyNotifications;
  const AppPreferencesScreen({super.key, this.onlyNotifications = false});

  @override
  State<AppPreferencesScreen> createState() => _AppPreferencesScreenState();
}

class _AppPreferencesScreenState extends State<AppPreferencesScreen> {
  bool _prayerPartnerEnabled = true;
  bool _prayerAlarmsEnabled = true;
  bool _canDrawOverlays = true;
  TimeOfDay _morningPrayerTime = const TimeOfDay(hour: 6, minute: 0);
  TimeOfDay _eveningPrayerTime = const TimeOfDay(hour: 22, minute: 0);

  @override
  void initState() {
    super.initState();
    _checkNotificationPermission();
    _loadPrayerPartnerPref();
  }

  Future<void> _loadPrayerPartnerPref() async {
    final enabled = await SharedPrefs.getPrayerPartnerEnabled();
    final alarmsEnabled = await SharedPrefs.getPrayerAlarmsEnabled();
    final morningTime = await SharedPrefs.getMorningPrayerTime();
    final eveningTime = await SharedPrefs.getEveningPrayerTime();
    final canOverlay = await NotificationService().canDrawOverlays();
    if (mounted) {
      setState(() {
        _prayerPartnerEnabled = enabled;
        _prayerAlarmsEnabled = alarmsEnabled;
        _canDrawOverlays = canOverlay;
        _morningPrayerTime = morningTime;
        _eveningPrayerTime = eveningTime;
      });
    }
  }

  Future<void> _pickPrayerTime({required bool isMorning}) async {
    final initial = isMorning ? _morningPrayerTime : _eveningPrayerTime;
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked == null || !mounted) return;

    setState(() {
      if (isMorning) {
        _morningPrayerTime = picked;
      } else {
        _eveningPrayerTime = picked;
      }
    });

    if (isMorning) {
      await SharedPrefs.setMorningPrayerTime(picked);
    } else {
      await SharedPrefs.setEveningPrayerTime(picked);
    }

    if (_prayerAlarmsEnabled) {
      await NotificationService().schedulePrayerAlarms();
      final now = DateTime.now();
      final targetToday = DateTime(
        now.year,
        now.month,
        now.day,
        picked.hour,
        picked.minute,
      );
      final isTomorrow = !targetToday.isAfter(now);
      if (mounted) {
        context.showInAppNotification(
          '${isMorning ? 'Morning' : 'Evening'} prayer alarm set for ${picked.format(context)}${isTomorrow ? ' (tomorrow)' : ' (today)'}.',
          type: InAppNotificationType.success,
        );
      }
      final canFullScreen =
          await NotificationService().canUseFullScreenIntent();
      if (!canFullScreen && mounted) {
        context.showInAppNotification(
          'Allow Full-Screen Notifications in settings so prayer alarms auto-open the app.',
          type: InAppNotificationType.info,
        );
      }
    }
  }

  Widget _prayerTimeTile(
    BuildContext context,
    String title,
    TimeOfDay time,
    VoidCallback onTap,
  ) {
    final AppTheme theme = context.watch();
    return GlassContainer(
      margin: const EdgeInsets.only(bottom: 12, left: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      gradient: theme.glassGradient,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(
                Icons.alarm_outlined,
                color: theme.primaryBase,
                size: 18,
              ),
              10.horizontalSpace,
              PrimaryText(
                text: title,
                color: theme.accentTxt,
                fontSize: 13,
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: theme.primaryBase.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: PrimaryText(
              text: time.format(context),
              color: theme.primaryBase,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    ).clickable(onTap);
  }

  Future<void> _checkNotificationPermission() async {
    final isEnabled = await NotificationService().isNotificationsEnabled();
    if (mounted) {
      context.read<AppProvider>().pushNotificationsEnabled = isEnabled;
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme theme = context.watch();
    final appProvider = context.watch<AppProvider>();

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: PrimaryText(
          text: R.S.appPreferences,
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: theme.accentTxt,
        ),
        leading: Icon(
          Icons.arrow_back_ios,
          color: theme.accentTxt,
        ).clickable(() => context.pop()),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: 0.6,
              child: Image.asset(R.png.loginBg.png, fit: BoxFit.cover),
            ),
          ),
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    theme.brandDark.withValues(alpha: 0.4),
                    theme.brandDark.withValues(alpha: 0.8),
                    theme.brandDark,
                  ],
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!widget.onlyNotifications) ...[
                  PrimaryText(
                    text: R.S.appearance,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: theme.accentTxt,
                  ),
                  16.verticalSpace,
                  _themeOption(
                    context,
                    R.S.lightMode,
                    ThemeType.light,
                    Icons.light_mode_outlined,
                  ),
                  _themeOption(
                    context,
                    R.S.darkMode,
                    ThemeType.dark,
                    Icons.dark_mode_outlined,
                  ),
                  _themeOption(
                    context,
                    R.S.systemDefault,
                    ThemeType.system,
                    Icons.settings_brightness_outlined,
                  ),
                  32.verticalSpace,
                ],
                PrimaryText(
                  text: R.S.notifications,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: theme.accentTxt,
                ),
                16.verticalSpace,
                _switchTile(
                  context,
                  R.S.pushNotifications,
                  appProvider.pushNotificationsEnabled,
                  (v) async {
                    if (v) {
                      final granted = await NotificationService()
                          .requestPermissions();
                      if (!granted) {
                        _showPermissionDialog();
                      }
                      appProvider.pushNotificationsEnabled = granted;
                    } else {
                      appProvider.pushNotificationsEnabled = false;
                      context.showInAppNotification(
                        'Push notifications disabled. You will still receive silent insight updates.',
                        type: InAppNotificationType.success,
                      );
                    }
                  },
                ),
                _switchTile(
                  context,
                  R.S.taskReminder,
                  appProvider.dailyReminderEnabled,
                  (v) {
                    appProvider.dailyReminderEnabled = v;
                  },
                ),

                _switchTile(
                  context,
                  'Daily Bible Quiz',
                  appProvider.dailyBibleQuizReminderEnabled,
                  (v) {
                    appProvider.dailyBibleQuizReminderEnabled = v;
                  },
                ),
                _switchTile(context, R.S.emailNotifications, false, (v) {}),
                _switchTile(
                  context,
                  'Daily Prayer Partner',
                  _prayerPartnerEnabled,
                  (v) async {
                    setState(() => _prayerPartnerEnabled = v);
                    await SharedPrefs.setPrayerPartnerEnabled(v);
                  },
                ),
                _switchTile(
                  context,
                  'Prayer Alarms',
                  _prayerAlarmsEnabled,
                  (v) async {
                    setState(() => _prayerAlarmsEnabled = v);
                    await SharedPrefs.setPrayerAlarmsEnabled(v);
                    if (v) {
                      await NotificationService().schedulePrayerAlarms();
                    } else {
                      await NotificationService().cancelPrayerAlarms();
                    }
                  },
                ),
                if (_prayerAlarmsEnabled) ...[
                  _prayerTimeTile(
                    context,
                    'Morning Prayer Time',
                    _morningPrayerTime,
                    () => _pickPrayerTime(isMorning: true),
                  ),
                  _prayerTimeTile(
                    context,
                    'Evening Prayer Time',
                    _eveningPrayerTime,
                    () => _pickPrayerTime(isMorning: false),
                  ),
                  if (!_canDrawOverlays)
                    GlassContainer(
                      margin: const EdgeInsets.only(bottom: 12, left: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      gradient: theme.glassGradient,
                      child: Row(
                        children: [
                          Icon(
                            Icons.open_in_new_rounded,
                            color: theme.primaryBase,
                            size: 18,
                          ),
                          10.horizontalSpace,
                          Expanded(
                            child: PrimaryText(
                              text:
                                  'Allow "Display over other apps" so alarms can open the app',
                              color: theme.accentTxt,
                              fontSize: 12,
                            ),
                          ),
                          8.horizontalSpace,
                          PrimaryText(
                            text: 'Enable',
                            color: theme.primaryBase,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ],
                      ),
                    ).clickable(() async {
                      await NotificationService().openOverlaySettings();
                      final allowed =
                          await NotificationService().canDrawOverlays();
                      if (mounted) {
                        setState(() => _canDrawOverlays = allowed);
                      }
                    }),
                  if (context.watch<AppAuthProvider>().isAdmin)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () async {
                          await NotificationService().scheduleTestPrayerAlarm();
                          if (mounted) {
                            context.showInAppNotification(
                              'Test prayer alarm set for 5 seconds. Close or lock the phone now.',
                              type: InAppNotificationType.info,
                            );
                          }
                        },
                        icon: Icon(
                          Icons.notifications_active_outlined,
                          color: theme.primaryBase,
                          size: 16,
                        ),
                        label: PrimaryText(
                          text: 'Test Prayer Alarm (5s)',
                          color: theme.primaryBase,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
                24.verticalSpace,
                PrimaryText(
                  text: 'Daily Insight Frequency',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: theme.accentTxt,
                ),
                8.verticalSpace,
                SecondaryText(
                  text: 'How often should we send you a mental boost?',
                  color: theme.accentTxt.withValues(alpha: 0.5),
                  fontSize: 13,
                ),
                16.verticalSpace,
                _insightFrequencySelector(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _insightFrequencySelector(BuildContext context) {
    AppTheme theme = context.watch();
    final authProvider = context.watch<AppAuthProvider>();
    final intervals = [0, 3];

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: intervals.map((hours) {
        bool isSelected = authProvider.insightIntervalHours == hours;
        return GlassContainer(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          gradient: isSelected ? theme.glassGradient : null,
          border: isSelected
              ? Border.all(color: theme.primaryBase, width: 2)
              : Border.all(color: theme.accentTxt.withValues(alpha: 0.1), width: 1.5),
          child: PrimaryText(
            text: hours == 0 ? 'Off' : '$hours Hours',
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            color: theme.accentTxt,
          ),
        ).rippleClick(() {
          authProvider.updateInsightInterval(hours);
          context.showInAppNotification(
            hours == 0
                ? 'Daily insights disabled.'
                : 'Insight frequency updated to $hours hours.',
            type: InAppNotificationType.success,
          );
        });
      }).toList(),
    );
  }

  void _showPermissionDialog() {
    AppTheme theme = context.read();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: theme.brandDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: PrimaryText(
          text: 'Notifications Disabled',
          color: theme.accentTxt,
        ),
        content: SecondaryText(
          text:
              'To receive alerts and sounds, please enable notifications in your device settings.',
          color: theme.accentTxt.withValues(alpha: 0.7),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: SecondaryText(
              text: 'Cancel',
              color: theme.accentTxt.withValues(alpha: 0.5),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              AppSettings.openAppSettings(type: AppSettingsType.notification);
            },
            child: PrimaryText(text: 'Open Settings', color: theme.primaryBase),
          ),
        ],
      ),
    );
  }

  Widget _themeOption(
    BuildContext context,
    String title,
    ThemeType type,
    IconData icon,
  ) {
    AppTheme theme = context.watch();
    final appProvider = context.watch<AppProvider>();
    bool isSelected = appProvider.theme == type;

    return GlassContainer(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      gradient: isSelected ? theme.glassGradient : null,
      border: isSelected
          ? Border.all(color: theme.primaryBase, width: 2)
          : Border.all(color: theme.accentTxt.withValues(alpha: 0.1), width: 1.5),
      child: Row(
        children: [
          Icon(
            icon,
            color: isSelected
                ? theme.primaryBase
                : theme.accentTxt.withValues(alpha: 0.7),
            size: 24,
          ),
          16.horizontalSpace,
          Expanded(
            child: PrimaryText(
              text: title,
              fontSize: 15,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: theme.accentTxt,
            ),
          ),
          if (isSelected)
            Icon(Icons.check_circle, color: theme.primaryBase, size: 20),
        ],
      ),
    ).clickable(() {
      appProvider.theme = type;
    });
  }

  Widget _switchTile(
    BuildContext context,
    String label,
    bool value,
    Function(bool) onChanged,
  ) {
    AppTheme theme = context.watch();
    return GlassContainer(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: PrimaryText(
              text: label,
              fontSize: 15,
              color: theme.accentTxt,
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: theme.primaryBase,
          ),
        ],
      ),
    );
  }
}
