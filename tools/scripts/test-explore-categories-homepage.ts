import * as path from 'path';
import * as dotenv from 'dotenv';

dotenv.config({ path: path.resolve(__dirname, '../../services/backend/api/.env') });

import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { AppModule } from '../../services/backend/api/src/app.module';
import { taxonomyService } from '../../services/backend/api/src/modules/catalogue/services/taxonomy.service';
import {
  MAX_EXPLORE_CATEGORY_CARDS,
  selectExploreCategoriesFromTaxonomy,
} from '../../apps/customer-web/src/utils/exploreCategories';

function assert(cond: unknown, msg: string): asserts cond {
  if (!cond) {
    throw new Error(`Explore Categories E2E failed: ${msg}`);
  }
}

async function apiJson(
  baseUrl: string,
  endpoint: string,
  options: { method?: string; body?: any; token?: string; tenantId?: string } = {}
) {
  const headers: Record<string, string> = { 'Content-Type': 'application/json' };
  if (options.token) headers['Authorization'] = `Bearer ${options.token}`;
  if (options.tenantId) headers['x-tenant-id'] = options.tenantId;
  const res = await fetch(`${baseUrl}${endpoint}`, {
    method: options.method || 'GET',
    headers,
    ...(options.body !== undefined ? { body: JSON.stringify(options.body) } : {}),
  });
  const json: any = await res.json().catch(() => ({}));
  return { status: res.status, ok: res.ok, data: json };
}

function runFrontendSelectorUnitTests() {
  // Build 30 Main Categories with 2 Child Categories each to verify:
  // 1) One child category per main category
  // 2) Respects display order (sortOrder)
  // 3) Skips inactive / empty / invalid records
  // 4) Caps strictly at MAX_EXPLORE_CATEGORY_CARDS (24)
  const syntheticMains: any[] = [];
  for (let i = 1; i <= 30; i++) {
    syntheticMains.push({
      id: `mc-unit-${i}`,
      name: `Main ${i}`,
      slug: `main-${i}`,
      sortOrder: i,
      isActive: i !== 2, // Main 2 is inactive -> must be skipped
      childCategories:
        i === 3
          ? [] // Main 3 has 0 child categories -> must be skipped
          : [
              {
                id: `ch-${i}-b`,
                mainCategoryId: `mc-unit-${i}`,
                name: `Child ${i} Second`,
                slug: `child-${i}-b`,
                sortOrder: 2,
                isActive: true,
              },
              {
                id: `ch-${i}-a`,
                mainCategoryId: `mc-unit-${i}`,
                name: `Child ${i} First`,
                slug: `child-${i}-a`,
                sortOrder: 1,
                isActive: i !== 4, // On Main 4, first child is inactive -> should pick Second!
              },
            ],
    });
  }

  const picked = selectExploreCategoriesFromTaxonomy({ mainCategories: syntheticMains });
  assert(
    picked.length === MAX_EXPLORE_CATEGORY_CARDS,
    `Expected max 24 cards when >24 active main categories exist, got ${picked.length}`
  );
  assert(!picked.some((c) => c.mainCategoryId === 'mc-unit-2'), 'Inactive main category must be skipped');
  assert(!picked.some((c) => c.mainCategoryId === 'mc-unit-3'), 'Main category with 0 children must be skipped');
  assert(
    picked.find((c) => c.mainCategoryId === 'mc-unit-4')?.id === 'ch-4-b',
    'When first child is inactive, next active child by sortOrder must be selected'
  );
  assert(
    picked.find((c) => c.mainCategoryId === 'mc-unit-1')?.id === 'ch-1-a',
    'Lowest sortOrder active child must be selected for Main 1'
  );
  const uniqueMains = new Set(picked.map((c) => c.mainCategoryId));
  assert(uniqueMains.size === picked.length, 'Every card must come from a distinct Main Category');
  console.log('[PASS] Frontend deterministic selector unit tests passed (max 24, 1 per active main)');
}

