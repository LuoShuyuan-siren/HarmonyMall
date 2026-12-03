import { StatisticsService } from '../../../models/contracts/Services';
import { MonthlyStats, CategorySpend, SessionSnapshot } from '../../../models/Models';
import { SessionContext } from '../../../infrastructure/SessionContext';
import { currentShanghaiMonth, adjacentMonth } from '../components/ExtrasFormatting';

@Observed
export class StatisticsViewModel {
  month: string = currentShanghaiMonth();
  stats?: MonthlyStats;
  loading: boolean = false;
  error: string = '';
  private service?: StatisticsService;
  private session: SessionContext;
  private snapshot: SessionSnapshot;
  private request: number = 0;
  constructor(session: SessionContext, service?: StatisticsService) {
    this.session = session; this.service = service; this.snapshot = session.current();
  }
  synchronizeSession(): void {
    if (this.session.isCurrent(this.snapshot)) { return; }
    this.request++; this.snapshot = this.session.current(); this.stats = undefined; this.loading = false; this.error = '';
  }
  async shiftMonth(direction: number): Promise<void> {
    this.month = adjacentMonth(this.month, direction); await this.load();
  }
  async load(): Promise<void> {
    this.synchronizeSession();
    const id: number = ++this.request;
    const snapshot: SessionSnapshot = this.session.current();
    this.stats = undefined; this.loading = true; this.error = '';
    const service: StatisticsService | undefined = this.service;
    if (service === undefined) { this.error = '消费统计服务尚未接入'; this.loading = false; return; }
    try {
      const result = await service.getMonthlyStats(this.month);
      if (!this.session.isCurrent(snapshot)) { this.synchronizeSession(); return; }
      if (id !== this.request) { return; }
      if (result.ok === false) { this.error = result.message; return; }
      this.stats = result.value;
    } catch (error) {
      if (id === this.request && this.session.isCurrent(snapshot)) { this.error = '读取消费统计失败，请重试'; }
      this.synchronizeSession();
    } finally { if (id === this.request) { this.loading = false; } }
  }
  percentage(category: CategorySpend): number {
    const stats: MonthlyStats | undefined = this.stats;
    return stats === undefined || stats.totalCents === 0 ? 0 : category.amountCents / stats.totalCents * 100;
  }
}
