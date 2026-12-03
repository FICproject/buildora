import 'dart:async';
import 'dart:typed_data';
import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/socket/socket_config.dart';
import '../../../../core/socket/socket_service.dart';
import '../../../../shared/providers/core_providers.dart';
import '../../data/datasources/support_remote_datasource.dart';
import '../../data/repositories/support_repository_impl.dart';
import '../../domain/entities/support_entities.dart';
import '../../domain/repositories/support_repository.dart';

final supportRemoteDataSourceProvider =
    Provider<SupportRemoteDataSource>((ref) {
  return SupportRemoteDataSource(ref.watch(apiClientProvider));
});

final supportRepositoryProvider = Provider<SupportRepository>((ref) {
  return SupportRepositoryImpl(ref.watch(supportRemoteDataSourceProvider));
});

final supportEnableSocketProvider = Provider<bool>((ref) => true);

class SupportState extends Equatable {
  final bool isLoading;
  final bool isRefreshing;
  final bool isLoadingDetail;
  final bool isSubmittingTicket;
  final bool isSendingReply;
  final bool isLoadingHelpCentre;
  final String statusFilter;
  final String searchQuery;
  final String faqCategoryFilter;
  final String faqSearchQuery;
  final SupportMetadataSnapshot? metadata;
  final List<SupportTicketEntity> tickets;
  final SupportTicketsPagination? pagination;
  final SupportTicketEntity? selectedTicket;
  final List<FaqItemEntity> faqs;
  final List<KnowledgeArticleEntity> articles;
  final String? errorMessage;
  final String? detailErrorMessage;
  final String? actionErrorMessage;

  const SupportState({
    this.isLoading = false,
    this.isRefreshing = false,
    this.isLoadingDetail = false,
    this.isSubmittingTicket = false,
    this.isSendingReply = false,
    this.isLoadingHelpCentre = false,
    this.statusFilter = 'ALL',
    this.searchQuery = '',
    this.faqCategoryFilter = 'ALL',
    this.faqSearchQuery = '',
    this.metadata,
    this.tickets = const <SupportTicketEntity>[],
    this.pagination,
    this.selectedTicket,
    this.faqs = const <FaqItemEntity>[],
    this.articles = const <KnowledgeArticleEntity>[],
    this.errorMessage,
    this.detailErrorMessage,
    this.actionErrorMessage,
  });

  bool get hasMore => pagination?.hasMore == true;

  SupportState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    bool? isLoadingDetail,
    bool? isSubmittingTicket,
    bool? isSendingReply,
    bool? isLoadingHelpCentre,
    String? statusFilter,
    String? searchQuery,
    String? faqCategoryFilter,
    String? faqSearchQuery,
    SupportMetadataSnapshot? metadata,
    List<SupportTicketEntity>? tickets,
    SupportTicketsPagination? pagination,
    SupportTicketEntity? selectedTicket,
    List<FaqItemEntity>? faqs,
    List<KnowledgeArticleEntity>? articles,
    String? errorMessage,
    bool clearError = false,
    String? detailErrorMessage,
    bool clearDetailError = false,
    String? actionErrorMessage,
    bool clearActionError = false,
  }) {
    return SupportState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isLoadingDetail: isLoadingDetail ?? this.isLoadingDetail,
      isSubmittingTicket: isSubmittingTicket ?? this.isSubmittingTicket,
      isSendingReply: isSendingReply ?? this.isSendingReply,
      isLoadingHelpCentre: isLoadingHelpCentre ?? this.isLoadingHelpCentre,
      statusFilter: statusFilter ?? this.statusFilter,
      searchQuery: searchQuery ?? this.searchQuery,
      faqCategoryFilter: faqCategoryFilter ?? this.faqCategoryFilter,
      faqSearchQuery: faqSearchQuery ?? this.faqSearchQuery,
      metadata: metadata ?? this.metadata,
      tickets: tickets ?? this.tickets,
      pagination: pagination ?? this.pagination,
      selectedTicket: selectedTicket ?? this.selectedTicket,
      faqs: faqs ?? this.faqs,
      articles: articles ?? this.articles,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      detailErrorMessage: clearDetailError
          ? null
          : (detailErrorMessage ?? this.detailErrorMessage),
      actionErrorMessage: clearActionError
          ? null
          : (actionErrorMessage ?? this.actionErrorMessage),
    );
  }

  @override
  List<Object?> get props => [
        isLoading,
        isRefreshing,
        isLoadingDetail,
        isSubmittingTicket,
        isSendingReply,
        isLoadingHelpCentre,
        statusFilter,
        searchQuery,
        faqCategoryFilter,
        faqSearchQuery,
        metadata,
        tickets,
        pagination,
        selectedTicket,
        faqs,
        articles,
        errorMessage,
        detailErrorMessage,
        actionErrorMessage,
      ];
}