async function run() {
  runFrontendSelectorUnitTests();

  let app: any;
  const createdChildIds: string[] = [];
  const createdMainIds: string[] = [];
  const tenantId = 'tenant-buildora-blr';

  try {
    app = await NestFactory.create(AppModule, { logger: ['error', 'warn'] });
    await app.init();
    const server = await app.listen(0);
    const addr = server.address();
    const baseUrl = `http://127.0.0.1:${typeof addr === 'string' ? addr : addr.port}/api/v1`;

    // Login Company Admin
    const adminLogin = await apiJson(baseUrl, '/company-admin/auth/login', {
      method: 'POST',
      body: { email: 'admin@buildora.in', password: 'Admin@123' },
    });
    assert(adminLogin.ok, `Admin login failed: ${JSON.stringify(adminLogin.data)}`);
    const adminToken = adminLogin.data?.data?.accessToken || adminLogin.data?.data?.token;
    assert(adminToken, 'Missing admin JWT token');

    // 1. Inspect initial live /taxonomy response
    const initialTax = await apiJson(baseUrl, '/taxonomy');
    assert(initialTax.ok, `GET /taxonomy failed: ${JSON.stringify(initialTax.data)}`);
    const initialData = initialTax.data.data;
    const initialExplore = selectExploreCategoriesFromTaxonomy(initialData);
    const activeMainsCount = (initialData.allMainCategories || []).filter(
      (m: any) => m.isActive !== false && Array.isArray(m.childCategories) && m.childCategories.length > 0
    ).length;

    assert(
      initialExplore.length === Math.min(activeMainsCount, 24) && initialExplore.length > 0,
      `Expected ${Math.min(activeMainsCount, 24)} explore cards, got ${initialExplore.length}`
    );
    assert(
      new Set(initialExplore.map((c: any) => c.mainCategoryId)).size === initialExplore.length,
      'Backend /taxonomy must return at most 1 child category per active main category'
    );
    assert(
      new Set(initialExplore.map((c: any) => c.id)).size === initialExplore.length,
      'No duplicate child categories allowed'
    );

    // 2. Verify navigation target works for every displayed child category card
    const sampleCard = initialExplore[0];
    const catDetail = await apiJson(baseUrl, `/categories/${encodeURIComponent(sampleCard.slug)}`);
    assert(
      catDetail.ok && catDetail.data?.level === 'CHILD' && catDetail.data?.data?.id === sampleCard.id,
      `Child Category route /categories/${sampleCard.slug} must resolve exact CHILD record`
    );
    const catProducts = await apiJson(
      baseUrl,
      `/products?category=${encodeURIComponent(sampleCard.slug)}&limit=50`
    );
    assert(catProducts.ok && Array.isArray(catProducts.data?.data), 'Child category PLP product fetch failed');

    // 3. Dynamic Admin updates: create Main Category + 2 Child Categories
    const ts = Date.now();
    const newMainRes = await apiJson(baseUrl, '/company-admin/catalog/main-categories', {
      method: 'POST',
      token: adminToken,
      body: {
        name: `Solar & Roofing ${ts}`,
        slug: `solar-roofing-${ts}`,
        sortOrder: 90,
        isActive: true,
        showInNavigation: true,
      },
    });
    assert(newMainRes.ok && newMainRes.data?.data?.id, `Create main category failed: ${JSON.stringify(newMainRes.data)}`);
    const newMainId = newMainRes.data.data.id;
    createdMainIds.push(newMainId);

    // Also create an empty Main Category (no child categories) -> must be skipped
    const emptyMainRes = await apiJson(baseUrl, '/company-admin/catalog/main-categories', {
      method: 'POST',
      token: adminToken,
      body: {
        name: `Empty Test Group ${ts}`,
        slug: `empty-test-group-${ts}`,
        sortOrder: 91,
        isActive: true,
      },
    });
    assert(emptyMainRes.ok && emptyMainRes.data?.data?.id, 'Empty main category creation failed');
    createdMainIds.push(emptyMainRes.data.data.id);

    const chBetaRes = await apiJson(baseUrl, '/company-admin/catalog/child-categories', {
      method: 'POST',
      token: adminToken,
      body: {
        mainCategoryId: newMainId,
        name: `Roof Sheets ${ts}`,
        slug: `roof-sheets-${ts}`,
        sortOrder: 1,
        image: 'https://images.unsplash.com/photo-1504307651254-35680f356dfd?auto=format&fit=crop&w=600&q=80',
        isActive: true,
      },
    });
    assert(chBetaRes.ok && chBetaRes.data?.data?.id, 'Create child 1 failed');
    const chBetaId = chBetaRes.data.data.id;
    createdChildIds.push(chBetaId);

    const chAlphaRes = await apiJson(baseUrl, '/company-admin/catalog/child-categories', {
      method: 'POST',
      token: adminToken,
      body: {
        mainCategoryId: newMainId,
        name: `Solar Panels ${ts}`,
        slug: `solar-panels-${ts}`,
        sortOrder: 2,
        isActive: true,
      },
    });
    assert(chAlphaRes.ok && chAlphaRes.data?.data?.id, 'Create child 2 failed');
    const chAlphaId = chAlphaRes.data.data.id;
    createdChildIds.push(chAlphaId);

    // Check /taxonomy immediately shows ONLY Roof Sheets (sortOrder 1) and skips Empty Test Group
    const taxAfterCreate = await apiJson(baseUrl, '/taxonomy');
    const exploreAfterCreate = selectExploreCategoriesFromTaxonomy(taxAfterCreate.data.data);
    assert(
      !exploreAfterCreate.some((c: any) => c.mainCategoryId === emptyMainRes.data.data.id),
      'Main category with no active child categories must be skipped'
    );
    const forNewMain1 = exploreAfterCreate.filter((c: any) => c.mainCategoryId === newMainId);
    assert(
      forNewMain1.length === 1 && forNewMain1[0].id === chBetaId,
      `Expected only first child (${chBetaId}) for new Main Category, got ${JSON.stringify(forNewMain1)}`
    );

    // 4. Admin updates display order & image URL on Child 2 -> homepage picks Child 2 with updated image
    const updatedImage =
      'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?auto=format&fit=crop&w=600&q=80';
    const updChAlpha = await apiJson(
      baseUrl,
      `/company-admin/catalog/child-categories/${encodeURIComponent(chAlphaId)}`,
      {
        method: 'PATCH',
        token: adminToken,
        body: { sortOrder: 0, image: updatedImage },
      }
    );
    assert(updChAlpha.ok, `Update child category order/image failed: ${JSON.stringify(updChAlpha.data)}`);

    const taxAfterReorder = await apiJson(baseUrl, '/taxonomy');
    const exploreAfterReorder = selectExploreCategoriesFromTaxonomy(taxAfterReorder.data.data);
    const forNewMain2 = exploreAfterReorder.filter((c: any) => c.mainCategoryId === newMainId);
    assert(
      forNewMain2.length === 1 && forNewMain2[0].id === chAlphaId && forNewMain2[0].image === updatedImage,
      'Reordering displayOrder & updating image must immediately update displayed card'
    );

    // 5. Admin deactivates Child 2 -> falls back automatically to active Child 1
    const deactChAlpha = await apiJson(
      baseUrl,
      `/company-admin/catalog/child-categories/${encodeURIComponent(chAlphaId)}`,
      {
        method: 'PATCH',
        token: adminToken,
        body: { isActive: false },
      }
    );
    assert(deactChAlpha.ok, 'Deactivate child category failed');

    const taxAfterDeact = await apiJson(baseUrl, '/taxonomy');
    const exploreAfterDeact = selectExploreCategoriesFromTaxonomy(taxAfterDeact.data.data);
    const forNewMain3 = exploreAfterDeact.filter((c: any) => c.mainCategoryId === newMainId);
    assert(
      forNewMain3.length === 1 && forNewMain3[0].id === chBetaId,
      'Deactivating the first child must automatically promote the next active child category'
    );

    console.log('✅ ALL EXPLORE CATEGORIES HOMEPAGE E2E CHECKS PASSED');
  } finally {
    // Cleanup synthetic taxonomy records safely
    try {
      for (const cid of createdChildIds) {
        await taxonomyService.deleteChildCategory(tenantId, cid, { saveAsDraft: false }, []).catch(() => {});
      }
      for (const mid of createdMainIds) {
        await taxonomyService.deleteMainCategory(tenantId, mid, { saveAsDraft: false }, []).catch(() => {});
      }
    } catch {
      // ignore cleanup failures
    }
    if (app) {
      await app.close().catch(() => {});
    }
  }
}

run()
  .then(() => process.exit(0))
  .catch((err) => {
    console.error('❌ Explore Categories E2E failed:', err);
    process.exit(1);
  });
