import { describe, beforeAll, beforeEach, afterEach, afterAll, it, expect } from '@ohos/hypium';
import { ErrorCode, Result } from '../../../main/ets/models/contracts/Result';
import { PageResult, Product } from '../../../main/ets/models/Models';
import { FavoriteFixture, TEST_USER_A, TEST_USER_B, TEST_P1, TEST_P2, TEST_P3, TEST_P4, TEST_P5,
  MISSING_PRODUCT } from './FavoriteFixture';

function success<T>(result: Result<T>): T {
  if (result.ok === false) { throw new Error('Expected success, got ' + result.code); }
  return result.value;
}

function expectFailure<T>(result: Result<T>, code: ErrorCode): void {
  if (result.ok === false) {
    expect(result.code).assertEqual(code);
  } else {
    throw new Error('Expected failure');
  }
}

export default function favoriteIntegrationTest(): void {
  const fixture: FavoriteFixture = new FavoriteFixture();
  describe('FavoriteIntegration', () => {
    beforeAll(async (): Promise<void> => { await fixture.initialize(); });
    beforeEach(async (): Promise<void> => { await fixture.prepare(); });
    afterEach(async (): Promise<void> => {
      await fixture.cleanup();
      expect(await fixture.ownedRowCount()).assertEqual(0);
    });
    afterAll(async (): Promise<void> => {
      await fixture.cleanup();
      expect(await fixture.ownedRowCount()).assertEqual(0);
    });

    it('basic favorite lifecycle', 0, async (): Promise<void> => {
      await fixture.session.replace(TEST_USER_A);
      expect(success(await fixture.service.setFavorite(TEST_P1, true))).assertTrue();
      expect(success(await fixture.service.contains(TEST_P1))).assertTrue();
      const page: PageResult<Product> = success(await fixture.service.list({ page: 1, pageSize: 10 }));
      expect(page.items.length).assertEqual(1);
      expect(page.items[0].id).assertEqual(TEST_P1);
      expect(success(await fixture.service.setFavorite(TEST_P1, false))).assertFalse();
      expect(success(await fixture.service.contains(TEST_P1))).assertFalse();
    });

    it('repeated desired state preserves first timestamp', 0, async (): Promise<void> => {
      await fixture.session.replace(TEST_USER_A);
      expect(success(await fixture.service.setFavorite(TEST_P1, true))).assertTrue();
      const first: number = await fixture.favoriteCreatedAt(TEST_USER_A, TEST_P1);
      expect(success(await fixture.service.setFavorite(TEST_P1, true))).assertTrue();
      expect(await fixture.favoriteCount(TEST_USER_A, TEST_P1)).assertEqual(1);
      expect(await fixture.favoriteCreatedAt(TEST_USER_A, TEST_P1)).assertEqual(first);
      expect(success(await fixture.service.setFavorite(TEST_P1, false))).assertFalse();
      expect(success(await fixture.service.setFavorite(TEST_P1, false))).assertFalse();
      expect(await fixture.favoriteCount(TEST_USER_A, TEST_P1)).assertEqual(0);
    });

    it('missing and inactive products', 0, async (): Promise<void> => {
      await fixture.session.replace(TEST_USER_A);
      expectFailure(await fixture.service.setFavorite(MISSING_PRODUCT, true), ErrorCode.NOT_FOUND);
      expect(success(await fixture.service.setFavorite(TEST_P2, true))).assertTrue();
      const page: PageResult<Product> = success(await fixture.service.list({ page: 1, pageSize: 10 }));
      expect(page.items.length).assertEqual(1);
      expect(page.items[0].id).assertEqual(TEST_P2);
      expect(page.items[0].isActive).assertFalse();
      expect(success(await fixture.service.setFavorite(TEST_P1, false))).assertFalse();
    });

    it('favorites are isolated by user', 0, async (): Promise<void> => {
      await fixture.session.replace(TEST_USER_A);
      expect(success(await fixture.service.setFavorite(TEST_P1, true))).assertTrue();
      const first: number = await fixture.favoriteCreatedAt(TEST_USER_A, TEST_P1);
      await fixture.session.replace(TEST_USER_B);
      expect(success(await fixture.service.contains(TEST_P1))).assertFalse();
      expect(success(await fixture.service.list({ page: 1, pageSize: 10 })).items.length).assertEqual(0);
      expect(success(await fixture.service.setFavorite(TEST_P1, true))).assertTrue();
      expect(await fixture.favoriteCount(TEST_USER_B, TEST_P1)).assertEqual(1);
      await fixture.session.replace(TEST_USER_A);
      expect(success(await fixture.service.contains(TEST_P1))).assertTrue();
      expect(await fixture.favoriteCount(TEST_USER_A, TEST_P1)).assertEqual(1);
      expect(await fixture.favoriteCreatedAt(TEST_USER_A, TEST_P1)).assertEqual(first);
    });

    it('empty and deterministic pages', 0, async (): Promise<void> => {
      await fixture.session.replace(TEST_USER_A);
      const empty: PageResult<Product> = success(await fixture.service.list({ page: 1, pageSize: 2 }));
      expect(empty.items.length).assertEqual(0);
      expect(empty.hasMore).assertFalse();
      await fixture.seedPagination();
      const first: PageResult<Product> = success(await fixture.service.list({ page: 1, pageSize: 2 }));
      expect(first.items[0].id).assertEqual(TEST_P2);
      expect(first.items[1].id).assertEqual(TEST_P1);
      expect(first.hasMore).assertTrue();
      const second: PageResult<Product> = success(await fixture.service.list({ page: 2, pageSize: 2 }));
      expect(second.items[0].id).assertEqual(TEST_P3);
      expect(second.items[1].id).assertEqual(TEST_P4);
      expect(second.hasMore).assertTrue();
      const third: PageResult<Product> = success(await fixture.service.list({ page: 3, pageSize: 2 }));
      expect(third.items.length).assertEqual(1);
      expect(third.items[0].id).assertEqual(TEST_P5);
      expect(third.hasMore).assertFalse();
      const beyond: PageResult<Product> = success(await fixture.service.list({ page: 4, pageSize: 2 }));
      expect(beyond.items.length).assertEqual(0);
      expect(beyond.hasMore).assertFalse();
    });

    it('invalid pagination returns validation error', 0, async (): Promise<void> => {
      await fixture.session.replace(TEST_USER_A);
      expectFailure(await fixture.service.list({ page: 0, pageSize: 2 }), ErrorCode.VALIDATION_ERROR);
      expectFailure(await fixture.service.list({ page: 1, pageSize: 0 }), ErrorCode.VALIDATION_ERROR);
      expectFailure(await fixture.service.list({ page: 1, pageSize: 51 }), ErrorCode.VALIDATION_ERROR);
      expectFailure(await fixture.service.list({ page: 1.5, pageSize: 2 }), ErrorCode.VALIDATION_ERROR);
      expectFailure(await fixture.service.list({ page: Number.MAX_SAFE_INTEGER, pageSize: 2 }), ErrorCode.VALIDATION_ERROR);
    });

    it('logged out operations are rejected', 0, async (): Promise<void> => {
      await fixture.session.replace();
      expectFailure(await fixture.service.list({ page: 1, pageSize: 2 }), ErrorCode.UNAUTHENTICATED);
      expectFailure(await fixture.service.contains(TEST_P1), ErrorCode.UNAUTHENTICATED);
      expectFailure(await fixture.service.setFavorite(TEST_P1, true), ErrorCode.UNAUTHENTICATED);
    });
  });
}
