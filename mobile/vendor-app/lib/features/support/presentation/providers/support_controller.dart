import 'dart:async';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/app_providers.dart';
import '../../../../core/errors/app_exception.dart';
import '../../../../core/socket/socket_events.dart';
import '../../data/models/support_models.dart';
import 'support_providers.dart';

class SupportState extends Equatable {
  const SupportState({
    this.tickets = const <VendorSupportTicket>[],
    this.selectedTicket,
    this.faqs = const <SupportFaqEntry>[],
    this.articles = const <SupportKnowledgeArticle>[],
    this.statusFilter = 'ALL',
    this.categoryFilter = 'ALL',
    this.searchQuery = '',
    this.sortNewestFirst = true,
    this.faqCategory = 'All',
    this.faqSearch = '',
    this.isLoadingTickets = false,
    this.isLoadingDetail = false,
    this.isLoadingFaqs = false,
    this.isCreating = false,
    this.isSendingReply = false,
    this.isUploadingAttachment = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final List<VendorSupportTicket> tickets;
  final VendorSupportTicket? selectedTicket;
  final List<SupportFaqEntry> faqs;
  final List<SupportKnowledgeArticle> articles;
  final String statusFilter;
  final String categoryFilter;
  final String searchQuery;
  final bool sortNewestFirst;
  final String faqCategory;
  final String faqSearch;
  final bool isLoadingTickets;
  final bool isLoadingDetail;
  final bool isLoadingFaqs;
  final bool isCreating;
  final bool isSendingReply;
  final bool isUploadingAttachment;
  final String? errorMessage;
  final String? feedbackMessage;

  List<VendorSupportTicket> get visibleTickets {
    var list = tickets;
    if (statusFilter != 'ALL') {
      list = list
          .where((t) => t.status.toUpperCase() == statusFilter.toUpperCase())
          .toList();
    }
    if (categoryFilter != 'ALL') {
      list = list
          .where(
            (t) => t.category.toUpperCase() == categoryFilter.toUpperCase(),
          )
          .toList();
    }
    final q = searchQuery.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where(
            (t) =>
                t.ticketNumber.toLowerCase().contains(q) ||
                t.id.toLowerCase().contains(q) ||
                t.subject.toLowerCase().contains(q) ||
                t.category.toLowerCase().contains(q),
          )
          .toList();
    }
    final sorted = List<VendorSupportTicket>.from(list);
    sorted.sort((a, b) {
      final left = a.updatedAt.isNotEmpty ? a.updatedAt : a.createdAt;
      final right = b.updatedAt.isNotEmpty ? b.updatedAt : b.createdAt;
      return sortNewestFirst ? right.compareTo(left) : left.compareTo(right);
    });
    return sorted;
  }

  List<String> get availableFaqCategories {
    final cats = <String>{'All'};
    for (final f in faqs) {
      if (f.category.isNotEmpty) cats.add(f.category);
    }
    return cats.toList(growable: false);
  }

  List<SupportFaqEntry> get visibleFaqs {
    var list = faqs;
    if (faqCategory != 'All') {
      list = list
          .where((f) => f.category.toLowerCase() == faqCategory.toLowerCase())
          .toList();
    }
    final q = faqSearch.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where(
            (f) =>
                f.question.toLowerCase().contains(q) ||
                f.answer.toLowerCase().contains(q) ||
                f.category.toLowerCase().contains(q),
          )
          .toList();
    }
    return list;
  }

