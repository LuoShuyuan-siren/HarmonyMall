import { BudgetService } from '../../../models/contracts/Services';
import { Budget, BudgetImpact, SessionSnapshot } from '../../../models/Models';
import { SessionContext } from '../../../infrastructure/SessionContext';
import { currentShanghaiMonth, adjacentMonth, parseYuan } from '../components/ExtrasFormatting';

@Observed
export class BudgetViewModel {
  month: string = currentShanghaiMonth();
  budget?: Budget;
  impact?: BudgetImpact;
  budgetLoaded: boolean = false;
  budgetInput: string = '';
  projectedInput: string = '0';
  loading: boolean = false;
  saving: boolean = false;
  calculating: boolean = false;
  error: string = '';
  impactError: string = '';
  validationError: string = '';
  notice: string = '';
  private service?: BudgetService;
  private session: SessionContext;
  private snapshot: SessionSnapshot;
  private request: number = 0;
  private calculation: number = 0;
  constructor(session: SessionContext, service?: BudgetService) {
    this.session = session; this.service = service; this.snapshot = session.current();
  }
  editBudgetInput(value: string): void {
    this.budgetInput = value;
    this.notice = '';
    this.validationError = value.length > 0 && parseYuan(value) === undefined ? '请输入非负金额，最多两位小数' : '';
  }
  synchronizeSession(): void {
    if (this.session.isCurrent(this.snapshot)) { return; }
    this.request++; this.calculation++; this.snapshot = this.session.current();
    this.budget = undefined; this.impact = undefined; this.budgetLoaded = false;
    this.budgetInput = ''; this.projectedInput = '0';
    this.loading = false; this.saving = false; this.calculating = false;
    this.error = ''; this.impactError = ''; this.validationError = ''; this.notice = '';
  }
  async shiftMonth(direction: number): Promise<void> {
    if (this.saving) { return; }
    this.month = adjacentMonth(this.month, direction);
    this.projectedInput = '0'; this.budgetInput = ''; this.notice = ''; this.validationError = '';
    await this.load();
  }
  async load(): Promise<void> {
    this.synchronizeSession();
    const id: number = ++this.request;
    this.calculation++;
    const snapshot: SessionSnapshot = this.session.current();
    const month: string = this.month;
    this.loading = true; this.calculating = false; this.error = ''; this.impactError = ''; this.impact = undefined;
    this.budget = undefined; this.budgetLoaded = false;
    const service: BudgetService | undefined = this.service;
    if (service === undefined) { this.error = '预算服务尚未接入'; this.loading = false; return; }
    try {
      const result = await service.getBudget(month);
      if (!this.session.isCurrent(snapshot)) { this.synchronizeSession(); return; }
      if (id !== this.request) { return; }
      if (result.ok === false) { this.error = result.message; return; }
      this.budget = result.value; this.budgetLoaded = true;
      await this.calculate();
    } catch (error) {
      if (id === this.request && this.session.isCurrent(snapshot)) { this.error = '读取预算失败，请重试'; }
      this.synchronizeSession();
    } finally { if (id === this.request) { this.loading = false; } }
  }
  async calculate(): Promise<void> {
    this.synchronizeSession();
    const cents: number | undefined = parseYuan(this.projectedInput);
    this.impact = undefined; this.impactError = '';
    const id: number = ++this.calculation;
    if (cents === undefined) { this.impactError = '请输入非负金额，最多两位小数'; this.calculating = false; return; }
    const service: BudgetService | undefined = this.service;
    if (service === undefined) { this.impactError = '预算服务尚未接入'; return; }
    const snapshot: SessionSnapshot = this.session.current();
    this.calculating = true;
    try {
      const result = await service.getImpact(this.month, cents);
      if (!this.session.isCurrent(snapshot)) { this.synchronizeSession(); return; }
      if (id !== this.calculation) { return; }
      if (result.ok === false) { this.impactError = result.message; return; }
      this.impact = result.value;
    } catch (error) {
      if (id === this.calculation && this.session.isCurrent(snapshot)) { this.impactError = '预算影响读取失败，请重试'; }
      this.synchronizeSession();
    } finally { if (id === this.calculation) { this.calculating = false; } }
  }
  async save(): Promise<void> {
    this.synchronizeSession();
    if (this.saving || this.loading) { return; }
    const cents: number | undefined = parseYuan(this.budgetInput);
    this.validationError = ''; this.notice = '';
    if (cents === undefined) { this.validationError = '请输入非负预算金额，最多两位小数'; return; }
    const service: BudgetService | undefined = this.service;
    if (service === undefined) { this.error = '预算服务尚未接入'; return; }
    const snapshot: SessionSnapshot = this.session.current();
    this.saving = true;
    try {
      const result = await service.setBudget(this.month, cents);
      if (!this.session.isCurrent(snapshot)) { this.synchronizeSession(); return; }
      if (result.ok === false) { this.error = result.message; return; }
      await this.load();
      if (this.session.isCurrent(snapshot) && this.budgetLoaded && this.budget?.limitCents === cents) {
        this.notice = '预算已保存';
      }
    } catch (error) {
      if (this.session.isCurrent(snapshot)) { this.error = '保存预算失败，请重试'; }
      this.synchronizeSession();
    } finally { if (this.session.isCurrent(snapshot)) { this.saving = false; } }
  }
  progress(): number {
    const impact: BudgetImpact | undefined = this.impact;
    if (impact === undefined || impact.limitCents === undefined) { return 0; }
    if (impact.limitCents === 0) { return impact.spentCents > 0 ? 100 : 0; }
    return Math.min(100, Math.max(0, impact.spentCents / impact.limitCents * 100));
  }
  hasUnsavedBudget(): boolean {
    if (this.budgetInput.length === 0) { return false; }
    return this.budget === undefined || parseYuan(this.budgetInput) !== this.budget.limitCents;
  }
}
