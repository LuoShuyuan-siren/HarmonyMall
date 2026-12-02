import { relationalStore } from '@kit.ArkData';
import { util } from '@kit.ArkTS';
import { AppContainer } from '../../../infrastructure/AppContainer';
import { Address, AddressInput, UserProfile } from '../../../models/Models';
import { ErrorCode, Failure, Result } from '../../../models/contracts/Result';
import { AddressService, AuthService, ProfileService } from '../../../models/contracts/Services';
import { AccountRepository } from '../repositories/AccountRepository';
import { createCredential, verifyCredential } from './PasswordCredential';

function success<T>(value: T): Result<T> {
  return { ok: true, value: value };
}

function failure(code: ErrorCode, message: string, retryable: boolean = false): Failure {
  return { ok: false, code: code, message: message, retryable: retryable };
}

function storageError(): Failure {
  return failure(ErrorCode.STORAGE_ERROR, '本地数据暂时无法访问，请重试。', true);
}

function sessionChanged(): Failure {
  return failure(ErrorCode.SESSION_CHANGED, '登录状态已变化，请重新打开页面。');
}

function addressMissing(): Failure {
  return failure(ErrorCode.NOT_FOUND, '找不到该收货地址。');
}

function validName(name: string): boolean { return name.length >= 1 && name.length <= 40; }

function validUsername(username: string): boolean { return /^[a-z0-9_]{3,32}$/.test(username); }

function validPassword(password: string): boolean { return password.length >= 8 && password.length <= 64; }

function normalizeAddress(input: AddressInput): AddressInput {
  return {
    recipient: input.recipient.trim(), phone: input.phone.trim(), region: input.region.trim(),
    detail: input.detail.trim(), isDefault: input.isDefault
  };
}

function validateAddress(input: AddressInput): Failure | undefined {
  if (!validName(input.recipient)) {
    return failure(ErrorCode.VALIDATION_ERROR, '收件人须为 1–40 个字符。');
  }
  const digits = input.phone.replace(/[^0-9]/g, '');
  if (!/^\+?[0-9][0-9 ()-]*$/.test(input.phone) || digits.length < 7 || digits.length > 15 ||
    input.phone.length > 32) {
    return failure(ErrorCode.VALIDATION_ERROR, '请输入有效的联系电话。');
  }
  if (!input.region || input.region.length > 120) {
    return failure(ErrorCode.VALIDATION_ERROR, '所在地区须为 1–120 个字符。');
  }
  if (!input.detail || input.detail.length > 200) {
    return failure(ErrorCode.VALIDATION_ERROR, '详细地址须为 1–200 个字符。');
  }
  return undefined;
}

type UserOperation<T> = (store: relationalStore.RdbStore, userId: string) => Promise<Result<T>>;

export class AccountServices implements AuthService, ProfileService, AddressService {
  private readonly repository: AccountRepository = new AccountRepository();
  private readonly container: AppContainer;
  private authQueue: Promise<void> = Promise.resolve();

  constructor(container: AppContainer) { this.container = container; }

  private serializeAuth<T>(operation: () => Promise<Result<T>>): Promise<Result<T>> {
    const result = this.authQueue.then(operation).catch((): Result<T> => storageError());
    this.authQueue = result.then(() => {});
    return result;
  }

  private async forUser<T>(operation: UserOperation<T>, write: boolean): Promise<Result<T>> {
    const session = this.container.session;
    const snapshot = session.current();
    const userId = snapshot.userId;
    if (userId === undefined) {
      return failure(ErrorCode.UNAUTHENTICATED, '请先登录。');
    }
    const guarded = (store: relationalStore.RdbStore): Promise<Result<T>> => {
      return session.isCurrent(snapshot) ? operation(store, userId) : Promise.resolve(sessionChanged());
    };
    try {
      const result = write ? await this.container.database.transaction(guarded) :
        await this.container.database.run(guarded);
      return session.isCurrent(snapshot) ? result : sessionChanged();
    } catch (error) {
      return session.isCurrent(snapshot) ? storageError() : sessionChanged();
    }
  }

  register(username: string, password: string, displayName: string): Promise<Result<UserProfile>> {
    const name = username.trim().toLowerCase();
    const display = displayName.trim();
    return this.serializeAuth(async (): Promise<Result<UserProfile>> => {
      if (!validUsername(name)) {
        return failure(ErrorCode.VALIDATION_ERROR, '用户名须为 3–32 位英文字母、数字或下划线。');
      }
      if (!validPassword(password)) {
        return failure(ErrorCode.VALIDATION_ERROR, '密码须为 8–64 个字符。');
      }
      if (!validName(display)) {
        return failure(ErrorCode.VALIDATION_ERROR, '昵称须为 1–40 个字符。');
      }
      const credential = await createCredential(password);
      const now = Date.now();
      const profile: UserProfile = {
        id: util.generateRandomUUID(), username: name, displayName: display, createdAt: now, updatedAt: now
      };
      return this.container.database.transaction(async (store): Promise<Result<UserProfile>> => {
        if (await this.repository.usernameExists(store, name)) {
          return failure(ErrorCode.USERNAME_TAKEN, '该用户名已被使用。');
        }
        await this.repository.insertUser(store, profile, credential);
        return success(profile);
      });
    });
  }

