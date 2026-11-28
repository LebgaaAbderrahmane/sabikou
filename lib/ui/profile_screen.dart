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
import '../services/google_link.dart';
import '../services/updates.dart';
import '../services/reminders.dart';
import 'update_prompt.dart';
import 'widgets.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _busy = false;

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
        .saveIdentity(profile.uid, displayName: name, avatar: profile.avatar);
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
    await FirebaseAuth.instance.signOut();
  }

  Future<void> _setAvatar(UserProfile profile, int avatar) async {
    await ref
        .read(userRepositoryProvider)
        .saveIdentity(
          profile.uid,
          displayName: profile.displayName,
          avatar: avatar,
        );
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
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      AvatarCircle(
                        name: profile.displayName,
                        avatar: profile.avatar,
                        size: 56,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile.displayName,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            if (profile.phone.isNotEmpty)
                              Text(
                                profile.phone,
                                textDirection: TextDirection.ltr,
                                style: Theme.of(context).textTheme.labelSmall,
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
                ),
              ),
              SectionLabel(S.avatar),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      for (var i = 0; i < AppColors.avatars.length; i++)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 10),
                          child: GestureDetector(
                            onTap: () => _setAvatar(profile, i),
                            child: Semantics(
                              selected: profile.avatar == i,
                              button: true,
                              label: '${S.avatar} ${i + 1}',
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: AppColors.avatarOf(
                                    i,
                                  ).withValues(alpha: 0.16),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: profile.avatar == i
                                        ? AppColors.avatarOf(i)
                                        : Colors.transparent,
                                    width: 2,
                                  ),
                                ),
                                child: profile.avatar == i
                                    ? Icon(
                                        Icons.check_rounded,
                                        size: 18,
                                        color: AppColors.avatarOf(i),
                                      )
                                    : null,
                              ),
                            ),
                          ),
                        ),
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
