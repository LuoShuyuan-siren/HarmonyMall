import { util } from '@kit.ArkTS';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { UserCredential } from '../repositories/AccountRepository';

const KDF = 'PBKDF2|SHA256';
const ITERATIONS = 600000;
const SALT_BYTES = 16;
const HASH_BYTES = 32;

async function derive(password: string, salt: Uint8Array, iterations: number): Promise<Uint8Array> {
  const spec: cryptoFramework.PBKDF2Spec = {
    algName: 'PBKDF2', password: password, salt: salt, iterations: iterations, keySize: HASH_BYTES
  };
  const secret = await cryptoFramework.createKdf(KDF).generateSecret(spec);
  return secret.data;
}

export async function createCredential(password: string): Promise<UserCredential> {
  const salt = (await cryptoFramework.createRandom().generateRandom(SALT_BYTES)).data;
  const hash = await derive(password, salt, ITERATIONS);
  const encoder = new util.Base64Helper();
  try {
    return {
      passwordHash: encoder.encodeToStringSync(hash), salt: encoder.encodeToStringSync(salt),
      kdf: KDF, iterations: ITERATIONS
    };
  } finally {
    hash.fill(0);
  }
}

export async function verifyCredential(password: string, credential?: UserCredential): Promise<boolean> {
  const encoder = new util.Base64Helper();
  if (credential && (credential.kdf !== KDF || !Number.isSafeInteger(credential.iterations) ||
    credential.iterations < 1 || credential.iterations > ITERATIONS)) {
    throw new Error('Invalid stored credential');
  }
  const salt = credential ? encoder.decodeSync(credential.salt) : new Uint8Array(SALT_BYTES);
  const expected = credential ? encoder.decodeSync(credential.passwordHash) : new Uint8Array(HASH_BYTES);
  if (salt.length < SALT_BYTES || expected.length !== HASH_BYTES) {
    throw new Error('Invalid stored credential');
  }
  const actual = await derive(password, salt, credential ? credential.iterations : ITERATIONS);
  try {
    let difference = 0;
    for (let index = 0; index < HASH_BYTES; index++) {
      difference |= actual[index] ^ expected[index];
    }
    return difference === 0 && credential !== undefined;
  } finally {
    actual.fill(0);
    expected.fill(0);
  }
}