  login(username: string, password: string): Promise<Result<UserProfile>> {
    const name = username.trim().toLowerCase();
    return this.serializeAuth(async (): Promise<Result<UserProfile>> => {
      const invalid = failure(ErrorCode.INVALID_CREDENTIALS, '用户名或密码不正确。');
      if (!validUsername(name) || !validPassword(password)) { return invalid; }
      const record = await this.container.database.run(store => this.repository.findLogin(store, name));
      if (!await verifyCredential(password, record?.credential) || !record) { return invalid; }
      await this.container.session.replace(record.profile.id);
      return success(record.profile);
    });
  }

  logout(): Promise<Result<void>> {
    return this.serializeAuth(async (): Promise<Result<void>> => {
      await this.container.session.replace();
      return success<void>(undefined);
    });
  }

  async getCurrentUser(): Promise<Result<UserProfile | undefined>> {
    if (this.container.session.current().userId === undefined) {
      return success<UserProfile | undefined>(undefined);
    }
    return this.forUser<UserProfile | undefined>(async (store, userId) => {
      const profile = await this.repository.findProfile(store, userId);
      return profile ? success<UserProfile | undefined>(profile) : sessionChanged();
    }, false);
  }

  updateDisplayName(displayName: string): Promise<Result<UserProfile>> {
    const name = displayName.trim();
    return this.forUser<UserProfile>(async (store, userId) => {
      if (!validName(name)) { return failure(ErrorCode.VALIDATION_ERROR, '昵称须为 1–40 个字符。'); }
      const current = await this.repository.findProfile(store, userId);
      if (!current) { return sessionChanged(); }
      current.displayName = name;
      current.updatedAt = Date.now();
      await this.repository.updateDisplayName(store, userId, name, current.updatedAt);
      return success(current);
    }, true);
  }

  list(): Promise<Result<Address[]>> {
    return this.forUser<Address[]>(async (store, userId) => {
      return success(await this.repository.listAddresses(store, userId));
    }, false);
  }

  create(input: AddressInput): Promise<Result<Address>> {
    const address = normalizeAddress(input);
    return this.forUser<Address>(async (store, userId) => {
      const error = validateAddress(address);
      if (error) { return error; }
      const now = Date.now();
      const isDefault = address.isDefault || (await this.repository.firstAddressId(store, userId)) === undefined;
      if (isDefault) { await this.repository.clearDefault(store, userId, now); }
      const created: Address = {
        id: util.generateRandomUUID(), userId: userId, recipient: address.recipient, phone: address.phone,
        region: address.region, detail: address.detail, isDefault: isDefault, createdAt: now, updatedAt: now
      };
      await this.repository.insertAddress(store, created);
      return success(created);
    }, true);
  }

  update(id: string, input: AddressInput): Promise<Result<Address>> {
    const address = normalizeAddress(input);
    return this.forUser<Address>(async (store, userId) => {
      const current = await this.repository.findAddress(store, userId, id);
      if (!current) { return addressMissing(); }
      const error = validateAddress(address);
      if (error) { return error; }
      const now = Date.now();
      let replacement: string | undefined;
      if (address.isDefault && !current.isDefault) {
        await this.repository.clearDefault(store, userId, now);
      } else if (current.isDefault && !address.isDefault) {
        replacement = await this.repository.firstAddressId(store, userId, id);
        address.isDefault = replacement === undefined;
      }
      await this.repository.updateAddress(store, userId, id, address, now);
      if (replacement !== undefined) { await this.repository.setDefault(store, userId, replacement, now); }
      current.recipient = address.recipient;
      current.phone = address.phone;
      current.region = address.region;
      current.detail = address.detail;
      current.isDefault = address.isDefault;
      current.updatedAt = now;
      return success(current);
    }, true);
  }

  remove(id: string): Promise<Result<void>> {
    return this.forUser<void>(async (store, userId) => {
      const address = await this.repository.findAddress(store, userId, id);
      if (!address) { return addressMissing(); }
      const replacement = address.isDefault ? await this.repository.firstAddressId(store, userId, id) : undefined;
      await this.repository.removeAddress(store, userId, id);
      if (replacement !== undefined) {
        await this.repository.setDefault(store, userId, replacement, Date.now());
      }
      return success<void>(undefined);
    }, true);
  }

  setDefault(id: string): Promise<Result<Address>> {
    return this.forUser<Address>(async (store, userId) => {
      const current = await this.repository.findAddress(store, userId, id);
      if (!current) { return addressMissing(); }
      if (current.isDefault) { return success(current); }
      const now = Date.now();
      await this.repository.clearDefault(store, userId, now);
      await this.repository.setDefault(store, userId, id, now);
      current.isDefault = true;
      current.updatedAt = now;
      return success(current);
    }, true);
  }
}

export function registerAccountServices(container: AppContainer): void {
  const account = new AccountServices(container);
  container.auth = account;
  container.profile = account;
  container.addresses = account;
}