  SupportState copyWith({
    List<VendorSupportTicket>? tickets,
    VendorSupportTicket? selectedTicket,
    bool clearSelected = false,
    List<SupportFaqEntry>? faqs,
    List<SupportKnowledgeArticle>? articles,
    String? statusFilter,
    String? categoryFilter,
    String? searchQuery,
    bool? sortNewestFirst,
    String? faqCategory,
    String? faqSearch,
    bool? isLoadingTickets,
    bool? isLoadingDetail,
    bool? isLoadingFaqs,
    bool? isCreating,
    bool? isSendingReply,
    bool? isUploadingAttachment,
    String? errorMessage,
    bool clearError = false,
    String? feedbackMessage,
    bool clearFeedback = false,
  }) {
    return SupportState(
      tickets: tickets ?? this.tickets,
      selectedTicket:
          clearSelected ? null : (selectedTicket ?? this.selectedTicket),
      faqs: faqs ?? this.faqs,
      articles: articles ?? this.articles,
      statusFilter: statusFilter ?? this.statusFilter,
      categoryFilter: categoryFilter ?? this.categoryFilter,
      searchQuery: searchQuery ?? this.searchQuery,
      sortNewestFirst: sortNewestFirst ?? this.sortNewestFirst,
      faqCategory: faqCategory ?? this.faqCategory,
      faqSearch: faqSearch ?? this.faqSearch,
      isLoadingTickets: isLoadingTickets ?? this.isLoadingTickets,
      isLoadingDetail: isLoadingDetail ?? this.isLoadingDetail,
      isLoadingFaqs: isLoadingFaqs ?? this.isLoadingFaqs,
      isCreating: isCreating ?? this.isCreating,
      isSendingReply: isSendingReply ?? this.isSendingReply,
      isUploadingAttachment:
          isUploadingAttachment ?? this.isUploadingAttachment,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage:
          clearFeedback ? null : (feedbackMessage ?? this.feedbackMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        tickets,
        selectedTicket,
        faqs,
        articles,
        statusFilter,
        categoryFilter,
        searchQuery,
        sortNewestFirst,
        faqCategory,
        faqSearch,
        isLoadingTickets,
        isLoadingDetail,
        isLoadingFaqs,
        isCreating,
        isSendingReply,
        isUploadingAttachment,
        errorMessage,
        feedbackMessage,
      ];
}

class SupportController extends Notifier<SupportState> {
  StreamSubscription<SocketEventEnvelope>? _socketSub;
  bool _socketAttached = false;

  @override
  SupportState build() {
    if (!_socketAttached) {
      _socketAttached = true;
      try {
        final socket = ref.read(socketServiceProvider);
        _socketSub = socket.events.listen((event) {
          if (event.eventName == SocketEvents.supportTicketUpdated ||
              event.eventName == SocketEvents.notificationCreated) {
            unawaited(loadTickets(silent: true));
            final current = state.selectedTicket;
            if (current != null) {
              unawaited(loadTicketDetail(current.id, silent: true));
            }
          }
        });
      } catch (_) {
        // Safe in isolated unit tests without live socket stream.
      }
      ref.onDispose(() {
        _socketSub?.cancel();
        _socketAttached = false;
      });
    }
    return const SupportState();
  }

  Future<void> loadTickets({bool silent = false}) async {
    if (!silent) {
      state = state.copyWith(isLoadingTickets: true, clearError: true);
    }
    try {
      final list = await ref.read(supportRepositoryProvider).fetchTickets();
      state = state.copyWith(
        tickets: list,
        isLoadingTickets: false,
      );
    } on AppException catch (err) {
      state = state.copyWith(
        isLoadingTickets: false,
        errorMessage: err.message,
      );
    } catch (_) {
      state = state.copyWith(
        isLoadingTickets: false,
        errorMessage: 'Unable to load support tickets.',
      );
    }
  }

  Future<void> loadTicketDetail(String ticketId, {bool silent = false}) async {
    if (!silent) {
      state = state.copyWith(isLoadingDetail: true, clearError: true);
    }
    try {
      final ticket =
          await ref.read(supportRepositoryProvider).fetchTicketById(ticketId);
      final updatedList = state.tickets.any((t) => t.id == ticket.id)
          ? state.tickets
              .map((t) => t.id == ticket.id ? ticket : t)
              .toList(growable: false)
          : <VendorSupportTicket>[ticket, ...state.tickets];
      state = state.copyWith(
        selectedTicket: ticket,
        tickets: updatedList,
        isLoadingDetail: false,
      );
    } on AppException catch (err) {
      state = state.copyWith(
        isLoadingDetail: false,
        errorMessage: err.message,
      );
    } catch (_) {
      state = state.copyWith(
        isLoadingDetail: false,
        errorMessage: 'Unable to load support ticket details.',
      );
    }
  }

  Future<void> loadHelpContent() async {
    state = state.copyWith(isLoadingFaqs: true, clearError: true);
    final repo = ref.read(supportRepositoryProvider);
    try {
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        repo.fetchFaqs(),
        repo
            .fetchKnowledgeArticles()
            .catchError((_) => const <SupportKnowledgeArticle>[]),
      ]);
      state = state.copyWith(
        faqs: results[0] as List<SupportFaqEntry>,
        articles: results[1] as List<SupportKnowledgeArticle>,
        isLoadingFaqs: false,
      );
    } on AppException catch (err) {
      state = state.copyWith(isLoadingFaqs: false, errorMessage: err.message);
    } catch (_) {
      state = state.copyWith(
        isLoadingFaqs: false,
        errorMessage: 'Unable to load Help Centre content.',
      );
    }
  }

