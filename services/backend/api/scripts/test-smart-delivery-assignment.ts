import assert from 'node:assert/strict';
import {
  vehicleEligibilityService,
  OrderLoadRequirements,
} from '../src/modules/delivery/services/vehicle-eligibility.service';
import { deliveryDispatchOfferService } from '../src/modules/delivery/services/delivery-dispatch-offer.service';
import {
  DeliveryPartnerProfileRecord,
  deliveryPartnerPersistenceService,
} from '../src/modules/delivery-partners/services/delivery-partner-persistence.service';

function makePartner(
  id: string,
  vehicleType: string,
  overrides: Partial<DeliveryPartnerProfileRecord> & {
    dlExpiry?: string;
    rcStatus?: string;
    insStatus?: string;
    rcMaxPayloadKg?: number;
  } = {}
): DeliveryPartnerProfileRecord {
  const futureDate = new Date(Date.now() + 365 * 24 * 60 * 60 * 1000).toISOString();
  return {
    id,
    tenantId: 'tenant-test',
    fullName: `Partner ${id}`,
    phone: '+919900000000',
    status: overrides.status ?? 'ACTIVE',
    kycStatus: overrides.kycStatus ?? 'APPROVED',
    availabilityStatus: overrides.availabilityStatus ?? 'ONLINE',
    vehicleDetails: {
      vehicleType,
      vehicleLabel: vehicleType,
      registrationNumber: `KA-01-TEST-${id}`,
      maxWeightKg: overrides.rcMaxPayloadKg,
      ...(overrides.vehicleDetails || {}),
    } as any,
    drivingLicence: {
      number: `DL-${id}`,
      expiryDate: overrides.dlExpiry ?? futureDate,
    } as any,
    kycDocuments: [
      {
        docType: 'VEHICLE_RC',
        verificationStatus: overrides.rcStatus ?? 'APPROVED',
      } as any,
      {
        docType: 'INSURANCE',
        verificationStatus: overrides.insStatus ?? 'APPROVED',
      } as any,
    ],
    createdAt: new Date().toISOString(),
    updatedAt: new Date().toISOString(),
  } as DeliveryPartnerProfileRecord;
}

