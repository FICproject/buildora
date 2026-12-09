import * as path from 'path';
import * as dotenv from 'dotenv';

dotenv.config({ path: path.resolve(__dirname, '../../services/backend/api/.env') });

import 'reflect-metadata';
import { NestFactory } from '@nestjs/core';
import { AppModule } from '../../services/backend/api/src/app.module';
import {
  DEFAULT_TENANT_ID,
  vendorProducts,
  vendorRecords,
} from '../../services/backend/api/src/modules/vendors/controllers/vendor.controller';
import { vendorSecurityService } from '../../services/backend/api/src/modules/vendors/services/vendor-security.service';
import { dbStore } from '../../services/backend/api/src/database/store';
import {
  MAIN_CATEGORIES_SEED,
  CHILD_CATEGORIES_SEED,
  REMOVED_MAIN_CATEGORY_IDS,
  REMOVED_MAIN_CATEGORY_SLUGS,
  REMOVED_CHILD_CATEGORY_IDS,
  REMOVED_CHILD_CATEGORY_SLUGS,
} from '../../packages/constants/src';

function assert(cond: unknown, msg: string): asserts cond {
  if (!cond) {
    throw new Error(`Category Removal E2E Assertion failed: ${msg}`);
  }
}

async function apiReq(
  baseUrl: string,
  endpoint: string,
  options: { method?: string; body?: any; token?: string } = {}
) {
  const headers: Record<string, string> = {
    'X-Tenant-ID': DEFAULT_TENANT_ID,
    'Content-Type': 'application/json',
  };
  if (options.token) headers['Authorization'] = `Bearer ${options.token}`;
  const res = await fetch(`${baseUrl}${endpoint}`, {
    method: options.method || 'GET',
    headers,
    ...(options.body !== undefined ? { body: JSON.stringify(options.body) } : {}),
  });
  const text = await res.text();
  let json: any = {};
  try {
    json = JSON.parse(text);
  } catch {
    json = { raw: text };
  }
  return { status: res.status, json };
}

