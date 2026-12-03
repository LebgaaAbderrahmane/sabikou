import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_config.dart';
import '../core/phone.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../data/providers.dart';
import '../domain/entities.dart';
import '../domain/rewards.dart';
import '../services/google_link.dart';
import '../services/push.dart';
import '../services/updates.dart';
import '../services/reminders.dart';
import 'color_picker_sheet.dart';
import 'update_prompt.dart';
import 'widgets.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _busy = false;
  bool _rewardsRefreshing = false;

  /// A check-in happened since the last totals scan. The badge grid is the
  /// only place these totals are shown, so the scan runs here instead of on
  /// every tick.
  Future<void> _refreshRewardsIfNeeded(UserProfile profile) async {
    if (!profile.rewardsDirty || _rewardsRefreshing) return;
    _rewardsRefreshing = true;
    try {
      await ref.read(userRepositoryProvider).refreshRewards(profile.uid);
    } catch (_) {
      // The next launch retries; nothing here is worth interrupting the user.
    } finally {
      _rewardsRefreshing = false;
    }
  }

  String _timeLabel(int minutes) {
    final hour = minutes ~/ 60;
    final minute = minutes % 60;
    final suffix = hour >= 12 ? 'م' : 'ص';
    final hour12 = hour % 12 == 0 ? 12 : hour % 12;
    return '$hour12:${minute.toString().padLeft(2, '0')} $suffix';
  }

  Future<void> _editIdentity(UserProfile profile) async {
    final nameController = TextEditingController(text: profile.displayName);
    final phoneController = TextEditingController(text: profile.phone);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(S.editInfo),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              autofocus: true,
              maxLength: 30,
              decoration: const InputDecoration(
                labelText: S.yourName,
                counterText: '',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              decoration: const InputDecoration(
                labelText: S.phoneLabel,
                hintText: S.phoneHint,
                hintTextDirection: TextDirection.ltr,
              ),
            ),
            const SizedBox(height: 10),
            Text(S.phoneNote, style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(S.save),
          ),
        ],
      ),
    );
    if (saved != true) return;

    final name = nameController.text.trim();
    if (name.isEmpty) return;
    final phone = normalizePhone(phoneController.text);
    if (phone.isNotEmpty && !isValidPhone(phone)) {
      if (mounted) showSnack(context, S.phoneInvalid);
      return;
    }
    await ref
        .read(userRepositoryProvider)
        .saveIdentity(
          profile.uid,
          displayName: name,
          avatar: profile.avatar,
          avatarColor: profile.avatarColor,
        );
    await ref.read(userRepositoryProvider).savePhone(profile.uid, phone);
  }

  Future<void> _logout() async {
    final ok = await confirm(
      context,
      title: S.logout,
      body: S.logoutBody,
      confirmLabel: S.logout,
      danger: true,
    );
    if (!ok) return;
    await Reminders.cancel();
    await Push.unregister();
    await FirebaseAuth.instance.signOut();
  }

  Future<void> _saveAppearance(
    UserProfile profile, {
    int? avatar,
    int? color,
  }) async {
    try {
      await ref
          .read(userRepositoryProvider)
          .saveIdentity(
            profile.uid,
            displayName: profile.displayName,
            avatar: avatar ?? profile.avatar,
            avatarColor: color ?? profile.avatarColor,
          );
    } catch (_) {
      if (mounted) showSnack(context, S.errorGeneric);
    }
  }

  Future<void> _pickColor(UserProfile profile) async {
    final initial = profile.avatarColor != 0
        ? Color(profile.avatarColor)
        : AppColors.avatarOf(profile.avatar);
    final value = await showColorPicker(context, initial: initial);
    if (value == null || !mounted) return;
    await _saveAppearance(profile, color: value);
  }

  Future<void> _toggleReminders(UserProfile profile, bool value) async {
    if (value) {
      final granted = await Reminders.requestPermission();
      if (!granted) {
        if (mounted) showSnack(context, S.reminderDenied);
        return;
      }
    }
    await ref
        .read(userRepositoryProvider)
        .saveReminder(
          profile.uid,
          enabled: value,
          minutes: profile.reminderMinutes,
        );
    if (value) {
      await Reminders.schedule(profile.reminderMinutes);
    } else {
      await Reminders.cancel();
    }
  }

  Future<void> _pickReminderTime(UserProfile profile) async {
    final initial = TimeOfDay(
      hour: profile.reminderMinutes ~/ 60,
      minute: profile.reminderMinutes % 60,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    final minutes = picked.hour * 60 + picked.minute;
    await ref
        .read(userRepositoryProvider)
        .saveReminder(
          profile.uid,
          enabled: profile.remindersOn,
          minutes: minutes,
        );
    if (profile.remindersOn) await Reminders.schedule(minutes);
  }

  Future<void> _linkGoogle() async {
    setState(() => _busy = true);
    try {
      await GoogleLink.link();
      // Re-subscribe so providerData is read fresh; link does not change the
      // signed-in user, so the stream would otherwise not emit.
      ref.invalidate(authUserProvider);
      if (mounted) showSnack(context, S.googleLinked);
    } on GoogleLinkNotConfigured {
      if (mounted) showSnack(context, S.googleNotConfigured);
    } on FirebaseAuthException catch (error) {
      debugPrint('google link failed: ${error.code}');
      if (error.code == 'credential-already-in-use' && mounted) {
        final switchToIt = await confirm(
          context,
          title: S.googleSwitchTitle,
          body: S.googleSwitchBody,
          confirmLabel: S.googleSwitchConfirm,
        );
        if (switchToIt && mounted) {
          try {
            await GoogleLink.signIn();
          } catch (switchError) {
            debugPrint('google switch failed: $switchError');
          }
        }
        return;
      }
      if (mounted) {
        showSnack(context, '${S.googleFailed} [${googleErrorCode(error)}]');
      }
    } catch (error) {
      debugPrint('google link failed: $error');
      if (mounted) {
        showSnack(context, '${S.googleFailed} [${googleErrorCode(error)}]');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteAccount(UserProfile profile) async {
    final ok = await confirm(
      context,
      title: S.deleteAccount,
      body: '${S.deleteConfirm}\n\n${S.deleteNote}',
      confirmLabel: S.deleteAccount,
      danger: true,
    );
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await Push.unregister();
      await ref.read(userRepositoryProvider).deleteEverything(profile.uid);
      try {
        await FirebaseAuth.instance.currentUser?.delete();
      } catch (_) {
        // Linked accounts may demand a recent sign-in. The data is already
        // gone, so sign out instead: the next launch creates a fresh
        // anonymous account rather than leaving a profile-less session.
        await FirebaseAuth.instance.signOut();
      }
      await Reminders.cancel();
    } catch (_) {
      if (mounted) showSnack(context, S.errorGeneric);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileProvider);
    final user = ref.watch(authUserProvider).asData?.value;
    final groups = ref.watch(myGroupsProvider).asData?.value ?? const <Group>[];
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text(S.profile)),
      body: profileAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => AsyncErrorView(
          error: error,
          onRetry: () => ref.invalidate(profileProvider),
        ),
        data: (profile) {
          if (profile == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (profile.rewardsDirty && !_rewardsRefreshing) {
            WidgetsBinding.instance.addPostFrameCallback(
              (_) => _refreshRewardsIfNeeded(profile),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          AvatarCircle(
                            name: profile.displayName,
                            avatar: profile.avatar,
                            color: profile.avatarColor,
                            size: 60,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  profile.displayName,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                if (profile.phone.isNotEmpty)
                                  Text(
                                    profile.phone,
                                    textDirection: TextDirection.ltr,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelSmall,
                                  ),
                                if (user?.email != null)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (user!.emailVerified)
                                        const Icon(
                                          Icons.verified_rounded,
                                          size: 13,
                                          color: AppColors.gold,
                                        ),
                                      if (user.emailVerified)
                                        const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          user.email!,
                                          textDirection: TextDirection.ltr,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.labelSmall,
                                        ),
                                      ),
                                    ],
                                  ),
                                const SizedBox(height: 2),
                                Text(
                                  '${groups.length} ${S.groupsCount}',
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => _editIdentity(profile),
                            icon: const Icon(Icons.edit_outlined, size: 20),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _LevelBar(profile: profile),
                      if (profile.currentStreak > 0) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(
                              Icons.local_fire_department_rounded,
                              size: 16,
                              color: AppColors.gold,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              S.streakDays(profile.currentStreak),
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.gold,
                                  ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              SectionLabel(S.avatar),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: _AppearanceRow(
                    profile: profile,
                    onPreset: (index) =>
                        _saveAppearance(profile, avatar: index, color: 0),
                    onColor: () => _pickColor(profile),
                  ),
                ),
              ),
              SectionLabel(
                S.badges,
                trailing: Text(
                  '${profile.badges.length} ${S.ofMax} ${rewardBadgeIds.length}',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 3,
                    runSpacing: 12,
                    children: [
                      for (final id in rewardBadgeIds)
                        _BadgeTile(id: id, earned: profile.badges.contains(id)),
                    ],
                  ),
                ),
              ),
              if (!kIsWeb) ...[
                SectionLabel(S.reminders),
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: const Text(S.reminders),
                        subtitle: Text(
                          S.reminderNote,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        value: profile.remindersOn,
                        onChanged: (value) => _toggleReminders(profile, value),
                      ),
                      if (profile.remindersOn)
                        ListTile(
                          title: const Text(S.reminderTime),
                          trailing: Text(
                            _timeLabel(profile.reminderMinutes),
                            style: TextStyle(
                              fontFamily: 'IBMPlexSansArabic',
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: scheme.primary,
                            ),
                          ),
                          onTap: () => _pickReminderTime(profile),
                        ),
                    ],
                  ),
                ),
              ],
              SectionLabel(S.googleLink),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            GoogleLink.isLinked(user)
                                ? Icons.verified_user_rounded
                                : Icons.shield_outlined,
                            size: 20,
                            color: GoogleLink.isLinked(user)
                                ? scheme.primary
                                : scheme.onSurface.withValues(alpha: 0.5),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              GoogleLink.isLinked(user)
                                  ? S.googleLinked
                                  : S.googleLink,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        GoogleLink.isLinked(user)
                            ? S.anonymousNote
                            : S.googleLinkSub,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (!GoogleLink.isLinked(user)) ...[
                        const SizedBox(height: 14),
                        FilledButton.tonalIcon(
                          onPressed: _busy || !AppConfig.googleLinkEnabled
                              ? null
                              : _linkGoogle,
                          icon: const Icon(Icons.link_rounded, size: 18),
                          label: const Text(S.googleLinkBtn),
                        ),
                        if (!AppConfig.googleLinkEnabled)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              S.googleNotConfigured,
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
              if (!kIsWeb) ...[
                const SizedBox(height: 14),
                Card(
                  child: ListTile(
                    leading: const Icon(
                      Icons.system_update_alt_rounded,
                      size: 20,
                    ),
                    title: const Text(S.versionLabel),
                    subtitle: FutureBuilder<String>(
                      future: Updates.currentVersionLabel(),
                      builder: (context, snapshot) => Text(
                        snapshot.data ?? '',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                    trailing: const Icon(Icons.refresh_rounded, size: 18),
                    onTap: () => checkForUpdateNow(context),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined, size: 20),
                  title: const Text(S.privacyPolicy),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 16),
                  onTap: () => launchUrl(
                    Uri.parse(S.privacyPolicyUrl),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              ),
              const SizedBox(height: 28),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _deleteAccount(profile),
                style: OutlinedButton.styleFrom(
                  foregroundColor: scheme.error,
                  side: BorderSide(color: scheme.error.withValues(alpha: 0.5)),
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text(S.deleteAccount),
              ),
              const SizedBox(height: 10),
              Text(
                S.deleteAccountSub,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall,
              ),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: _busy ? null : _logout,
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text(S.logout),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Level, points and the road to the next level, kept to three quiet lines.
class _LevelBar extends StatelessWidget {
  const _LevelBar({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final level = levelFor(profile.totalPoints);
    final next = pointsToNextLevel(profile.totalPoints);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${S.levelLabel} ${level + 1} · ${rewardLevels[level].title}',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Spacer(),
            Text(
              '${profile.totalPoints} ${S.pointsUnit}',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: levelProgress(profile.totalPoints),
            minHeight: 6,
            backgroundColor: scheme.primary.withValues(alpha: 0.10),
            color: scheme.primary,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          next == null ? S.topLevel : '$next ${S.pointsToNext}',
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(fontSize: 10.5),
        ),
      ],
    );
  }
}

/// Five preset colours, a picker and the symbol, all on one line.
class _AppearanceRow extends StatelessWidget {
  const _AppearanceRow({
    required this.profile,
    required this.onPreset,
    required this.onColor,
  });

  final UserProfile profile;
  final ValueChanged<int> onPreset;
  final VoidCallback onColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final custom = profile.avatarColor != 0;
    final chosen = custom ? Color(profile.avatarColor) : null;
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 10.0;
        final diameter = ((constraints.maxWidth - gap * 5) / 6).clamp(
          32.0,
          46.0,
        );
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < 5; i++)
              _Swatch(
                diameter: diameter,
                color: AppColors.avatarOf(i),
                selected: !custom && profile.avatar == i,
                label: '${S.avatar} ${i + 1}',
                onTap: () => onPreset(i),
              ),
            Semantics(
              button: true,
              label: S.customColor,
              child: GestureDetector(
                onTap: onColor,
                child: Container(
                  width: diameter,
                  height: diameter,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: chosen,
                    gradient: chosen == null
                        ? const SweepGradient(
                            colors: [
                              Color(0xFFF44336),
                              Color(0xFFFFEB3B),
                              Color(0xFF4CAF50),
                              Color(0xFF00BCD4),
                              Color(0xFF2196F3),
                              Color(0xFF9C27B0),
                              Color(0xFFF44336),
                            ],
                          )
                        : null,
                    border: Border.all(
                      color: custom
                          ? scheme.primary
                          : Colors.white.withValues(alpha: 0.9),
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    Icons.palette_outlined,
                    size: diameter * 0.44,
                    color: (chosen?.computeLuminance() ?? 0) > 0.55
                        ? scheme.onSurface
                        : Colors.white,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.diameter,
    required this.color,
    required this.selected,
    required this.label,
    required this.onTap,
  });

  final double diameter;
  final Color color;
  final bool selected;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: diameter,
          height: diameter,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.16),
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? color : Colors.transparent,
              width: 2,
            ),
          ),
          child: selected
              ? Icon(Icons.check_rounded, size: 17, color: color)
              : Container(
                  width: diameter * 0.42,
                  height: diameter * 0.42,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
        ),
      ),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.id, required this.earned});

  final String id;
  final bool earned;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final meta = _badgeMeta(id);
    final muted = scheme.onSurface.withValues(alpha: 0.30);
    return Tooltip(
      message: meta.description,
      child: SizedBox(
        width: 56,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: earned
                    ? AppColors.gold.withValues(alpha: 0.14)
                    : scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                border: Border.all(
                  color: earned
                      ? AppColors.gold.withValues(alpha: 0.6)
                      : scheme.outline.withValues(alpha: 0.5),
                ),
              ),
              child: Icon(
                meta.icon,
                size: 20,
                color: earned ? AppColors.gold : muted,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              meta.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontSize: 9.5,
                height: 1.2,
                color: earned
                    ? scheme.onSurface
                    : scheme.onSurface.withValues(alpha: 0.5),
                fontWeight: earned ? FontWeight.w600 : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

({IconData icon, String title, String description}) _badgeMeta(String id) {
  return switch (id) {
    'first' => (
      icon: Icons.flag_rounded,
      title: 'البداية',
      description: 'أول عادة/عبادة تسجّلها.',
    ),
    'days10' => (
      icon: Icons.calendar_month_rounded,
      title: 'عشرة أيام',
      description: 'سجّلت في عشرة أيام مختلفة.',
    ),
    'days50' => (
      icon: Icons.event_available_rounded,
      title: 'خمسون يوماً',
      description: 'سجّلت في خمسين يوماً.',
    ),
    'days100' => (
      icon: Icons.verified_rounded,
      title: 'مئة يوم',
      description: 'سجّلت في مئة يوم.',
    ),
    'streak7' => (
      icon: Icons.local_fire_department_rounded,
      title: 'سبعة متتالية',
      description: 'سبعة أيام متتالية بلا انقطاع.',
    ),
    'streak30' => (
      icon: Icons.whatshot_rounded,
      title: 'ثلاثون متتالية',
      description: 'ثلاثون يوماً متتالياً بلا انقطاع.',
    ),
    'points100' => (
      icon: Icons.stars_rounded,
      title: 'مئة نقطة',
      description: 'مجموع مئة نقطة.',
    ),
    'points500' => (
      icon: Icons.military_tech_rounded,
      title: 'خمسمئة نقطة',
      description: 'مجموع خمسمئة نقطة.',
    ),
    'points1000' => (
      icon: Icons.emoji_events_rounded,
      title: 'ألف نقطة',
      description: 'مجموع ألف نقطة.',
    ),
    _ => (icon: Icons.star_outline_rounded, title: id, description: ''),
  };
}
