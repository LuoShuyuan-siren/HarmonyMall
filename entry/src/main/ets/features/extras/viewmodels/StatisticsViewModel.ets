import { SpendingLedgerRepository, LedgerEntry } from '../repositories/SpendingLedgerRepository';
import { StatisticsService } from '../../../models/contracts/Services';
import { MonthlyStats, CategorySpend, SessionSnapshot } from '../../../models/Models';
import { SessionContext } from '../../../infrastructure/SessionContext';
import { currentShanghaiMonth, adjacentMonth } from '../components/ExtrasFormatting';

@Observed
export class StatisticsViewModel {
  month: string = currentShanghaiMonth();
  stats?: MonthlyStats;
  entries: LedgerEntry[] = [];
  ledgerError: string = '';
  private ledger?: SpendingLedgerRepository;
  loading: boolean = false;
  error: string = '';
  private service?: StatisticsService;
  private session: SessionContext;
  private snapshot: SessionSnapshot;
  private request: number = 0;
  constructor(session: SessionContext, service?: StatisticsService, ledger?: SpendingLedgerRepository) {
    this.ledger = ledger; this.session = session; this.service = service; this.snapshot = session.current();
  }
  synchronizeSession(): void {
    if (this.session.isCurrent(this.snapshot)) { return; }
    this.request++; this.snapshot = this.session.current(); this.stats = undefined; this.entries = []; this.ledgerError = ''; this.loading = false; this.error = '';
  }
  async shiftMonth(direction: number): Promise<void> {
    this.month = adjacentMonth(this.month, direction); await this.load();
  }
  async load(): Promise<void> {
    this.synchronizeSession();
    const id: number = ++this.request;
    const snapshot: SessionSnapshot = this.session.current();
    this.stats = undefined; this.entries = []; this.ledgerError = ''; this.loading = true; this.error = '';
    const service: StatisticsService | undefined = this.service;
    if (service === undefined) { this.error = '消费统计服务尚未接入'; this.loading = false; return; }
    try {
      const result = await service.getMonthlyStats(this.month);
      if (!this.session.isCurrent(snapshot)) { this.synchronizeSession(); return; }
      if (id !== this.request) { return; }
      if (result.ok === false) { this.error = result.message; return; }
      this.stats = result.value;
      const ledger = this.ledger;
      if (ledger) {
        try {
          const entries = await ledger.list(snapshot,this.month);
          if (id === this.request && this.session.isCurrent(snapshot)) { this.entries = entries; }
        } catch (error) {
          if (id === this.request && this.session.isCurrent(snapshot)) { this.ledgerError = '商品明细加载失败，请重试'; }
        }
      }
    } catch (error) {
      if (id === this.request && this.session.isCurrent(snapshot)) { this.error = '读取消费统计失败，请重试'; }
      this.synchronizeSession();
    } finally { if (id === this.request) { this.loading = false; } }
  }
  sortedEntries(byAmount: boolean): LedgerEntry[] {
    const entries = this.entries.slice();
    if (byAmount) { entries.sort((a: LedgerEntry,b: LedgerEntry): number => b.netCents - a.netCents || b.paidAt - a.paidAt || a.id.localeCompare(b.id)); }
    return entries;
  }
  dailyAverage(): number {
    const year = Number(this.month.substring(0,4));
    const month = Number(this.month.substring(5,7));
    const now = new Date(Date.now() + 8 * 3600000);
    const days = this.month === currentShanghaiMonth() ? now.getUTCDate() : new Date(Date.UTC(year,month,0)).getUTCDate();
    return Math.round((this.stats?.totalCents ?? 0) / days);
  }
  percentage(category: CategorySpend): number {
    const stats: MonthlyStats | undefined = this.stats;
    return stats === undefined || stats.totalCents === 0 ? 0 : category.amountCents / stats.totalCents * 100;
  }
}
