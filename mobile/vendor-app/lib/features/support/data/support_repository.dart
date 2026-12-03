import 'dart:typed_data';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../kyc/domain/kyc_validators.dart';
import 'models/support_models.dart';
import 'support_api_service.dart';

abstract class SupportRepository {
  Future<List<SupportFaqEntry>> fetchFaqs({String? category, String? query});
  Future<List<SupportKnowledgeArticle>> fetchKnowledgeArticles();
  Future<List<VendorSupportTicket>> fetchTickets({
    String? status,
    String? category,
    String? search,
  });
  Future<VendorSupportTicket> fetchTicketById(String ticketId);
  Future<SupportAttachment> uploadAttachment({
    required Uint8List bytes,
    required String fileName,
  });
  Future<VendorSupportTicket> createTicket(CreateSupportTicketPayload payload);
  Future<SupportTicketMessage> addTicketMessage({
    required String ticketId,
    required String text,
    List<SupportAttachment> attachments = const <SupportAttachment>[],
  });
}

class RemoteSupportRepository implements SupportRepository {
  const RemoteSupportRepository(this._apiService);

  final SupportApiService _apiService;

  @override
  Future<List<SupportFaqEntry>> fetchFaqs({String? category, String? query}) =>
      _apiService.fetchFaqs(category: category, query: query);

  @override
  Future<List<SupportKnowledgeArticle>> fetchKnowledgeArticles() =>
      _apiService.fetchKnowledgeArticles();

  @override
  Future<List<VendorSupportTicket>> fetchTickets({
    String? status,
    String? category,
    String? search,
  }) =>
      _apiService.fetchTickets(
        status: status,
        category: category,
        search: search,
      );

  @override
  Future<VendorSupportTicket> fetchTicketById(String ticketId) =>
      _apiService.fetchTicketById(ticketId);

  @override
  Future<SupportAttachment> uploadAttachment({
    required Uint8List bytes,
    required String fileName,
  }) {
    if (bytes.isEmpty || bytes.length > AppConstants.maxUploadFileSizeBytes) {
      throw const AppException(
        kind: AppErrorKind.validation,
        message: 'Attachment file size must be between 1 byte and 5 MB.',
      );
    }
    final detected = KycValidators.detectKycDocumentSignature(bytes);
    if (detected == null) {
      throw const AppException(
        kind: AppErrorKind.validation,
        message: 'Supported attachments are PDF, JPG, PNG, or WEBP files.',
      );
    }
    return _apiService.uploadAttachment(bytes: bytes, fileName: fileName);
  }

  @override
  Future<VendorSupportTicket> createTicket(
    CreateSupportTicketPayload payload,
  ) =>
      _apiService.createTicket(payload);

  @override
  Future<SupportTicketMessage> addTicketMessage({
    required String ticketId,
    required String text,
    List<SupportAttachment> attachments = const <SupportAttachment>[],
  }) =>
      _apiService.addTicketMessage(
        ticketId: ticketId,
        text: text,
        attachments: attachments,
      );
}