async function runTests() {
  const results: Array<{ id: number; name: string; passed: boolean }> = [];
  const runCase = async (id: number, name: string, fn: () => Promise<void> | void) => {
    await fn();
    results.push({ id, name, passed: true });
    console.log(`PASS [${id}/15] ${name}`);
  };

  const p2W = makePartner('p-2w', 'TWO_WHEELER');
  const p3W = makePartner('p-3w', 'MINI_TRUCK'); // Three Wheeler / Cargo Auto
  const pAce = makePartner('p-ace', 'TATA_ACE');
  const pPickup = makePartner('p-pickup', 'PICKUP_VEHICLE');
  const pLCV = makePartner('p-lcv', 'LIGHT_COMMERCIAL_VEHICLE');
  const pHCV = makePartner('p-hcv', 'HEAVY_GOODS_VEHICLE');
  const fleet = [p2W, p3W, pAce, pPickup, pLCV, pHCV];
  for (const p of fleet) {
    (deliveryPartnerPersistenceService as any).memoryById.set(p.id, p);
  }

  // 1. Small order (10 kg) -> Two Wheeler eligible & selected
  await runCase(1, 'Small order (10 kg) selects Two Wheeler', () => {
    const load: OrderLoadRequirements = {
      totalWeightKg: 10,
      packageCount: 1,
      maxItemLengthCm: 30,
      maxItemWidthCm: 20,
      maxItemHeightCm: 15,
      categories: ['Hardware'],
      requiresManualReview: false,
    };
    const { ranked } = deliveryDispatchOfferService.rankEligiblePartners(fleet, load);
    assert.ok(ranked.length >= 1);
    assert.equal(ranked[0].partner.id, 'p-2w');
  });

  // 2. Medium order (350 kg) -> Two Wheeler excluded, Three Wheeler / Cargo Auto selected
  await runCase(2, 'Medium order (350 kg) excludes Two Wheeler and selects Cargo Auto', () => {
    const load: OrderLoadRequirements = {
      totalWeightKg: 350,
      packageCount: 7,
      maxItemLengthCm: 100,
      maxItemWidthCm: 80,
      maxItemHeightCm: 60,
      categories: ['Cement'],
      requiresManualReview: false,
    };
    const { ranked, ineligible } = deliveryDispatchOfferService.rankEligiblePartners(fleet, load);
    assert.ok(ineligible.some((i) => i.partnerId === 'p-2w'));
    assert.equal(ranked[0].partner.id, 'p-3w');
  });

  // 3. Heavy order (900 kg) -> Tata Ace / Pickup eligible, 2W & 3W excluded
  await runCase(3, 'Heavy order (900 kg) excludes 2W/3W and selects Tata Ace / Pickup', () => {
    const load: OrderLoadRequirements = {
      totalWeightKg: 900,
      packageCount: 18,
      maxItemLengthCm: 150,
      maxItemWidthCm: 100,
      maxItemHeightCm: 80,
      categories: ['Cement'],
      requiresManualReview: false,
    };
    const { ranked, ineligible } = deliveryDispatchOfferService.rankEligiblePartners(fleet, load);
    assert.ok(ineligible.some((i) => i.partnerId === 'p-2w'));
    assert.ok(ineligible.some((i) => i.partnerId === 'p-3w'));
    assert.ok(['p-ace', 'p-pickup'].includes(ranked[0].partner.id));
  });

  // 4. Very heavy construction material order (4,000 kg) -> HCV selected (LCV 3,500 kg excluded)
  await runCase(4, 'Very heavy order (4,000 kg) selects HCV and excludes lighter vehicles', () => {
    const load: OrderLoadRequirements = {
      totalWeightKg: 4000,
      packageCount: 80,
      maxItemLengthCm: 350,
      maxItemWidthCm: 180,
      maxItemHeightCm: 150,
      categories: ['Steel & TMT'],
      requiresManualReview: false,
    };
    const { ranked } = deliveryDispatchOfferService.rankEligiblePartners(fleet, load);
    assert.equal(ranked.length, 1);
    assert.equal(ranked[0].partner.id, 'p-hcv');
  });

  // 5. Unapproved partner -> excluded
  await runCase(5, 'Unapproved partner excluded from dispatch', () => {
    const unapproved = makePartner('p-unapp', 'TATA_ACE', {
      status: 'PENDING_APPROVAL',
      kycStatus: 'PENDING',
    });
    const load: OrderLoadRequirements = {
      totalWeightKg: 100,
      packageCount: 2,
      maxItemLengthCm: 50,
      maxItemWidthCm: 40,
      maxItemHeightCm: 40,
      categories: [],
      requiresManualReview: false,
    };
    const res = vehicleEligibilityService.evaluatePartnerEligibility(unapproved, load, 0);
    assert.equal(res.eligible, false);
  });

  // 6. Expired Driving Licence -> excluded
  await runCase(6, 'Expired Driving Licence excludes partner', () => {
    const expiredDl = makePartner('p-expdl', 'TATA_ACE', {
      dlExpiry: '2020-01-01T00:00:00.000Z',
    });
    const load: OrderLoadRequirements = {
      totalWeightKg: 100,
      packageCount: 2,
      maxItemLengthCm: 50,
      maxItemWidthCm: 40,
      maxItemHeightCm: 40,
      categories: [],
      requiresManualReview: false,
    };
    const res = vehicleEligibilityService.evaluatePartnerEligibility(expiredDl, load, 0);
    assert.equal(res.eligible, false);
    assert.ok(res.reasons.some((r) => r.toLowerCase().includes('licence')));
  });

  // 7. Unapproved RC / Insurance -> excluded
  await runCase(7, 'Unapproved Insurance or RC excludes partner', () => {
    const badIns = makePartner('p-badins', 'TATA_ACE', { insStatus: 'PENDING' });
    const badRc = makePartner('p-badrc', 'TATA_ACE', { rcStatus: 'REJECTED' });
    const load: OrderLoadRequirements = {
      totalWeightKg: 100,
      packageCount: 2,
      maxItemLengthCm: 50,
      maxItemWidthCm: 40,
      maxItemHeightCm: 40,
      categories: [],
      requiresManualReview: false,
    };
    assert.equal(vehicleEligibilityService.evaluatePartnerEligibility(badIns, load, 0).eligible, false);
    assert.equal(vehicleEligibilityService.evaluatePartnerEligibility(badRc, load, 0).eligible, false);
  });

  // 8. Order exceeding RC / lower-of capacity -> excluded
  await runCase(8, 'Lower-of RC capacity limit enforced over category ceiling', () => {
    const restrictedAce = makePartner('p-ace-600', 'TATA_ACE', { rcMaxPayloadKg: 600 });
    const load: OrderLoadRequirements = {
      totalWeightKg: 700,
      packageCount: 14,
      maxItemLengthCm: 100,
      maxItemWidthCm: 80,
      maxItemHeightCm: 80,
      categories: [],
      requiresManualReview: false,
    };
    const res = vehicleEligibilityService.evaluatePartnerEligibility(restrictedAce, load, 0);
    assert.equal(res.eligible, false);
    assert.equal(res.effectiveMaxWeightKg, 600);
  });

  // 9. Partner rejects request -> advances to next eligible partner
  await runCase(9, 'Partner rejection auto-advances to next ranked partner', async () => {
    const voId = 'vo-test-reject-1';
    await deliveryDispatchOfferService.deleteOfferForTest(voId);
    const load: OrderLoadRequirements = {
      totalWeightKg: 15,
      packageCount: 1,
      maxItemLengthCm: 30,
      maxItemWidthCm: 20,
      maxItemHeightCm: 15,
      categories: [],
      requiresManualReview: false,
    };
    const init = await deliveryDispatchOfferService.initiateRankedDispatch(
      { id: voId, orderNumber: 'BLD-TEST-9', tenantId: 'tenant-test' },
      load,
      [p2W, p3W, pAce]
    );
    const firstTarget = init.offer.currentTargetPartnerId!;
    assert.equal(firstTarget, 'p-2w');

    const afterReject = await deliveryDispatchOfferService.recordPartnerRejection(
      { id: voId, orderNumber: 'BLD-TEST-9' },
      'tenant-test',
      firstTarget,
      'Traffic delay'
    );
    assert.equal(afterReject.status, 'OPEN');
    assert.equal(afterReject.assignmentState, 'REQUEST_SENT');
    assert.notEqual(afterReject.currentTargetPartnerId, firstTarget);
    assert.equal(afterReject.attemptCount, 2);
    await deliveryDispatchOfferService.deleteOfferForTest(voId);
  });

  // 10. Request timeout -> advances to next eligible partner
  await runCase(10, 'Request expiry auto-advances to next ranked partner', async () => {
    const voId = 'vo-test-expire-1';
    await deliveryDispatchOfferService.deleteOfferForTest(voId);
    const load: OrderLoadRequirements = {
      totalWeightKg: 15,
      packageCount: 1,
      maxItemLengthCm: 30,
      maxItemWidthCm: 20,
      maxItemHeightCm: 15,
      categories: [],
      requiresManualReview: false,
    };
    const init = await deliveryDispatchOfferService.initiateRankedDispatch(
      { id: voId, orderNumber: 'BLD-TEST-10', tenantId: 'tenant-test' },
      load,
      [p2W, p3W]
    );
    await deliveryDispatchOfferService.setOfferExpiresAtForTest(
      voId,
      new Date(Date.now() - 5000).toISOString()
    );
    const refreshed = await deliveryDispatchOfferService.refreshExpiryIfElapsed({
      ...init.offer,
      expiresAt: new Date(Date.now() - 5000).toISOString(),
    });
    assert.equal(refreshed.status, 'OPEN');
    assert.equal(refreshed.assignmentState, 'REQUEST_SENT');
    assert.equal(refreshed.currentTargetPartnerId, 'p-3w');
    await deliveryDispatchOfferService.deleteOfferForTest(voId);
  });

  // 11. Concurrent acceptance protected by withClaimLock
  await runCase(11, 'Atomic claim lock prevents simultaneous double-acceptance', async () => {
    const voId = 'vo-test-race-1';
    await deliveryDispatchOfferService.deleteOfferForTest(voId);
    let claimedBy: string | null = null;
    const tryClaim = (pid: string) =>
      deliveryDispatchOfferService.withClaimLock(voId, async () => {
        if (claimedBy) {
          return { won: false, claimedBy };
        }
        await new Promise((r) => setTimeout(r, 20));
        claimedBy = pid;
        await deliveryDispatchOfferService.markAssigned(voId, 'BLD-TEST-11', 'tenant-test', pid);
        return { won: true, claimedBy };
      });
    const [r1, r2] = await Promise.all([tryClaim('p-2w'), tryClaim('p-3w')]);
    assert.equal([r1.won, r2.won].filter(Boolean).length, 1);
    await deliveryDispatchOfferService.deleteOfferForTest(voId);
  });

  // 12. No eligible partner available -> NO_PARTNER_AVAILABLE
  await runCase(12, 'No eligible partner escalates to NO_PARTNER_AVAILABLE', async () => {
    const voId = 'vo-test-nopartner-1';
    await deliveryDispatchOfferService.deleteOfferForTest(voId);
    const load: OrderLoadRequirements = {
      totalWeightKg: 12000,
      packageCount: 200,
      maxItemLengthCm: 400,
      maxItemWidthCm: 200,
      maxItemHeightCm: 200,
      categories: [],
      requiresManualReview: false,
    };
    const res = await deliveryDispatchOfferService.initiateRankedDispatch(
      { id: voId, orderNumber: 'BLD-TEST-12', tenantId: 'tenant-test' },
      load,
      [p2W, p3W]
    );
    assert.equal(res.offer.assignmentState, 'NO_PARTNER_AVAILABLE');
    assert.equal(res.offer.status, 'EXPIRED');
    await deliveryDispatchOfferService.deleteOfferForTest(voId);
  });

  // 13. Missing product weight -> requiresManualReview = true, PENDING_ASSIGNMENT
  await runCase(13, 'Missing product weight flags PENDING_ASSIGNMENT manual review', async () => {
    const load = vehicleEligibilityService.computeOrderLoadRequirements([
      { productId: 'prod-unknown', name: 'Mystery Item', quantity: 3 },
    ]);
    assert.equal(load.requiresManualReview, true);

    const voId = 'vo-test-manual-1';
    await deliveryDispatchOfferService.deleteOfferForTest(voId);
    const res = await deliveryDispatchOfferService.initiateRankedDispatch(
      { id: voId, orderNumber: 'BLD-TEST-13', tenantId: 'tenant-test' },
      load,
      fleet
    );
    assert.equal(res.offer.assignmentState, 'PENDING_ASSIGNMENT');
    assert.equal(res.offer.requiresManualReview, true);
    await deliveryDispatchOfferService.deleteOfferForTest(voId);
  });

  // 14. Admin updates vehicle capacity limits within legal limit vs exceeding legal limit
  await runCase(14, 'Admin vehicle capacity update enforces legalMaxWeightKg ceiling', async () => {
    const cfg = vehicleEligibilityService.getConfigSync('TWO_WHEELER');
    const updated = await vehicleEligibilityService.updateConfig(
      'TWO_WHEELER',
      { maxWeightKg: 20 },
      'Test Admin'
    );
    assert.equal(updated.maxWeightKg, 20);

    await assert.rejects(
      () =>
        vehicleEligibilityService.updateConfig(
          'TWO_WHEELER',
          { maxWeightKg: cfg.legalMaxWeightKg + 50 },
          'Test Admin'
        ),
      /verified legal limit/i
    );

    // Restore original default
    await vehicleEligibilityService.updateConfig('TWO_WHEELER', { maxWeightKg: 25 }, 'Test Admin');
  });

  // 15. Multi-vendor order -> independent fulfilment isolation per vendorOrderId
  await runCase(15, 'Multi-vendor order isolates dispatch offers per vendorOrderId', async () => {
    const vo1 = 'vo-multi-v1';
    const vo2 = 'vo-multi-v2';
    await Promise.all([
      deliveryDispatchOfferService.deleteOfferForTest(vo1),
      deliveryDispatchOfferService.deleteOfferForTest(vo2),
    ]);
    const lightLoad: OrderLoadRequirements = {
      totalWeightKg: 10,
      packageCount: 1,
      maxItemLengthCm: 20,
      maxItemWidthCm: 20,
      maxItemHeightCm: 10,
      categories: [],
      requiresManualReview: false,
    };
    const heavyLoad: OrderLoadRequirements = {
      totalWeightKg: 4000,
      packageCount: 80,
      maxItemLengthCm: 350,
      maxItemWidthCm: 180,
      maxItemHeightCm: 150,
      categories: [],
      requiresManualReview: false,
    };
    const [r1, r2] = await Promise.all([
      deliveryDispatchOfferService.initiateRankedDispatch(
        { id: vo1, orderNumber: 'BLD-MULTI-1', tenantId: 'tenant-test' },
        lightLoad,
        fleet
      ),
      deliveryDispatchOfferService.initiateRankedDispatch(
        { id: vo2, orderNumber: 'BLD-MULTI-1', tenantId: 'tenant-test' },
        heavyLoad,
        fleet
      ),
    ]);
    assert.equal(r1.offer.currentTargetPartnerId, 'p-2w');
    assert.ok(['p-lcv', 'p-hcv'].includes(r2.offer.currentTargetPartnerId!));
    await Promise.all([
      deliveryDispatchOfferService.deleteOfferForTest(vo1),
      deliveryDispatchOfferService.deleteOfferForTest(vo2),
    ]);
  });

  console.log(`\nALL ${results.length}/15 SMART DELIVERY ASSIGNMENT TESTS PASSED.`);
}

runTests().catch((err) => {
  console.error('TEST FAILED:', err);
  process.exit(1);
});