async function main() {
  // 1. Seed constants must exclude Hardware & Appliances completely
  assert(
    !MAIN_CATEGORIES_SEED.some(
      (m) => REMOVED_MAIN_CATEGORY_IDS.has(m.id) || REMOVED_MAIN_CATEGORY_SLUGS.has(m.slug)
    ),
    'MAIN_CATEGORIES_SEED must not contain Hardware & Appliances'
  );
  assert(
    !CHILD_CATEGORIES_SEED.some(
      (c) =>
        REMOVED_MAIN_CATEGORY_IDS.has(c.mainCategoryId) ||
        REMOVED_CHILD_CATEGORY_IDS.has(c.id) ||
        REMOVED_CHILD_CATEGORY_SLUGS.has(c.slug)
    ),
    'CHILD_CATEGORIES_SEED must not contain Hardware & Appliances child categories'
  );

  const initialDbProductCount = dbStore.products.length;
  const initialVendorProductCount = vendorProducts.length;
  const initialOrderCount = dbStore.orders.length;

  const app = await NestFactory.create(AppModule, { logger: false });
  await app.listen(0);
  const address = app.getHttpServer().address();
  const baseUrl = `http://127.0.0.1:${address.port}/api/v1`;

  try {
    // 2. Public taxonomy & categories exclude mc-5 and its children
    const pubTax = await apiReq(baseUrl, '/taxonomy');
    assert(pubTax.status === 200, `Expected 200 on /taxonomy, got ${pubTax.status}`);
    const mainCats = pubTax.json.data?.mainCategories || [];
    const childCats = pubTax.json.data?.childCategories || [];
    const desktopNav = pubTax.json.data?.desktopNavigation || [];

    assert(mainCats.length === 4, `Expected 4 active main categories, got ${mainCats.length}`);
    assert(
      !mainCats.some((m: any) => m.id === 'mc-5' || m.slug === 'hardware-appliances'),
      'Public /taxonomy mainCategories must not expose Hardware & Appliances'
    );
    assert(
      !childCats.some((c: any) => c.mainCategoryId === 'mc-5' || REMOVED_CHILD_CATEGORY_IDS.has(c.id)),
      'Public /taxonomy childCategories must not expose Hardware & Appliances children'
    );
    assert(
      !desktopNav.some((n: any) => n.mainCategoryId === 'mc-5' || n.slug === 'hardware-appliances'),
      'Public desktopNavigation must not expose Hardware & Appliances'
    );

    const pubCats = await apiReq(baseUrl, '/categories');
    assert(pubCats.status === 200, `Expected 200 on /categories, got ${pubCats.status}`);
    assert(
      !(pubCats.json.data || []).some((c: any) => REMOVED_CHILD_CATEGORY_IDS.has(c.id)),
      '/categories must not expose Hardware & Appliances child categories'
    );

    // 3. Public product listing never leaks mc-5 products
    const pubProds = await apiReq(baseUrl, '/products?limit=200');
    assert(pubProds.status === 200, `Expected 200 on /products, got ${pubProds.status}`);
    assert(
      !(pubProds.json.data || []).some((p: any) => p.mainCategoryId === 'mc-5' || p.mainCategorySlug === 'hardware-appliances'),
      '/products must not expose products under Hardware & Appliances'
    );

    // 4. Vendor taxonomy & Add/Edit validation reject mc-5 / cat-20
    const vendor =
      vendorRecords.get('vnd-apex-01') ||
      Array.from(vendorRecords.values()).find((v) => v.status === 'APPROVED' || (v.status as string) === 'ACTIVE');
    assert(vendor, 'Approved vendor required for test');
    const vendorToken = vendorSecurityService.generateTokens(vendor.id, vendor.email).accessToken;

    const vTax = await apiReq(baseUrl, '/vendor/taxonomy', { token: vendorToken });
    assert(vTax.status === 200, `Expected 200 on /vendor/taxonomy, got ${vTax.status}`);
    assert(
      !(vTax.json.data?.mainCategories || []).some((m: any) => m.id === 'mc-5' || m.slug === 'hardware-appliances'),
      'Vendor /taxonomy must not expose Hardware & Appliances'
    );
    assert(
      !(vTax.json.data?.childCategories || []).some((c: any) => c.mainCategoryId === 'mc-5' || REMOVED_CHILD_CATEGORY_IDS.has(c.id)),
      'Vendor /taxonomy must not expose Hardware & Appliances child categories'
    );

    const addAttempt = await apiReq(baseUrl, '/vendor/products', {
      method: 'POST',
      token: vendorToken,
      body: {
        name: 'Forbidden Hammer Test',
        sku: `TEST-FORBID-${Date.now()}`,
        price: 499,
        mrp: 599,
        stockCount: 10,
        mainCategoryId: 'mc-5',
        childCategoryId: 'cat-20',
        unit: 'Piece',
        isDraft: true,
      },
    });
    assert(addAttempt.status === 400, `Expected 400 rejecting Add Product under mc-5, got ${addAttempt.status}`);

    const existingVendorProd = vendorProducts.find((p) => p.vendorId === vendor.id && p.mainCategoryId !== 'mc-5');
    if (existingVendorProd) {
      const editAttempt = await apiReq(baseUrl, `/vendor/products/${existingVendorProd.id}`, {
        method: 'PUT',
        token: vendorToken,
        body: {
          mainCategoryId: 'mc-5',
          childCategoryId: 'cat-20',
        },
      });
      assert(editAttempt.status === 400, `Expected 400 rejecting Edit Product move to mc-5, got ${editAttempt.status}`);
    }

    // 5. Historical product & order records are preserved
    assert(dbStore.products.length >= initialDbProductCount, 'dbStore.products must not be deleted');
    assert(vendorProducts.length >= initialVendorProductCount, 'vendorProducts must not be deleted');
    assert(dbStore.orders.length >= initialOrderCount, 'dbStore.orders must not be deleted');

    console.log('ALL HARDWARE & APPLIANCES REMOVAL & DATA INTEGRITY CHECKS PASSED!');
  } finally {
    await app.close();
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
