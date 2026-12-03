import { relationalStore } from '@kit.ArkData';
import { Address, AddressInput, UserProfile } from '../../../models/Models';

export interface UserCredential {
  passwordHash: string;
  salt: string;
  kdf: string;
  iterations: number;
}

export interface LoginRecord {
  profile: UserProfile;
  credential: UserCredential;
}

const PROFILE_COLUMNS = 'id, username, display_name, created_at, updated_at';

function profileFrom(row: relationalStore.ResultSet): UserProfile {
  return {
    id: row.getString(0), username: row.getString(1), displayName: row.getString(2),
    createdAt: row.getLong(3), updatedAt: row.getLong(4)
  };
}

function addressFrom(row: relationalStore.ResultSet): Address {
  return {
    id: row.getString(0), userId: row.getString(1), recipient: row.getString(2),
    phone: row.getString(3), region: row.getString(4), detail: row.getString(5),
    isDefault: row.getLong(6) === 1, createdAt: row.getLong(7), updatedAt: row.getLong(8)
  };
}

export class AccountRepository {
  async usernameExists(store: relationalStore.RdbStore, username: string): Promise<boolean> {
    const rows = await store.querySql('SELECT id FROM users WHERE username=?', [username]);
    try { return rows.goToFirstRow(); } finally { rows.close(); }
  }

  async findLogin(store: relationalStore.RdbStore, username: string): Promise<LoginRecord | undefined> {
    const rows = await store.querySql(
      'SELECT u.id, u.username, u.display_name, u.created_at, u.updated_at, c.password_hash, c.salt, c.kdf, c.iterations ' +
      'FROM users u JOIN user_credentials c ON u.id=c.user_id WHERE u.username=?', [username]);
    try {
      if (!rows.goToFirstRow()) { return undefined; }
      const credential: UserCredential = {
        passwordHash: rows.getString(5), salt: rows.getString(6), kdf: rows.getString(7), iterations: rows.getLong(8)
      };
      return { profile: profileFrom(rows), credential: credential };
    } finally {
      rows.close();
    }
  }

  async insertUser(store: relationalStore.RdbStore, profile: UserProfile, credential: UserCredential): Promise<void> {
    await store.executeSql('INSERT INTO users (id,username,display_name,created_at,updated_at) VALUES (?,?,?,?,?)',
      [profile.id, profile.username, profile.displayName, profile.createdAt, profile.updatedAt]);
    await store.executeSql('INSERT INTO user_credentials (user_id,password_hash,salt,kdf,iterations) VALUES (?,?,?,?,?)',
      [profile.id, credential.passwordHash, credential.salt, credential.kdf, credential.iterations]);
  }

  async findProfile(store: relationalStore.RdbStore, userId: string): Promise<UserProfile | undefined> {
    const rows = await store.querySql('SELECT ' + PROFILE_COLUMNS + ' FROM users WHERE id=?', [userId]);
    try { return rows.goToFirstRow() ? profileFrom(rows) : undefined; } finally { rows.close(); }
  }

  async updateDisplayName(store: relationalStore.RdbStore, userId: string, name: string, now: number): Promise<void> {
    await store.executeSql('UPDATE users SET display_name=?, updated_at=? WHERE id=?', [name, now, userId]);
  }

  async listAddresses(store: relationalStore.RdbStore, userId: string): Promise<Address[]> {
    const rows = await store.querySql(
      'SELECT id,user_id,recipient,phone,region,detail,is_default,created_at,updated_at FROM addresses ' +
      'WHERE user_id=? ORDER BY is_default DESC, created_at, id', [userId]);
    const addresses: Address[] = [];
    try {
      while (rows.goToNextRow()) { addresses.push(addressFrom(rows)); }
      return addresses;
    } finally {
      rows.close();
    }
  }

  async findAddress(store: relationalStore.RdbStore, userId: string, id: string): Promise<Address | undefined> {
    const rows = await store.querySql(
      'SELECT id,user_id,recipient,phone,region,detail,is_default,created_at,updated_at FROM addresses WHERE user_id=? AND id=?',
      [userId, id]);
    try { return rows.goToFirstRow() ? addressFrom(rows) : undefined; } finally { rows.close(); }
  }

  async clearDefault(store: relationalStore.RdbStore, userId: string, now: number): Promise<void> {
    await store.executeSql('UPDATE addresses SET is_default=0, updated_at=? WHERE user_id=? AND is_default=1', [now, userId]);
  }

  async insertAddress(store: relationalStore.RdbStore, address: Address): Promise<void> {
    await store.executeSql(
      'INSERT INTO addresses (id,user_id,recipient,phone,region,detail,is_default,created_at,updated_at) VALUES (?,?,?,?,?,?,?,?,?)',
      [address.id, address.userId, address.recipient, address.phone, address.region, address.detail,
        address.isDefault ? 1 : 0, address.createdAt, address.updatedAt]);
  }

  async updateAddress(store: relationalStore.RdbStore, userId: string, id: string, input: AddressInput,
    now: number): Promise<void> {
    await store.executeSql(
      'UPDATE addresses SET recipient=?,phone=?,region=?,detail=?,is_default=?,updated_at=? WHERE user_id=? AND id=?',
      [input.recipient, input.phone, input.region, input.detail, input.isDefault ? 1 : 0, now, userId, id]);
  }

  async removeAddress(store: relationalStore.RdbStore, userId: string, id: string): Promise<void> {
    await store.executeSql('DELETE FROM addresses WHERE user_id=? AND id=?', [userId, id]);
  }

  async setDefault(store: relationalStore.RdbStore, userId: string, id: string, now: number): Promise<void> {
    await store.executeSql('UPDATE addresses SET is_default=1, updated_at=? WHERE user_id=? AND id=?', [now, userId, id]);
  }

  async firstAddressId(store: relationalStore.RdbStore, userId: string, excludedId: string = ''): Promise<string | undefined> {
    const rows = await store.querySql(
      'SELECT id FROM addresses WHERE user_id=? AND id<>? ORDER BY created_at,id LIMIT 1', [userId, excludedId]);
    try { return rows.goToFirstRow() ? rows.getString(0) : undefined; } finally { rows.close(); }
  }
}
