import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

// Non-sensitive display preferences only. Never store passwords or session credentials.
export class AppPreferences {
  private store?: preferences.Preferences;
  async initialize(context: common.Context): Promise<void> {
    this.store = await preferences.getPreferences(context, { name: 'HarmonyMallDisplay' });
  }
  async getLastTab(): Promise<number> {
    const value = await this.requireStore().get('lastTab', 0);
    return typeof value === 'number' && value >= 0 && value <= 3 && Number.isInteger(value) ? value : 0;
  }
  async setLastTab(index: number): Promise<void> {
    if (!Number.isInteger(index) || index < 0 || index > 3) { throw new Error('Invalid tab'); }
    const store = this.requireStore();
    await store.put('lastTab', index);
    await store.flush();
  }
  private requireStore(): preferences.Preferences {
    if (!this.store) { throw new Error('Preferences not initialized'); }
    return this.store;
  }
}
