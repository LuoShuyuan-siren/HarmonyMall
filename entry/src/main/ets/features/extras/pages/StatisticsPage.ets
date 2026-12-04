import { Theme } from '../../../common/theme/Theme';
import { CategorySpend } from '../../../models/Models';
import { StatisticsViewModel } from '../viewmodels/StatisticsViewModel';
import { formatCents } from '../components/ExtrasFormatting';

@Component
export struct StatisticsPage {
  @ObjectLink viewModel: StatisticsViewModel;
  @Prop showBack: boolean = true;
  onBack: () => void = () => {};
  build() {
    Scroll() {
      Column({ space: 16 }) {
        Row() {
          if (this.showBack) { Button('返回').onClick(() => { this.onBack(); }) }
          Text('消费统计').fontSize(24).fontWeight(FontWeight.Medium).layoutWeight(1).textAlign(TextAlign.Center)
        }.width('100%')
        Row({ space: 16 }) {
          Button('上月').onClick(() => { this.viewModel.shiftMonth(-1); })
          Text(this.viewModel.month).layoutWeight(1).textAlign(TextAlign.Center)
          Button('下月').onClick(() => { this.viewModel.shiftMonth(1); })
        }.width('100%')
        if (this.viewModel.loading) { LoadingProgress().width(32).height(32) }
        if (this.viewModel.error.length > 0) {
          Text(this.viewModel.error)
          Button('重试').onClick(() => { this.viewModel.load(); })
        }
        if (this.viewModel.stats !== undefined) {
          Column({ space: 12 }) {
            Text('当月消费总额').fontColor(Theme.SECONDARY)
            Text(formatCents(this.viewModel.stats?.totalCents ?? 0)).fontSize(28)
            Text('已支付订单 ' + (this.viewModel.stats?.paidOrderCount ?? 0) + ' 笔')
          }.padding(16).width('100%').backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
          if (this.viewModel.stats?.paidOrderCount === 0) { Text('当前月份暂无消费记录').fontColor(Theme.SECONDARY) }
          ForEach(this.viewModel.stats?.categories ?? [], (category: CategorySpend) => {
            Column({ space: 8 }) {
              Row() {
                Text(category.categoryName).layoutWeight(1)
                Text(formatCents(category.amountCents))
              }.width('100%')
              Progress({ value: this.viewModel.percentage(category), total: 100, type: ProgressType.Linear }).color(Theme.PRIMARY)
              Text(this.viewModel.percentage(category).toFixed(1) + '%').fontColor(Theme.SECONDARY)
            }.padding(16).width('100%').backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
          }, (category: CategorySpend): string => category.categoryId)
        }
        Text('统计按上海自然月及支付时间归属，金额来自成交快照。').fontColor(Theme.SECONDARY)
      }.padding(Theme.PAGE_MARGIN).width('100%')
    }.width('100%').height('100%').backgroundColor(Theme.PAGE)
    .onVisibleAreaChange([0, 1], (visible: boolean) => {
      if (visible) { this.viewModel.synchronizeSession(); this.viewModel.load(); }
    })
  }
}
