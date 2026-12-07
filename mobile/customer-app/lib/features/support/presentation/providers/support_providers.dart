import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/auth/auth_foundation_notifier.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/realtime/order_socket_provider.dart';
import '../../../../providers/core_providers.dart';
import '../../../orders/domain/entities/order_entities.dart';
import '../../../orders/domain/repositories/orders_repository.dart';
import '../../../orders/presentation/providers/order_providers.dart';
import '../../data/datasources/support_remote_datasource.dart';
import '../../data/repositories/support_repository_impl.dart';
import '../../domain/entities/support_entities.dart';
import '../../domain/repositories/support_repository.dart';

final supportRemoteDataSourceProvider =
    Provider<SupportRemoteDataSource>((ref) {
  return SupportRemoteDataSource(apiClient: ref.watch(apiClientProvider));
});

final supportRepositoryProvider = Provider<SupportRepository>((ref) {
  return SupportRepositoryImpl(
    remote: ref.watch(supportRemoteDataSourceProvider),
  );
});

// ---------------------------------------------------------------------------
// Support Home State (Official Contact Info + Quick FAQs + Recent Tickets)
// ---------------------------------------------------------------------------

class SupportHomeUiState {
  final SupportContactConfig contact;
  final List<FaqItemEntity> featuredFaqs;
  final List<SupportTicketEntity> recentTickets;
  final bool isLoading;
  final bool hasInitialized;
  final String? errorMessage;

  const SupportHomeUiState({
    this.contact = const SupportContactConfig(),
    this.featuredFaqs = const [],
    this.recentTickets = const [],
    this.isLoading = false,
    this.hasInitialized = false,
    this.errorMessage,
  });

