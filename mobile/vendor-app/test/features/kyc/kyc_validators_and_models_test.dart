import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:vendor_app/features/kyc/data/models/kyc_models.dart';
import 'package:vendor_app/features/kyc/domain/kyc_validators.dart';

void main() {
  group('KycValidators - Identity, Tax & Registrations', () {
    test('validates Aadhaar 12-digit format and rejects fake prefixes/repeats',
        () {
      expect(KycValidators.validateAadhaar('').isValid, isFalse);
      expect(KycValidators.validateAadhaar('123456789012').isValid, isFalse);
      expect(KycValidators.validateAadhaar('012345678901').isValid, isFalse);
      expect(KycValidators.validateAadhaar('222222222222').isValid, isFalse);
      expect(KycValidators.validateAadhaar('23456789012').isValid, isFalse);

      final valid = KycValidators.validateAadhaar('2345 6789 0123');
      expect(valid.isValid, isTrue);
      expect(valid.normalized, '234567890123');
    });

    test('validates PAN format and normalizes uppercase', () {
      expect(KycValidators.validatePan('').isValid, isFalse);
      expect(KycValidators.validatePan('ABC123456').isValid, isFalse);

      final valid = KycValidators.validatePan('abcpf1234f');
      expect(valid.isValid, isTrue);
      expect(valid.normalized, 'ABCPF1234F');
    });

    test(
        'validates GSTIN structure, state code, PAN alignment, and Mod-36 checksum',
        () {
      const validPan = 'ABCPF1234F';
      final checksum = KycValidators.computeGstinChecksum('27ABCPF1234F1Z');
      final validGstin = '27ABCPF1234F1Z$checksum';

      final res = KycValidators.validateGstin(
        validGstin,
        expectedPan: validPan,
        strictChecksum: true,
      );
      expect(res.isValid, isTrue);
      expect(res.checksumValid, isTrue);
      expect(res.warning, isNull);

      // Mismatched PAN in GSTIN chars 3-12
      final panMismatch = KycValidators.validateGstin(
        '27ZZZZZ1234F1Z5',
        expectedPan: validPan,
      );
      expect(panMismatch.isValid, isFalse);

      // Invalid state code
      final invalidState = KycValidators.validateGstin('88ABCDE1234F1Z5');
      expect(invalidState.isValid, isFalse);
    });

    test('validates Udyam number and constitution-based Trade License rule',
        () {
      expect(KycValidators.validateUdyamNumber('').isValid, isFalse);
      expect(KycValidators.validateUdyamNumber('UDYAM-12-01').isValid, isFalse);
      expect(
        KycValidators.validateUdyamNumber('udyam-mh-01-0012345').isValid,
        isTrue,
      );

      for (final type in const <String>[
        'PRIVATE_LIMITED',
        'PUBLIC_LIMITED',
        'LLP',
        'PARTNERSHIP',
        'PROPRIETORSHIP',
        'OTHER',
      ]) {
        expect(KycValidators.isTradeLicenseRequired(type), isTrue);
      }
    });
  });

  group('KycValidators - Bank, Warehouses, Masking & Magic Bytes', () {
    test('validates bank fields, confirmation match, and IFSC code', () {
      expect(KycValidators.validateBankName('12345').isValid, isFalse);
      expect(KycValidators.validateBankName('HDFC Bank').isValid, isTrue);

      expect(KycValidators.validateBankAccount('12345').isValid, isFalse);
      expect(
        KycValidators.validateBankAccount('123456789012').isValid,
        isTrue,
      );

      expect(
        KycValidators.validateConfirmBankAccount(
          '123456789012',
          '123456789013',
        ).isValid,
        isFalse,
      );
      expect(
        KycValidators.validateConfirmBankAccount(
          '123456789012',
          '123456789012',
        ).isValid,
        isTrue,
      );

      expect(KycValidators.validateIfsc('HDFC1234567').isValid, isFalse);
      expect(KycValidators.validateIfsc('hdfc0001234').isValid, isTrue);
    });

    test('validates vendor-owned warehouse names for duplicates', () {
      expect(
        KycValidators.validateWarehouseNames(const <String>[
          'Main Yard',
          'main yard',
        ]).isValid,
        isFalse,
      );
      expect(
        KycValidators.validateWarehouseNames(const <String>[
          'Main Yard',
          'West Hub',
        ]).isValid,
        isTrue,
      );
    });

    test('masks Aadhaar, PAN, and Bank Account safely for UI & review', () {
      expect(KycValidators.maskAadhaar('234567890123'), 'XXXX XXXX 0123');
      expect(KycValidators.maskPan('ABCPF1234F'), 'ABCXXXXXXF');
      expect(KycValidators.maskBankAccount('123456789012'), 'XXXX9012');
    });

    test('detects genuine image & PDF magic bytes and rejects forged payloads',
        () {
      final pngBytes = Uint8List.fromList(<int>[
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        0x00,
        0x00,
        0x00,
        0x0D,
      ]);
      final jpgBytes = Uint8List.fromList(<int>[
        0xFF,
        0xD8,
        0xFF,
        0xE0,
        0x00,
        0x10,
        0x4A,
        0x46,
        0x49,
        0x46,
        0x00,
        0x01,
      ]);
      final pdfBytes = Uint8List.fromList('%PDF-1.4\n%MockPDF'.codeUnits);
      final fakeExe = Uint8List.fromList('MZ-EXECUTABLE-SPOOF'.codeUnits);

      expect(KycValidators.detectImageSignature(pngBytes)?.extension, 'png');
      expect(KycValidators.detectImageSignature(jpgBytes)?.extension, 'jpg');
      expect(KycValidators.detectImageSignature(pdfBytes), isNull);
      expect(
          KycValidators.detectKycDocumentSignature(pdfBytes)?.extension, 'pdf');
      expect(KycValidators.detectKycDocumentSignature(fakeExe), isNull);
    });
  });

  group('Phase 4 KYC Models serialization parity', () {
    test('parses KycDocumentRecord with version history and audit entries', () {
      final record = KycDocumentRecord.fromJson(const <String, dynamic>{
        'id': 'doc-101',
        'type': 'GST_CERTIFICATE',
        'title': 'GST Registration Certificate (REG-06)',
        'fileName': 'gst_reg06_v2.pdf',
        'fileSize': 204800,
        'mimeType': 'application/pdf',
        'version': 2,
        'verificationStatus': 'RESUBMISSION_REQUIRED',
        'displayStatus': 'Resubmission Required',
        'rejectionReason': 'Page 2 blurry',
        'identificationNumberMasked': '27ABXXXXXXZ5',
        'previousVersions': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'doc-100',
            'version': 1,
            'fileName': 'gst_reg06_v1.pdf',
            'fileSize': 102400,
            'mimeType': 'application/pdf',
            'verificationStatus': 'REJECTED',
            'rejectionReason': 'Blurry scan',
          },
        ],
        'auditHistory': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'audit-1',
            'action': 'DOCUMENT_REPLACED',
            'version': 2,
            'notes': 'Uploaded high-DPI scan',
          },
        ],
      });

      expect(record.id, 'doc-101');
      expect(record.type, KycDocumentType.gstCertificate);
      expect(record.isRejected, isTrue);
      expect(record.isPdf, isTrue);
      expect(record.version, 2);
      expect(record.previousVersions, hasLength(1));
      expect(record.auditHistory.single.action, 'DOCUMENT_REPLACED');
    });

    test(
        'parses KycRegistrationStatusSnapshot & builds wizard submission payload',
        () {
      final snapshot =
          KycRegistrationStatusSnapshot.fromJson(const <String, dynamic>{
        'accountStatus': 'UNDER_REVIEW',
        'applicationId': 'BLD-VND-2026-0099',
        'gstStatus': 'NOT_REGISTERED',
        'maskedPan': 'ABXXXXXX4F',
        'maskedAadhaar': 'XXXX-XXXX-0123',
        'maskedBankAcc': 'XXXXXXXX9012',
        'kycSummary': <String, dynamic>{
          'verifiedCount': 3,
          'totalApplicable': 4,
          'pendingCount': 1,
          'rejectedCount': 0,
          'isFullyVerified': false,
        },
        'kycDocumentRequests': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'req-1',
            'documentName': 'Trade License',
            'isMandatory': true,
            'documentNumberRequired': true,
            'status': 'NOT_UPLOADED',
          },
        ],
      });

      expect(snapshot.applicationId, 'BLD-VND-2026-0099');
      expect(snapshot.gstStatus, VendorGstStatus.notRegistered);
      expect(snapshot.kycSummary?.verifiedCount, 3);
      expect(snapshot.kycDocumentRequests.single.documentName, 'Trade License');

      const payload = FullRegistrationSubmitPayload(
        ownerName: 'Ramesh Sharma',
        email: 'ramesh@sharmasteel.in',
        phone: '9876543210',
        isEmailVerified: true,
        isPhoneVerified: true,
        legalBusinessName: 'Sharma Steel Traders',
        storeName: 'Sharma Steel',
        businessType: 'WHOLESALER',
        businessRegistrationType: 'PROPRIETORSHIP',
        country: 'India',
        state: 'Maharashtra',
        district: 'Pune',
        city: 'Pune',
        pincode: '411001',
        completeAddress: 'Plot 14 MIDC',
        warehouses: <VendorWarehouseDraft>[
          VendorWarehouseDraft(
            id: 'wh-1',
            warehouseName: 'Pune MIDC Yard',
            city: 'Pune',
            state: 'Maharashtra',
            pincode: '411001',
            isPrimary: true,
          ),
        ],
        aadhaarNumber: '234567890123',
        gstStatus: VendorGstStatus.notRegistered,
        pan: 'ABCDE1234F',
        accountHolderName: 'Ramesh Sharma',
        bankName: 'HDFC Bank',
        accountNumber: '123456789012',
        confirmAccountNumber: '123456789012',
        ifsc: 'HDFC0001234',
        termsAccepted: true,
        privacyAccepted: true,
        currentStep: 5,
      );

      final wizardJson = payload.toWizardDataJson();
      expect(wizardJson['legalBusinessName'], 'Sharma Steel Traders');
      expect((wizardJson['warehouses'] as List).length, 1);
      expect(wizardJson['gstStatus'], 'NOT_REGISTERED');
    });
  });
}