  Future<SupportAttachment?> uploadAttachment({
    required Uint8List bytes,
    required String fileName,
  }) async {
    state = state.copyWith(isUploadingAttachment: true, clearError: true);
    try {
      final att = await ref
          .read(supportRepositoryProvider)
          .uploadAttachment(bytes: bytes, fileName: fileName);
      state = state.copyWith(
        isUploadingAttachment: false,
        feedbackMessage: 'Attachment uploaded: ${att.fileName}',
      );
      return att;
    } on AppException catch (err) {
      state = state.copyWith(
        isUploadingAttachment: false,
        errorMessage: err.message,
      );
      return null;
    } catch (_) {
      state = state.copyWith(
        isUploadingAttachment: false,
        errorMessage: 'Attachment upload failed.',
      );
      return null;
    }
  }

  Future<VendorSupportTicket?> createTicket(
    CreateSupportTicketPayload payload,
  ) async {
    if (state.isCreating) return null;
    state = state.copyWith(
      isCreating: true,
      clearError: true,
      clearFeedback: true,
    );
    try {
      final created =
          await ref.read(supportRepositoryProvider).createTicket(payload);
      state = state.copyWith(
        tickets: <VendorSupportTicket>[created, ...state.tickets],
        selectedTicket: created,
        isCreating: false,
        feedbackMessage:
            'Support ticket ${created.ticketNumber} submitted. Partner response SLA: 4 business hours.',
      );
      return created;
    } on AppException catch (err) {
      state = state.copyWith(isCreating: false, errorMessage: err.message);
      return null;
    } catch (_) {
      state = state.copyWith(
        isCreating: false,
        errorMessage: 'Unable to submit support ticket.',
      );
      return null;
    }
  }

  Future<bool> sendReply({
    required String ticketId,
    required String text,
    List<SupportAttachment> attachments = const <SupportAttachment>[],
  }) async {
    if (state.isSendingReply || text.trim().isEmpty) return false;
    state = state.copyWith(
      isSendingReply: true,
      clearError: true,
      clearFeedback: true,
    );
    try {
      await ref.read(supportRepositoryProvider).addTicketMessage(
            ticketId: ticketId,
            text: text.trim(),
            attachments: attachments,
          );
      await loadTicketDetail(ticketId, silent: true);
      state = state.copyWith(
        isSendingReply: false,
        feedbackMessage: 'Reply sent.',
      );
      return true;
    } on AppException catch (err) {
      state = state.copyWith(
        isSendingReply: false,
        errorMessage: err.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSendingReply: false,
        errorMessage: 'Failed to send reply.',
      );
      return false;
    }
  }

  void setStatusFilter(String status) {
    state = state.copyWith(statusFilter: status);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void toggleSortOrder() {
    state = state.copyWith(sortNewestFirst: !state.sortNewestFirst);
  }

  void setFaqCategory(String category) {
    state = state.copyWith(faqCategory: category);
  }

  void setFaqSearch(String search) {
    state = state.copyWith(faqSearch: search);
  }

  void clearMessages() {
    state = state.copyWith(clearError: true, clearFeedback: true);
  }
}

final supportControllerProvider =
    NotifierProvider<SupportController, SupportState>(
  SupportController.new,
);