class SupportController extends Notifier<SupportState> {
  SocketService? _attachedSocket;
  bool _socketAttached = false;

  @override
  SupportState build() {
    ref.listen(authSessionProvider, (prev, next) {
      final loggedOut = !next.isAuthenticated;
      final switched = prev?.partnerId != null &&
          next.partnerId != null &&
          prev!.partnerId != next.partnerId;
      if (loggedOut || switched) {
        _detachSocketListeners();
        state = const SupportState();
      }
    });
    ref.onDispose(_detachSocketListeners);
    return const SupportState();
  }

  Future<void> initialize() async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated) return;

    await Future.wait([
      loadMetadata(),
      _loadTicketsPage1(showSpinner: state.tickets.isEmpty),
    ]);
    if (!ref.mounted) return;
    await _ensureSocketConnected();
  }

  Future<void> refresh() async {
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated) return;
    await _loadTicketsPage1(showSpinner: false, markRefreshing: true);
  }

  Future<void> loadMetadata() async {
    if (state.metadata != null) return;
    try {
      final meta =
          await ref.read(supportRepositoryProvider).fetchSupportMetadata();
      if (!ref.mounted) return;
      state = state.copyWith(metadata: meta);
    } catch (_) {
      // Fall back gracefully; ticket list still works.
    }
  }

  Future<void> setStatusFilter(String status) async {
    if (state.statusFilter == status) return;
    state = state.copyWith(statusFilter: status, clearError: true);
    await _loadTicketsPage1(showSpinner: true);
  }

  Future<void> applySearch(String query) async {
    state = state.copyWith(searchQuery: query, clearError: true);
    await _loadTicketsPage1(showSpinner: true);
  }

  Future<void> loadTicketDetail(String ticketId) async {
    state = state.copyWith(isLoadingDetail: true, clearDetailError: true);
    try {
      final detail =
          await ref.read(supportRepositoryProvider).fetchTicketDetail(ticketId);
      if (!ref.mounted) return;
      final updatedList =
          state.tickets.map((t) => t.id == detail.id ? detail : t).toList();
      state = state.copyWith(
        isLoadingDetail: false,
        selectedTicket: detail,
        tickets: updatedList,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoadingDetail: false,
        detailErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
    }
  }

  Future<SupportAttachmentEntity?> uploadAttachment({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    state = state.copyWith(clearActionError: true);
    try {
      return await ref.read(supportRepositoryProvider).uploadAttachment(
            fileName: fileName,
            bytes: bytes,
            mimeType: mimeType,
          );
    } catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        actionErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      return null;
    }
  }

  Future<SupportTicketEntity?> createTicket({
    required String category,
    required String subject,
    required String description,
    String priority = 'MEDIUM',
    String? orderId,
    String? vendorOrderId,
    List<SupportAttachmentEntity> attachments = const [],
    required String idempotencyKey,
  }) async {
    if (state.isSubmittingTicket) return null;
    state = state.copyWith(
      isSubmittingTicket: true,
      clearActionError: true,
    );
    try {
      final created = await ref.read(supportRepositoryProvider).createTicket(
            category: category,
            subject: subject,
            description: description,
            priority: priority,
            orderId: orderId,
            vendorOrderId: vendorOrderId,
            attachments: attachments,
            idempotencyKey: idempotencyKey,
          );
      if (!ref.mounted) return created;
      final exists = state.tickets.any((t) => t.id == created.id);
      state = state.copyWith(
        isSubmittingTicket: false,
        selectedTicket: created,
        tickets: exists ? state.tickets : [created, ...state.tickets],
      );
      return created;
    } catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isSubmittingTicket: false,
        actionErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      return null;
    }
  }

  Future<bool> addReply({
    required String ticketId,
    required String message,
    List<SupportAttachmentEntity> attachments = const [],
  }) async {
    if (state.isSendingReply) return false;
    state = state.copyWith(isSendingReply: true, clearActionError: true);
    try {
      final updated =
          await ref.read(supportRepositoryProvider).addTicketMessage(
                ticketId: ticketId,
                message: message,
                attachments: attachments,
              );
      if (!ref.mounted) return true;
      final nextTickets =
          state.tickets.map((t) => t.id == updated.id ? updated : t).toList();
      state = state.copyWith(
        isSendingReply: false,
        selectedTicket: updated,
        tickets: nextTickets,
      );
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isSendingReply: false,
        actionErrorMessage: ErrorMapper.toSafeUserMessage(e),
      );
      return false;
    }
  }

  Future<void> loadHelpCentre({
    String? category,
    String? query,
  }) async {
    final nextCat = category ?? state.faqCategoryFilter;
    final nextQuery = query ?? state.faqSearchQuery;
    state = state.copyWith(
      isLoadingHelpCentre: true,
      faqCategoryFilter: nextCat,
      faqSearchQuery: nextQuery,
      clearError: true,
    );
    try {
      final repo = ref.read(supportRepositoryProvider);
      final res = await Future.wait([
        repo.fetchFaqs(category: nextCat, query: nextQuery),
        repo.fetchKnowledgeArticles(),
      ]);
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoadingHelpCentre: false,
        faqs: res[0] as List<FaqItemEntity>,
        articles: res[1] as List<KnowledgeArticleEntity>,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoadingHelpCentre: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
    }
  }

  Future<void> _loadTicketsPage1({
    required bool showSpinner,
    bool markRefreshing = false,
  }) async {
    state = state.copyWith(
      isLoading: showSpinner,
      isRefreshing: markRefreshing,
      clearError: true,
    );
    try {
      final snap = await ref.read(supportRepositoryProvider).fetchTickets(
            status: state.statusFilter,
            search: state.searchQuery,
            page: 1,
          );
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        tickets: snap.items,
        pagination: snap.meta,
        clearError: true,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        isRefreshing: false,
        errorMessage: ErrorMapper.toSafeUserMessage(e),
      );
    }
  }

  Future<void> _ensureSocketConnected() async {
    if (!ref.mounted || !ref.read(supportEnableSocketProvider)) return;
    final socket = ref.read(socketServiceProvider);
    _attachSocketListeners(socket);

    if (socket.currentState == SocketConnectionState.disconnected ||
        socket.currentState == SocketConnectionState.error) {
      final token = await ref.read(tokenStorageProvider).getAccessToken();
      if (!ref.mounted) return;
      if (token != null && token.isNotEmpty) {
        socket.connect(authToken: token);
      }
    }
  }

  void _attachSocketListeners(SocketService socket) {
    if (_socketAttached) return;
    _socketAttached = true;
    _attachedSocket = socket;
    socket.on(SocketConfig.eventSupportTicketUpdated, _onTicketUpdatedEvent);
  }

  void _onTicketUpdatedEvent(dynamic data) {
    if (!ref.mounted) return;
    final auth = ref.read(authSessionProvider);
    if (!auth.isAuthenticated) return;
    unawaited(_loadTicketsPage1(showSpinner: false, markRefreshing: false));
    if (state.selectedTicket != null && data is Map) {
      final tid = data['ticketId']?.toString();
      if (tid == state.selectedTicket!.id) {
        unawaited(loadTicketDetail(tid!));
      }
    }
  }

  void _detachSocketListeners() {
    if (_socketAttached && _attachedSocket != null) {
      _attachedSocket!.off(
        SocketConfig.eventSupportTicketUpdated,
        _onTicketUpdatedEvent,
      );
    }
    _attachedSocket = null;
    _socketAttached = false;
  }
}

final supportControllerProvider =
    NotifierProvider<SupportController, SupportState>(
  SupportController.new,
);