  SupportHomeUiState copyWith({
    SupportContactConfig? contact,
    List<FaqItemEntity>? featuredFaqs,
    List<SupportTicketEntity>? recentTickets,
    bool? isLoading,
    bool? hasInitialized,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SupportHomeUiState(
      contact: contact ?? this.contact,
      featuredFaqs: featuredFaqs ?? this.featuredFaqs,
      recentTickets: recentTickets ?? this.recentTickets,
      isLoading: isLoading ?? this.isLoading,
      hasInitialized: hasInitialized ?? this.hasInitialized,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class SupportHomeNotifier extends Notifier<SupportHomeUiState> {
  @override
  SupportHomeUiState build() {
    ref.listen<bool>(
      authFoundationProvider.select((s) => s.isAuthenticated),
      (_, isAuth) {
        if (!isAuth) {
          state = state.copyWith(recentTickets: const []);
        } else if (state.hasInitialized) {
          unawaited(load(forceRefresh: true));
        }
      },
    );
    return const SupportHomeUiState();
  }

  Future<void> load({bool forceRefresh = false}) async {
    if (state.isLoading && !forceRefresh) return;
    state = state.copyWith(isLoading: true, clearError: true);

    final repo = ref.read(supportRepositoryProvider);
    final isAuth = ref.read(authFoundationProvider).isAuthenticated;

    try {
      final results = await Future.wait<dynamic>([
        repo
            .getStoreContactConfig()
            .catchError((_) => const SupportContactConfig()),
        repo.getFaqs().catchError((_) => const <FaqItemEntity>[]),
        if (isAuth)
          repo
              .getTickets(page: 1, limit: 3)
              .then<List<SupportTicketEntity>>((p) => p.items)
              .catchError((_) => const <SupportTicketEntity>[])
        else
          Future.value(const <SupportTicketEntity>[]),
      ]);

      state = state.copyWith(
        contact: results[0] as SupportContactConfig,
        featuredFaqs: (results[1] as List<FaqItemEntity>).take(4).toList(),
        recentTickets: results[2] as List<SupportTicketEntity>,
        isLoading: false,
        hasInitialized: true,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        hasInitialized: true,
        errorMessage:
            e is ApiException ? e.message : 'Unable to load support centre.',
      );
    }
  }
}

final supportHomeProvider =
    NotifierProvider<SupportHomeNotifier, SupportHomeUiState>(
  SupportHomeNotifier.new,
);

// ---------------------------------------------------------------------------
// Support Ticket History (My Tickets)
// ---------------------------------------------------------------------------

class SupportTicketsUiState {
  final List<SupportTicketEntity> items;
  final String statusFilter; // ALL | OPEN | IN_PROGRESS | RESOLVED | CLOSED
  final String searchQuery;
  final int total;
  final int currentPage;
  final bool hasMore;
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingMore;
  final bool hasInitialized;
  final String? errorMessage;

  const SupportTicketsUiState({
    this.items = const [],
    this.statusFilter = 'ALL',
    this.searchQuery = '',
    this.total = 0,
    this.currentPage = 1,
    this.hasMore = false,
    this.isLoading = false,
    this.isRefreshing = false,
    this.isLoadingMore = false,
    this.hasInitialized = false,
    this.errorMessage,
  });

  SupportTicketsUiState copyWith({
    List<SupportTicketEntity>? items,
    String? statusFilter,
    String? searchQuery,
    int? total,
    int? currentPage,
    bool? hasMore,
    bool? isLoading,
    bool? isRefreshing,
    bool? isLoadingMore,
    bool? hasInitialized,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SupportTicketsUiState(
      items: items ?? this.items,
      statusFilter: statusFilter ?? this.statusFilter,
      searchQuery: searchQuery ?? this.searchQuery,
      total: total ?? this.total,
      currentPage: currentPage ?? this.currentPage,
      hasMore: hasMore ?? this.hasMore,
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasInitialized: hasInitialized ?? this.hasInitialized,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class SupportTicketsNotifier extends Notifier<SupportTicketsUiState> {
  static const int _pageSize = 20;
  CancelToken? _activeToken;

  @override
  SupportTicketsUiState build() {
    ref.onDispose(
        () => _activeToken?.cancel('SupportTicketsNotifier disposed'));

    ref.listen<bool>(
      authFoundationProvider.select((s) => s.isAuthenticated),
      (_, isAuth) {
        if (!isAuth) {
          _activeToken?.cancel('Signed out');
          state = const SupportTicketsUiState();
        }
      },
    );

    ref.listen(
      orderSocketProvider.select((s) => s.eventSequence),
      (_, __) {
        final evt = ref.read(orderSocketProvider).latestEvent;
        if (evt == null || evt.eventName != 'notification.created') return;
        final rawNotif = evt.payload['notification'];
        if (rawNotif is Map &&
            rawNotif['type']?.toString().toUpperCase() == 'SUPPORT') {
          if (state.hasInitialized) {
            unawaited(loadInitial(forceRefresh: true));
          }
        }
      },
    );

    return const SupportTicketsUiState();
  }

  Future<void> loadInitial({bool forceRefresh = false}) async {
    if (!ref.read(authFoundationProvider).isAuthenticated) {
      state = const SupportTicketsUiState();
      return;
    }
    if (state.isLoading && !forceRefresh) return;

    _activeToken?.cancel('Loading tickets');
    final token = CancelToken();
    _activeToken = token;

    state = state.copyWith(
      isLoading: !state.hasInitialized || state.items.isEmpty,
      isRefreshing: state.hasInitialized && forceRefresh,
      clearError: true,
    );

    try {
      final res = await ref.read(supportRepositoryProvider).getTickets(
            status: state.statusFilter,
            search: state.searchQuery,
            page: 1,
            limit: _pageSize,
            cancelToken: token,
          );
      if (token.isCancelled) return;

      state = state.copyWith(
        items: res.items,
        total: res.total,
        currentPage: res.page,
        hasMore: res.hasMore,
        isLoading: false,
        isRefreshing: false,
        hasInitialized: true,
        clearError: true,
      );
    } catch (e) {
      if (e is RequestCancelledException) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        hasInitialized: true,
        errorMessage:
            e is ApiException ? e.message : 'Unable to load support tickets.',
      );
    }
  }

  Future<void> loadMore() async {
    if (state.isLoadingMore || !state.hasMore || state.isLoading) return;
    if (!ref.read(authFoundationProvider).isAuthenticated) return;

    final nextPage = state.currentPage + 1;
    state = state.copyWith(isLoadingMore: true);
    try {
      final res = await ref.read(supportRepositoryProvider).getTickets(
            status: state.statusFilter,
            search: state.searchQuery,
            page: nextPage,
            limit: _pageSize,
          );
      final seen = state.items.map((e) => e.id).toSet();
      state = state.copyWith(
        items: [
          ...state.items,
          ...res.items.where((e) => !seen.contains(e.id))
        ],
        total: res.total,
        currentPage: res.page,
        hasMore: res.hasMore,
        isLoadingMore: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoadingMore: false,
        errorMessage:
            e is ApiException ? e.message : 'Unable to load more tickets.',
      );
    }
  }

  Future<void> setStatusFilter(String status) async {
    if (state.statusFilter == status) return;
    state = state.copyWith(statusFilter: status, currentPage: 1);
    await loadInitial(forceRefresh: true);
  }

  Future<void> setSearchQuery(String query) async {
    if (state.searchQuery == query.trim()) return;
    state = state.copyWith(searchQuery: query.trim(), currentPage: 1);
    await loadInitial(forceRefresh: true);
  }

  void upsertTicket(SupportTicketEntity ticket) {
    final idx = state.items.indexWhere((t) => t.id == ticket.id);
    final updated = idx >= 0
        ? state.items.map((t) => t.id == ticket.id ? ticket : t).toList()
        : [ticket, ...state.items];
    state = state.copyWith(
        items: updated, total: idx >= 0 ? state.total : state.total + 1);
  }
}

final supportTicketsProvider =
    NotifierProvider<SupportTicketsNotifier, SupportTicketsUiState>(
  SupportTicketsNotifier.new,
);

// ---------------------------------------------------------------------------
// Support Ticket Details & Conversation
// ---------------------------------------------------------------------------

class SupportTicketDetailUiState {
  final SupportTicketEntity? ticket;
  final bool isLoading;
  final bool isSendingReply;
  final bool isUploadingAttachment;
  final double uploadProgress;
  final List<SupportAttachmentEntity> pendingReplyAttachments;
  final String? errorMessage;

  const SupportTicketDetailUiState({
    this.ticket,
    this.isLoading = false,
    this.isSendingReply = false,
    this.isUploadingAttachment = false,
    this.uploadProgress = 0,
    this.pendingReplyAttachments = const [],
    this.errorMessage,
  });

  SupportTicketDetailUiState copyWith({
    SupportTicketEntity? ticket,
    bool? isLoading,
    bool? isSendingReply,
    bool? isUploadingAttachment,
    double? uploadProgress,
    List<SupportAttachmentEntity>? pendingReplyAttachments,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SupportTicketDetailUiState(
      ticket: ticket ?? this.ticket,
      isLoading: isLoading ?? this.isLoading,
      isSendingReply: isSendingReply ?? this.isSendingReply,
      isUploadingAttachment:
          isUploadingAttachment ?? this.isUploadingAttachment,
      uploadProgress: uploadProgress ?? this.uploadProgress,
      pendingReplyAttachments:
          pendingReplyAttachments ?? this.pendingReplyAttachments,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class SupportTicketDetailNotifier extends Notifier<SupportTicketDetailUiState> {
  final String arg;

  SupportTicketDetailNotifier(this.arg);

  @override
  SupportTicketDetailUiState build() {
    ref.listen(
      orderSocketProvider.select((s) => s.eventSequence),
      (_, __) {
        final evt = ref.read(orderSocketProvider).latestEvent;
        if (evt == null || evt.eventName != 'notification.created') return;
        final rawNotif = evt.payload['notification'];
        if (rawNotif is Map &&
            rawNotif['type']?.toString().toUpperCase() == 'SUPPORT') {
          unawaited(load());
        }
      },
    );
    return const SupportTicketDetailUiState(isLoading: true);
  }

  Future<void> load() async {
    if (!ref.read(authFoundationProvider).isAuthenticated) {
      state = const SupportTicketDetailUiState(
        isLoading: false,
        errorMessage: 'Please sign in to view support ticket details.',
      );
      return;
    }

    state = state.copyWith(isLoading: state.ticket == null, clearError: true);
    try {
      final ticket =
          await ref.read(supportRepositoryProvider).getTicketDetails(arg);
      state = state.copyWith(
        ticket: ticket,
        isLoading: false,
        clearError: true,
      );
      ref.read(supportTicketsProvider.notifier).upsertTicket(ticket);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e is ApiException
            ? e.message
            : 'Unable to load support ticket details.',
      );
    }
  }

  Future<bool> uploadReplyAttachment({
    required String fileName,
    Uint8List? bytes,
    String? filePath,
  }) async {
    if (state.isUploadingAttachment ||
        state.pendingReplyAttachments.length >= 3) {
      return false;
    }
    state = state.copyWith(
      isUploadingAttachment: true,
      uploadProgress: 0,
      clearError: true,
    );
    try {
      final uploaded =
          await ref.read(supportRepositoryProvider).uploadAttachment(
                fileName: fileName,
                bytes: bytes,
                filePath: filePath,
                onProgress: (p) => state = state.copyWith(uploadProgress: p),
              );
      state = state.copyWith(
        isUploadingAttachment: false,
        uploadProgress: 1.0,
        pendingReplyAttachments: [...state.pendingReplyAttachments, uploaded],
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isUploadingAttachment: false,
        uploadProgress: 0,
        errorMessage:
            e is ApiException ? e.message : 'Unable to upload attachment.',
      );
      return false;
    }
  }

  void removePendingAttachment(String id) {
    state = state.copyWith(
      pendingReplyAttachments:
          state.pendingReplyAttachments.where((a) => a.id != id).toList(),
    );
  }

  Future<bool> sendReply(String message) async {
    final tkt = state.ticket;
    if (tkt == null || state.isSendingReply) return false;
    if (tkt.isClosed) {
      state = state.copyWith(
        errorMessage:
            'This ticket is closed. Please create a new support request.',
      );
      return false;
    }
    final trimmed = message.trim();
    if (trimmed.isEmpty && state.pendingReplyAttachments.isEmpty) {
      state = state.copyWith(errorMessage: 'Please enter a reply message.');
      return false;
    }

    state = state.copyWith(isSendingReply: true, clearError: true);
    try {
      final updated = await ref.read(supportRepositoryProvider).addMessage(
            tkt.id,
            message: trimmed,
            attachments: state.pendingReplyAttachments,
          );
      state = state.copyWith(
        ticket: updated,
        isSendingReply: false,
        pendingReplyAttachments: const [],
        clearError: true,
      );
      ref.read(supportTicketsProvider.notifier).upsertTicket(updated);
      return true;
    } catch (e) {
      state = state.copyWith(
        isSendingReply: false,
        errorMessage:
            e is ApiException ? e.message : 'Unable to send reply right now.',
      );
      return false;
    }
  }

  Future<Uint8List> downloadAttachment(String storageKey) {
    return ref
        .read(supportRepositoryProvider)
        .downloadAttachmentBytes(storageKey);
  }
}

final supportTicketDetailProvider = NotifierProvider.family<
    SupportTicketDetailNotifier, SupportTicketDetailUiState, String>(
  SupportTicketDetailNotifier.new,
);

// ---------------------------------------------------------------------------
// Support Ticket Creation
// ---------------------------------------------------------------------------

class SupportCreateTicketUiState {
  final SupportMetadataConfig metadata;
  final List<CustomerOrderEntity> customerOrders;
  final List<SupportAttachmentEntity> attachments;
  final bool isLoadingMetadata;
  final bool isUploadingAttachment;
  final double uploadProgress;
  final bool isSubmitting;
  final String? errorMessage;

  const SupportCreateTicketUiState({
    this.metadata = const SupportMetadataConfig(),
    this.customerOrders = const [],
    this.attachments = const [],
    this.isLoadingMetadata = false,
    this.isUploadingAttachment = false,
    this.uploadProgress = 0,
    this.isSubmitting = false,
    this.errorMessage,
  });

  SupportCreateTicketUiState copyWith({
    SupportMetadataConfig? metadata,
    List<CustomerOrderEntity>? customerOrders,
    List<SupportAttachmentEntity>? attachments,
    bool? isLoadingMetadata,
    bool? isUploadingAttachment,
    double? uploadProgress,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SupportCreateTicketUiState(
      metadata: metadata ?? this.metadata,
      customerOrders: customerOrders ?? this.customerOrders,
      attachments: attachments ?? this.attachments,
      isLoadingMetadata: isLoadingMetadata ?? this.isLoadingMetadata,
      isUploadingAttachment:
          isUploadingAttachment ?? this.isUploadingAttachment,
      uploadProgress: uploadProgress ?? this.uploadProgress,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class SupportCreateTicketNotifier extends Notifier<SupportCreateTicketUiState> {
  static const _uuid = Uuid();
  String? _pendingIdempotencyKey;

  @override
  SupportCreateTicketUiState build() => const SupportCreateTicketUiState();

  Future<void> loadFormDependencies() async {
    if (state.isLoadingMetadata) return;
    state = state.copyWith(isLoadingMetadata: true, clearError: true);

    try {
      final supportRepo = ref.read(supportRepositoryProvider);
      final ordersRepo = ref.read(ordersRepositoryProvider);
      final isAuth = ref.read(authFoundationProvider).isAuthenticated;

      final results = await Future.wait<dynamic>([
        supportRepo.getCategories(),
        if (isAuth)
          ordersRepo
              .fetchOrders(const CustomerOrdersQuery(page: 1, limit: 25))
              .then<List<CustomerOrderEntity>>((p) => p.items)
              .catchError((_) => const <CustomerOrderEntity>[])
        else
          Future.value(const <CustomerOrderEntity>[]),
      ]);

      state = state.copyWith(
        metadata: results[0] as SupportMetadataConfig,
        customerOrders: results[1] as List<CustomerOrderEntity>,
        isLoadingMetadata: false,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoadingMetadata: false,
        errorMessage: e is ApiException
            ? e.message
            : 'Unable to load support categories.',
      );
    }
  }

  String? validateAttachmentCandidate({
    required String fileName,
    required int fileSizeBytes,
  }) {
    final rules = state.metadata.attachmentRules;
    if (!rules.supported) {
      return 'Attachments are currently disabled.';
    }
    if (state.attachments.length >= rules.maxFiles) {
      return 'Maximum ${rules.maxFiles} attachments allowed per ticket.';
    }
    if (fileSizeBytes <= 0) {
      return 'Selected file is empty.';
    }
    if (fileSizeBytes > rules.maxSizeBytes) {
      final mb = (rules.maxSizeBytes / (1024 * 1024)).toStringAsFixed(0);
      return 'File exceeds the ${mb}MB limit.';
    }
    final ext = fileName.contains('.')
        ? fileName.split('.').last.trim().toLowerCase()
        : '';
    if (!rules.allowedExtensions.contains(ext)) {
      return 'Unsupported file type. Allowed: ${rules.allowedExtensions.join(', ').toUpperCase()}.';
    }
    return null;
  }

  Future<bool> uploadAttachment({
    required String fileName,
    required int fileSizeBytes,
    Uint8List? bytes,
    String? filePath,
  }) async {
    final validationErr = validateAttachmentCandidate(
      fileName: fileName,
      fileSizeBytes: fileSizeBytes,
    );
    if (validationErr != null) {
      state = state.copyWith(errorMessage: validationErr);
      return false;
    }

    state = state.copyWith(
      isUploadingAttachment: true,
      uploadProgress: 0,
      clearError: true,
    );
    try {
      final uploaded =
          await ref.read(supportRepositoryProvider).uploadAttachment(
                fileName: fileName,
                bytes: bytes,
                filePath: filePath,
                onProgress: (p) => state = state.copyWith(uploadProgress: p),
              );
      state = state.copyWith(
        isUploadingAttachment: false,
        uploadProgress: 1.0,
        attachments: [...state.attachments, uploaded],
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isUploadingAttachment: false,
        uploadProgress: 0,
        errorMessage:
            e is ApiException ? e.message : 'Attachment upload failed.',
      );
      return false;
    }
  }

  void removeAttachment(String id) {
    state = state.copyWith(
      attachments: state.attachments.where((a) => a.id != id).toList(),
    );
  }

  void resetFormAttachments() {
    _pendingIdempotencyKey = null;
    state = state.copyWith(attachments: const [], clearError: true);
  }

  Future<SupportTicketEntity?> submitTicket({
    required String category,
    required String subject,
    required String description,
    String priority = 'MEDIUM',
    String? issueTypeId,
    String? orderId,
    String? relatedProductId,
    int? affectedQuantity,
    String? preferredContactMethod,
    String? paymentId,
    String? membershipTransactionId,
  }) async {
    if (state.isSubmitting) return null;

    final cleanSubject = subject.trim();
    final cleanDesc = description.trim();
    if (cleanSubject.length < 3) {
      state = state.copyWith(
        errorMessage: 'Subject must be at least 3 characters.',
      );
      return null;
    }
    if (cleanDesc.length < 5) {
      state = state.copyWith(
        errorMessage: 'Please describe your issue (minimum 5 characters).',
      );
      return null;
    }

    _pendingIdempotencyKey ??= _uuid.v4();
    state = state.copyWith(isSubmitting: true, clearError: true);

    try {
      final created = await ref.read(supportRepositoryProvider).createTicket(
            category: category,
            subject: cleanSubject,
            description: cleanDesc,
            priority: priority,
            issueTypeId: issueTypeId,
            orderId: orderId,
            relatedProductId: relatedProductId,
            affectedQuantity: affectedQuantity,
            preferredContactMethod: preferredContactMethod,
            paymentId: paymentId,
            membershipTransactionId: membershipTransactionId,
            attachments: state.attachments,
            idempotencyKey: _pendingIdempotencyKey,
          );
      _pendingIdempotencyKey = null;
      state = state.copyWith(
        isSubmitting: false,
        attachments: const [],
        clearError: true,
      );
      ref.read(supportTicketsProvider.notifier).upsertTicket(created);
      return created;
    } catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: e is ApiException
            ? e.message
            : 'Unable to submit support request. Please try again.',
      );
      return null;
    }
  }
}

final supportCreateTicketProvider =
    NotifierProvider<SupportCreateTicketNotifier, SupportCreateTicketUiState>(
  SupportCreateTicketNotifier.new,
);

// ---------------------------------------------------------------------------
// FAQ & Help Centre State
// ---------------------------------------------------------------------------

class HelpCentreUiState {
  final List<FaqItemEntity> allFaqs;
  final List<KnowledgeArticleEntity> articles;
  final String selectedCategory;
  final String searchQuery;
  final bool isLoading;
  final bool hasInitialized;
  final String? errorMessage;

  const HelpCentreUiState({
    this.allFaqs = const [],
    this.articles = const [],
    this.selectedCategory = 'All',
    this.searchQuery = '',
    this.isLoading = false,
    this.hasInitialized = false,
    this.errorMessage,
  });

  List<String> get categories {
    final set = <String>{'All'};
    for (final f in allFaqs) {
      if (f.category.trim().isNotEmpty) {
        set.add(f.category.trim());
      }
    }
    return set.toList();
  }

  List<FaqItemEntity> get filteredFaqs {
    final q = searchQuery.trim().toLowerCase();
    return allFaqs.where((f) {
      if (selectedCategory != 'All' &&
          f.category.trim().toLowerCase() != selectedCategory.toLowerCase()) {
        return false;
      }
      if (q.isEmpty) return true;
      return f.question.toLowerCase().contains(q) ||
          f.answer.toLowerCase().contains(q) ||
          f.category.toLowerCase().contains(q);
    }).toList();
  }

  HelpCentreUiState copyWith({
    List<FaqItemEntity>? allFaqs,
    List<KnowledgeArticleEntity>? articles,
    String? selectedCategory,
    String? searchQuery,
    bool? isLoading,
    bool? hasInitialized,
    String? errorMessage,
    bool clearError = false,
  }) {
    return HelpCentreUiState(
      allFaqs: allFaqs ?? this.allFaqs,
      articles: articles ?? this.articles,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      searchQuery: searchQuery ?? this.searchQuery,
      isLoading: isLoading ?? this.isLoading,
      hasInitialized: hasInitialized ?? this.hasInitialized,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class HelpCentreNotifier extends Notifier<HelpCentreUiState> {
  @override
  HelpCentreUiState build() => const HelpCentreUiState();

  Future<void> load({bool forceRefresh = false}) async {
    if (state.isLoading && !forceRefresh) return;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final repo = ref.read(supportRepositoryProvider);
      final results = await Future.wait<dynamic>([
        repo.getFaqs(),
        repo
            .getKnowledgeArticles()
            .catchError((_) => const <KnowledgeArticleEntity>[]),
      ]);
      state = state.copyWith(
        allFaqs: results[0] as List<FaqItemEntity>,
        articles: results[1] as List<KnowledgeArticleEntity>,
        isLoading: false,
        hasInitialized: true,
        clearError: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        hasInitialized: true,
        errorMessage:
            e is ApiException ? e.message : 'Unable to load Help Centre.',
      );
    }
  }

  void setCategory(String cat) {
    state = state.copyWith(selectedCategory: cat);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }
}

final helpCentreProvider =
    NotifierProvider<HelpCentreNotifier, HelpCentreUiState>(
  HelpCentreNotifier.new,
);
