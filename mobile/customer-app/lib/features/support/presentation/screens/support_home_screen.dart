import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../common/widgets/app_buttons.dart';
import '../../../../common/widgets/app_feedback.dart';
import '../../../../common/widgets/app_text_field.dart';
import '../../../../common/widgets/section_header.dart';
import '../../../../common/widgets/shimmer_loading.dart';
import '../../../../common/widgets/status_badge.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../routing/route_names.dart';
import '../../../../theme/app_colors.dart';
import '../../../../theme/app_spacing.dart';
import '../../domain/entities/support_entities.dart';
import '../providers/support_providers.dart';

/// Customer Support Home (`RouteNames.support`).
/// Provides access to Help Centre & FAQs, My Support Tickets, Create Support Request,
/// Order-related support, and verified official BUILDORA 60 contact channels.
class SupportHomeScreen extends ConsumerStatefulWidget {
  const SupportHomeScreen({super.key});

  @override
  ConsumerState<SupportHomeScreen> createState() => _SupportHomeScreenState();
}

class _SupportHomeScreenState extends ConsumerState<SupportHomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(supportHomeProvider.notifier).load();
      }
    });
  }

  Future<void> _launchExternalUri(Uri uri, String failMessage) async {
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        BuildoraFeedback.showSnackbar(
          context,
          message: failMessage,
          tone: BuildoraFeedbackTone.error,
        );
      }
    } catch (_) {
      if (!mounted) return;
      BuildoraFeedback.showSnackbar(
        context,
        message: failMessage,
        tone: BuildoraFeedbackTone.error,
      );
    }
  }

  void _openDirectInquirySheet() {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final subjectCtrl = TextEditingController();
    final msgCtrl = TextEditingController();
    var submitting = false;

    BuildoraFeedback.showBottomSheet<void>(
      context: context,
      title: 'Send Direct Inquiry',
      child: StatefulBuilder(
        builder: (ctx, setSheetState) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BuildoraTextField(
              label: 'Your Name',
              hint: 'Full name',
              controller: nameCtrl,
            ),
            const SizedBox(height: AppSpacing.sm),
            BuildoraTextField(
              label: 'Mobile Number',
              hint: '10-digit mobile number',
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: AppSpacing.sm),
            BuildoraTextField(
              label: 'Email Address',
              hint: 'name@company.com',
              controller: emailCtrl,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: AppSpacing.sm),
            BuildoraTextField(
              label: 'Subject',
              hint: 'How can we help?',
              controller: subjectCtrl,
            ),
            const SizedBox(height: AppSpacing.sm),
            BuildoraTextField(
              label: 'Message',
              hint: 'Describe your query...',
              controller: msgCtrl,
              maxLines: 3,
            ),
            const SizedBox(height: AppSpacing.lg),
            BuildoraPrimaryButton(
              label: 'Submit Inquiry',
              isLoading: submitting,
              onPressed: () async {
                if (nameCtrl.text.trim().length < 2 ||
                    phoneCtrl.text.trim().length < 10 ||
                    subjectCtrl.text.trim().length < 3 ||
                    msgCtrl.text.trim().length < 5) {
                  BuildoraFeedback.showSnackbar(
                    ctx,
                    message: 'Please complete all required inquiry fields.',
                    tone: BuildoraFeedbackTone.error,
                  );
                  return;
                }
                setSheetState(() => submitting = true);
                try {
                  final reply = await ref
                      .read(supportRepositoryProvider)
                      .submitContactInquiry(
                        name: nameCtrl.text,
                        phone: phoneCtrl.text,
                        email: emailCtrl.text,
                        subject: subjectCtrl.text,
                        message: msgCtrl.text,
                      );
                  if (!ctx.mounted) return;
                  Navigator.of(ctx).pop();
                  if (!mounted) return;
                  BuildoraFeedback.showSnackbar(
                    context,
                    message: reply,
                    tone: BuildoraFeedbackTone.success,
                  );
                } catch (e) {
                  setSheetState(() => submitting = false);
                  if (!ctx.mounted) return;
                  BuildoraFeedback.showSnackbar(
                    ctx,
                    message: e.toString(),
                    tone: BuildoraFeedbackTone.error,
                  );
                }
              },
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      nameCtrl.dispose();
      phoneCtrl.dispose();
      emailCtrl.dispose();
      subjectCtrl.dispose();
      msgCtrl.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final homeState = ref.watch(supportHomeProvider);
    final isAuthenticated = ref.watch(authFoundationProvider).isAuthenticated;

    return Scaffold(
      key: const Key('support_home_screen_root'),
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(title: const Text('Customer Support')),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.brandOrange500,
          onRefresh: () =>
              ref.read(supportHomeProvider.notifier).load(forceRefresh: true),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.xxxl,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _HeroBanner(
                      isAuthenticated: isAuthenticated,
                      onRaiseTicket: () => context.push(
                        isAuthenticated
                            ? RouteNames.supportNewTicket
                            : '${RouteNames.login}?from=${Uri.encodeComponent(RouteNames.supportNewTicket)}',
                      ),
                      onOpenOrders: () => context.go(RouteNames.orders),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _QuickActionGrid(
                      isAuthenticated: isAuthenticated,
                      onMyTickets: () => context.push(
                        isAuthenticated
                            ? RouteNames.supportTickets
                            : '${RouteNames.login}?from=${Uri.encodeComponent(RouteNames.supportTickets)}',
                      ),
                      onRaiseTicket: () => context.push(
                        isAuthenticated
                            ? RouteNames.supportNewTicket
                            : '${RouteNames.login}?from=${Uri.encodeComponent(RouteNames.supportNewTicket)}',
                      ),
                      onHelpCentre: () => context.push(RouteNames.helpCentre),
                      onGuides: () => context.push(RouteNames.knowledgeHub),
                    ),
                    if (isAuthenticated) ...[
                      const SizedBox(height: AppSpacing.xl),
                      BuildoraSectionHeader(
                        title: 'Recent Support Tickets',
                        subtitle: 'Track live status and support replies',
                        actionLabel: 'View All',
                        onActionTap: () =>
                            context.push(RouteNames.supportTickets),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (homeState.isLoading && !homeState.hasInitialized)
                        ShimmerBox(height: 90, borderRadius: AppRadius.lgAll)
                      else if (homeState.recentTickets.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceWhite,
                            borderRadius: AppRadius.lgAll,
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.verified_outlined,
                                color: AppColors.brandBlue700,
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Text(
                                  'No active support tickets. Need help with an order, payment, or delivery? Raise a request anytime.',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                          color: AppColors.textSecondary),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Column(
                          children: [
                            for (final t in homeState.recentTickets) ...[
                              _RecentTicketTile(
                                ticket: t,
                                onTap: () => context.push(
                                  RouteNames.supportTicketDetail(t.id),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                            ],
                          ],
                        ),
                    ],
                    if (homeState.featuredFaqs.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xl),
                      BuildoraSectionHeader(
                        title: 'Top Frequently Asked Questions',
                        actionLabel: 'Browse All FAQs',
                        onActionTap: () => context.push(RouteNames.helpCentre),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Material(
                        color: AppColors.surfaceWhite,
                        borderRadius: AppRadius.lgAll,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: AppRadius.lgAll,
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            children: [
                              for (var i = 0;
                                  i < homeState.featuredFaqs.length;
                                  i++) ...[
                                if (i > 0) const Divider(height: 1),
                                ExpansionTile(
                                  title: Text(
                                    homeState.featuredFaqs[i].question,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  childrenPadding: const EdgeInsets.fromLTRB(
                                    AppSpacing.lg,
                                    0,
                                    AppSpacing.lg,
                                    AppSpacing.md,
                                  ),
                                  children: [
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        homeState.featuredFaqs[i].answer,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: AppColors.textSecondary,
                                              height: 1.45,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xl),
                    _ContactSupportCard(
                      contact: homeState.contact,
                      isLoading:
                          homeState.isLoading && !homeState.hasInitialized,
                      onCall: (phone) {
                        final sanitized =
                            phone.replaceAll(RegExp(r'[^+\d]'), '');
                        _launchExternalUri(
                          Uri(scheme: 'tel', path: sanitized),
                          'Unable to open phone dialer on this device.',
                        );
                      },
                      onEmail: (email) {
                        _launchExternalUri(
                          Uri(
                            scheme: 'mailto',
                            path: email,
                            queryParameters: const {
                              'subject': 'BUILDORA 60 Customer Support',
                            },
                          ),
                          'Unable to open email app on this device.',
                        );
                      },
                      onWebsite: (url) {
                        final uri = Uri.tryParse(url);
                        if (uri != null &&
                            (uri.scheme == 'https' || uri.scheme == 'http')) {
                          _launchExternalUri(
                            uri,
                            'Unable to open support website.',
                          );
                        }
                      },
                      onDirectMessage: _openDirectInquirySheet,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroBanner extends StatelessWidget {
  final bool isAuthenticated;
  final VoidCallback onRaiseTicket;
  final VoidCallback onOpenOrders;

  const _HeroBanner({
    required this.isAuthenticated,
    required this.onRaiseTicket,
    required this.onOpenOrders,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.brandBlue900, AppColors.brandBlue700],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: AppRadius.xlAll,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const StatusBadge(
            label: 'SITE SUPPORT & HELP DESK',
            tone: StatusBadgeTone.orange,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'How can we assist your site today?',
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Resolve delivery & offloading queries, track payment or GST invoice tickets, or explore engineering FAQs.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.9),
                  height: 1.4,
                ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              ElevatedButton.icon(
                key: const Key('support_home_raise_ticket_btn'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.brandOrange500,
                  foregroundColor: Colors.white,
                ),
                onPressed: onRaiseTicket,
                icon: const Icon(Icons.add_comment_outlined, size: 18),
                label: Text(
                  isAuthenticated
                      ? 'Raise Support Ticket'
                      : 'Sign In & Raise Ticket',
                ),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
                ),
                onPressed: onOpenOrders,
                icon: const Icon(Icons.receipt_long_outlined, size: 18),
                label: const Text('Order Help'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickActionGrid extends StatelessWidget {
  final bool isAuthenticated;
  final VoidCallback onMyTickets;
  final VoidCallback onRaiseTicket;
  final VoidCallback onHelpCentre;
  final VoidCallback onGuides;

  const _QuickActionGrid({
    required this.isAuthenticated,
    required this.onMyTickets,
    required this.onRaiseTicket,
    required this.onHelpCentre,
    required this.onGuides,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        key: const Key('support_action_my_tickets'),
        icon: Icons.confirmation_number_outlined,
        title: 'My Tickets',
        subtitle: isAuthenticated ? 'History & replies' : 'Sign in to view',
        onTap: onMyTickets,
      ),
      (
        key: const Key('support_action_new_ticket'),
        icon: Icons.edit_note_rounded,
        title: 'Create Request',
        subtitle: 'Report order or billing issue',
        onTap: onRaiseTicket,
      ),
      (
        key: const Key('support_action_help_centre'),
        icon: Icons.help_outline_rounded,
        title: 'FAQs & Help',
        subtitle: 'Search verified answers',
        onTap: onHelpCentre,
      ),
      (
        key: const Key('support_action_guides'),
        icon: Icons.menu_book_outlined,
        title: 'Knowledge Hub',
        subtitle: 'Civil & material guides',
        onTap: onGuides,
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: AppSpacing.sm,
        crossAxisSpacing: AppSpacing.sm,
        childAspectRatio: 1.55,
      ),
      itemBuilder: (context, index) {
        final it = items[index];
        return Material(
          color: AppColors.surfaceWhite,
          borderRadius: AppRadius.lgAll,
          child: InkWell(
            key: it.key,
            onTap: it.onTap,
            borderRadius: AppRadius.lgAll,
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                borderRadius: AppRadius.lgAll,
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(it.icon, color: AppColors.brandBlue800, size: 22),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    it.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    it.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RecentTicketTile extends StatelessWidget {
  final SupportTicketEntity ticket;
  final VoidCallback onTap;

  const _RecentTicketTile({
    required this.ticket,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceWhite,
      borderRadius: AppRadius.lgAll,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.lgAll,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: AppRadius.lgAll,
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${ticket.ticketNumber} • ${ticket.category}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: AppColors.brandOrange700,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ticket.subject,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              StatusBadge.fromStatus(ticket.status.apiValue),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded,
                  color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContactSupportCard extends StatelessWidget {
  final SupportContactConfig contact;
  final bool isLoading;
  final ValueChanged<String> onCall;
  final ValueChanged<String> onEmail;
  final ValueChanged<String> onWebsite;
  final VoidCallback onDirectMessage;

  const _ContactSupportCard({
    required this.contact,
    required this.isLoading,
    required this.onCall,
    required this.onEmail,
    required this.onWebsite,
    required this.onDirectMessage,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceWhite,
      borderRadius: AppRadius.lgAll,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Official Support Channels',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              contact.operatingHours ??
                  'Direct site dispatch and billing assistance from BUILDORA 60.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (isLoading)
              const ShimmerBox(height: 56)
            else if (!contact.hasAnyChannel)
              Text(
                'Official phone and email channels are currently unavailable from server config. Use the inquiry form or raise a support ticket.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              )
            else ...[
              if (contact.supportPhone != null)
                ListTile(
                  key: const Key('contact_support_phone_tile'),
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.brandBlue50,
                    child: Icon(Icons.phone_in_talk_outlined,
                        color: AppColors.brandBlue900, size: 18),
                  ),
                  title: const Text('Support Helpline'),
                  subtitle: Text(contact.supportPhone!),
                  trailing: TextButton(
                    onPressed: () => onCall(contact.supportPhone!),
                    child: const Text('Call'),
                  ),
                ),
              if (contact.supportEmail != null)
                ListTile(
                  key: const Key('contact_support_email_tile'),
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.brandOrange50,
                    child: Icon(Icons.email_outlined,
                        color: AppColors.brandOrange700, size: 18),
                  ),
                  title: const Text('Support Email'),
                  subtitle: Text(contact.supportEmail!),
                  trailing: TextButton(
                    onPressed: () => onEmail(contact.supportEmail!),
                    child: const Text('Email'),
                  ),
                ),
              if (contact.websiteUrl != null)
                ListTile(
                  key: const Key('contact_support_web_tile'),
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.surfaceSubtle,
                    child: Icon(Icons.language_rounded,
                        color: AppColors.brandBlue800, size: 18),
                  ),
                  title: const Text('Website Support Portal'),
                  subtitle: Text(contact.websiteUrl!),
                  trailing: TextButton(
                    onPressed: () => onWebsite(contact.websiteUrl!),
                    child: const Text('Open'),
                  ),
                ),
            ],
            const Divider(height: AppSpacing.lg),
            BuildoraOutlinedButton(
              key: const Key('support_direct_inquiry_btn'),
              label: 'Send a Direct Message',
              leadingIcon: Icons.mail_outline_rounded,
              onPressed: onDirectMessage,
            ),
          ],
        ),
      ),
    );
  }
}
