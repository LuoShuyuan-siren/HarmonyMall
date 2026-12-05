import { Theme } from '../../../common/theme/Theme';
import { BudgetViewModel } from '../viewmodels/BudgetViewModel';
import { formatCents } from '../components/ExtrasFormatting';

@Component
export struct BudgetPage {
  @ObjectLink viewModel: BudgetViewModel;
  onBack: () => void = () => {};

  private leave(action: () => void): void {
    if (this.viewModel.saving) { return; }
    if (!this.viewModel.hasUnsavedBudget()) { action(); return; }
    this.getUIContext().showAlertDialog({
      title: '预算尚未保存',
      message: '是否放弃本次输入？',
      primaryButton: { value: '继续编辑', action: () => {} },
      secondaryButton: { value: '放弃输入', action: action }
    });
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        Row() {
          Button('返回').backgroundColor('#4F6D8A').fontColor(Theme.CONTENT).onClick(() => { this.leave(() => { this.onBack(); }); })
          Text('我的预算').fontSize(24).fontWeight(FontWeight.Medium).layoutWeight(1).textAlign(TextAlign.Center)
        }.width('100%')
        Row({ space: 16 }) {
          Button('上月').backgroundColor('#4F6D8A').fontColor(Theme.CONTENT).enabled(!this.viewModel.saving).onClick(() => { this.leave(() => { this.viewModel.shiftMonth(-1); }); })
          Text(this.viewModel.month).layoutWeight(1).textAlign(TextAlign.Center)
          Button('下月').backgroundColor('#4F6D8A').fontColor(Theme.CONTENT).enabled(!this.viewModel.saving).onClick(() => { this.leave(() => { this.viewModel.shiftMonth(1); }); })
        }.width('100%')
        if (this.viewModel.loading) { LoadingProgress().width(32).height(32) }
        if (this.viewModel.error.length > 0) {
          Text(this.viewModel.error)
          Button('重试').backgroundColor('#4F6D8A').fontColor(Theme.CONTENT).enabled(!this.viewModel.saving).onClick(() => { this.viewModel.load(); })
        }
        if (this.viewModel.budgetLoaded) {
          Column({ space: 12 }) {
            if (this.viewModel.budget === undefined) {
              Text('本月尚未设置预算').fontSize(20)
              Text('设置预算可帮助了解消费情况。').fontColor(Theme.SECONDARY)
            } else {
              Text('月度预算').fontColor(Theme.SECONDARY)
              Text(formatCents(this.viewModel.budget?.limitCents ?? 0)).fontSize(28)
              if (this.viewModel.budget?.limitCents === 0) { Text('已明确设置零预算').fontColor(Theme.SECONDARY) }
            }
          }.padding(16).width('100%').backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
        }
        if (this.viewModel.impactError.length > 0) {
          Text(this.viewModel.impactError).fontColor(Theme.SECONDARY)
          Button('重新读取消费').backgroundColor('#4F6D8A').fontColor(Theme.CONTENT).onClick(() => { this.viewModel.calculate(); })
        }
        if (this.viewModel.impact !== undefined) {
          Column({ space: 12 }) {
            Text('实际消费 ' + formatCents(this.viewModel.impact?.spentCents ?? 0))
            if (this.viewModel.impact?.remainingCents !== undefined) {
              Text('当前剩余 ' + formatCents(this.viewModel.impact?.remainingCents ?? 0))
              Progress({ value: this.viewModel.progress(), total: 100, type: ProgressType.Linear }).color(Theme.PRIMARY)
            }
            Text('预计消费 ' + formatCents(this.viewModel.impact?.projectedCents ?? 0))
            if (this.viewModel.impact?.projectedRemainingCents !== undefined) {
              Text('预计消费后剩余 ' + formatCents(this.viewModel.impact?.projectedRemainingCents ?? 0))
            }
            if (this.viewModel.impact?.exceedsBudget) {
              Text('预计消费后将超出预算，请留意消费安排。此提醒不影响购买或支付。')
            }
          }.padding(16).width('100%').backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
        }
        Text('预计消费金额（元）').width('100%')
        TextInput({ text: this.viewModel.projectedInput, placeholder: '例如 100.00' })
          .enabled(!this.viewModel.saving).onChange((value: string) => {
            this.viewModel.projectedInput = value; this.viewModel.calculate();
          })
        if (this.viewModel.calculating) { Text('正在计算预计影响').fontColor(Theme.SECONDARY) }
        Text('设置或修改预算（元）').width('100%')
        TextInput({ text: this.viewModel.budgetInput, placeholder: '允许 0，最多两位小数' })
          .enabled(!this.viewModel.saving).onChange((value: string) => { this.viewModel.editBudgetInput(value); })
        if (this.viewModel.validationError.length > 0) { Text(this.viewModel.validationError) }
        if (this.viewModel.notice.length > 0) { Text(this.viewModel.notice) }
        Button(this.viewModel.saving ? '正在保存' : '保存本月预算')
          .enabled(!this.viewModel.saving && !this.viewModel.loading).height(Theme.BUTTON_HEIGHT)
          .borderRadius(Theme.BUTTON_RADIUS).backgroundColor(Theme.PRIMARY)
          .onClick(() => { this.viewModel.save(); })
        Text('预计金额仅用于分析，不计入实际消费。').fontColor(Theme.SECONDARY)
      }.padding(Theme.PAGE_MARGIN).width('100%')
    }.width('100%').height('100%').backgroundColor(Theme.PAGE)
    .onVisibleAreaChange([0, 1], (visible: boolean) => {
      if (visible) { this.viewModel.synchronizeSession(); this.viewModel.load(); }
    })
  }
}
