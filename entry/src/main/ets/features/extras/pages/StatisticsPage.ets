import { Theme } from '../../../common/theme/Theme';
import { CategorySpend } from '../../../models/Models';
import { StatisticsViewModel } from '../viewmodels/StatisticsViewModel';
import { LedgerEntry } from '../repositories/SpendingLedgerRepository';
import { CatalogImage } from '../../catalog/components/CatalogImage';
import { formatCents, currentShanghaiMonth } from '../components/ExtrasFormatting';
import { openRoute, RouteName } from '../../../navigation/Routes';
import { appContainer } from '../../../infrastructure/AppContainer';

@Component
export struct StatisticsPage {
  @ObjectLink viewModel: StatisticsViewModel;
  @Prop showBack: boolean = true;
  @State private categoryMode: boolean = false;
  @State private byAmount: boolean = false;
  onBack: () => void = () => {};

  @Builder
  toolbarIcon(icon: string, label: string, action: () => void) {
    Button({ type: ButtonType.Normal }) {
      Image($rawfile('icons/' + icon + '.svg')).width(22).height(22)
    }.width(44).height(44).backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
      .accessibilityText(label).onClick(action)
  }
  private sort(): void {
    this.getUIContext().showActionSheet({ title: '商品明细排序',message: '选择账本商品的展示顺序',sheets: [
      { title: '最近支付优先',action: () => { this.byAmount = false; this.categoryMode = false; } },
      { title: '净支出从高到低',action: () => { this.byAmount = true; this.categoryMode = false; } }
    ],confirm: { value: '取消',action: () => {} } });
  }
  @Builder
  metric(icon: string, label: string, amount: string) {
    Column({ space: 12 }) {
      Row({ space: 8 }) {
        Image($rawfile('icons/' + icon + '.svg')).width(20).height(20)
        Text(label).fontSize(14).fontColor(Theme.SECONDARY)
      }
      Text(amount).fontSize(26).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
        .maxLines(1).minFontSize(16).maxFontSize(26).textOverflow({ overflow: TextOverflow.Ellipsis })
    }.layoutWeight(1).alignItems(HorizontalAlign.Start)
  }
  @Builder
  product(entry: LedgerEntry) {
    Row({ space: 12 }) {
      Column() { CatalogImage({ imageKey: entry.imageKey,label: entry.name }) }.width(64)
      Column({ space: 8 }) {
        Text(entry.name).fontSize(17).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY).maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(formatCents(entry.netCents)).fontSize(20).fontColor(Theme.PRIMARY).maxLines(1)
        Text(entry.refunded ? '已退款 · 净支出为零' : formatCents(Math.round(entry.netCents / entry.quantity)) + ' / 件').fontSize(12).fontColor(Theme.SECONDARY)
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Column({ space: 4 }) {
        Text(entry.quantity.toString()).fontSize(30).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
        Text('购买数量').fontSize(12).fontColor(Theme.SECONDARY)
      }.width(64)
    }.width('100%').padding(16).backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
      .onClick(() => { openRoute(RouteName.ORDER_DETAIL,{ id: entry.orderId }); })
  }
  @Builder
  category(category: CategorySpend) {
    Column({ space: 12 }) {
      Row({ space: 12 }) {
        Text(category.categoryName).fontSize(16).fontColor(Theme.PRIMARY).layoutWeight(1)
        Text(formatCents(category.amountCents)).fontSize(18).fontColor(Theme.PRIMARY)
      }.width('100%')
      Progress({ value: this.viewModel.percentage(category),total: 100,type: ProgressType.Linear })
        .color(Theme.PRIMARY).backgroundColor(Theme.DIVIDER)
      Text(this.viewModel.percentage(category).toFixed(1) + '%').fontSize(12).fontColor(Theme.SECONDARY)
    }.width('100%').padding(16).backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
      .alignItems(HorizontalAlign.Start)
  }
  build() {
    List({ space: 16 }) {
      ListItem() {
        Column({ space: 24 }) {
          Row({ space: 8 }) {
            if (this.showBack) { this.toolbarIcon('chevron','返回',() => { this.onBack(); }) }
            Text('消费账本').fontSize(30).fontWeight(FontWeight.Bold).fontColor(Theme.PRIMARY).layoutWeight(1)
            Row({ space: 4 }) {
              this.toolbarIcon('wallet','月度预算',() => { openRoute(RouteName.BUDGET); })
              this.toolbarIcon('chart','切换统计视图',() => { this.categoryMode = !this.categoryMode; })
              this.toolbarIcon('sort','排序',() => { this.sort(); })
            }.backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
          }.width('100%')
          Row({ space: 12 }) {
            Button({ type: ButtonType.Normal }) { Image($rawfile('icons/chevron.svg')).width(16).height(16).rotate({ angle: 180 }) }
              .width(40).height(40).backgroundColor(Theme.CONTENT).borderRadius(Theme.BUTTON_RADIUS)
              .enabled(!this.viewModel.loading).accessibilityText('上个月').onClick(() => { this.viewModel.shiftMonth(-1); })
            Text(this.viewModel.month.replace('-', ' 年 ') + ' 月').fontSize(16).fontColor(Theme.SECONDARY).layoutWeight(1).textAlign(TextAlign.Center)
            Button({ type: ButtonType.Normal }) { Image($rawfile('icons/chevron.svg')).width(16).height(16) }
              .width(40).height(40).backgroundColor(Theme.CONTENT).borderRadius(Theme.BUTTON_RADIUS)
              .enabled(!this.viewModel.loading && this.viewModel.month < currentShanghaiMonth()).accessibilityText('下个月').onClick(() => { this.viewModel.shiftMonth(1); })
          }.width('100%')
          Row({ space: 16 }) {
            this.metric('wallet','本月净消费',this.viewModel.stats ? formatCents(this.viewModel.stats.totalCents) : '—')
            Divider().vertical(true).height(64).color(Theme.DIVIDER)
            this.metric('calendar','日均消费',this.viewModel.stats ? formatCents(this.viewModel.dailyAverage()) : '—')
          }.width('100%').padding(20).backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
          Row() {
            Text('已支付 ' + (this.viewModel.stats?.paidOrderCount ?? 0) + ' 笔订单').fontSize(14).fontColor(Theme.SECONDARY).layoutWeight(1)
            Button('预算管理').fontSize(14).fontColor(Theme.PRIMARY).backgroundColor(Theme.PAGE)
              .onClick(() => { openRoute(RouteName.BUDGET); })
          }.width('100%')
          Row({ space: 24 }) {
            Text('商品明细').fontSize(18).fontColor(this.categoryMode ? Theme.SECONDARY : Theme.PRIMARY)
              .fontWeight(this.categoryMode ? FontWeight.Regular : FontWeight.Medium).onClick(() => { this.categoryMode = false; })
            Text('分类统计').fontSize(18).fontColor(this.categoryMode ? Theme.PRIMARY : Theme.SECONDARY)
              .fontWeight(this.categoryMode ? FontWeight.Medium : FontWeight.Regular).onClick(() => { this.categoryMode = true; })
            Blank()
            Text(this.categoryMode ? '' : (this.byAmount ? '金额优先' : '最近支付')).fontSize(12).fontColor(Theme.SECONDARY)
          }.width('100%')
        }.width('100%').padding({ top: 12 })
      }
      if (this.viewModel.loading) { ListItem() { Row() { Blank(); LoadingProgress().width(32).height(32); Blank() }.width('100%') } }
      if (this.viewModel.error) {
        ListItem() {
          Column({ space: 16 }) {
            Text(this.viewModel.error).fontColor(Theme.SECONDARY)
            Button(appContainer.session.current().userId ? '重试' : '登录查看消费账本').backgroundColor(Theme.PRIMARY)
              .borderRadius(Theme.BUTTON_RADIUS).height(Theme.BUTTON_HEIGHT)
              .onClick(() => { if (!appContainer.session.current().userId) { openRoute(RouteName.LOGIN); } else { this.viewModel.load(); } })
          }.width('100%').padding(24)
        }
      } else if (this.categoryMode) {
        ForEach(this.viewModel.stats?.categories ?? [], (category: CategorySpend) => {
          ListItem() { this.category(category) }
        }, (category: CategorySpend): string => category.categoryId)
      } else {
        if (this.viewModel.ledgerError) {
          ListItem() {
            Column({ space: 12 }) {
              Text(this.viewModel.ledgerError).fontColor(Theme.SECONDARY)
              Button('重新加载').backgroundColor(Theme.PRIMARY).onClick(() => { this.viewModel.load(); })
            }.width('100%')
          }
        }
        ForEach(this.viewModel.sortedEntries(this.byAmount), (entry: LedgerEntry) => {
          ListItem() { this.product(entry) }
        }, (entry: LedgerEntry): string => entry.id)
      }
      if (!this.viewModel.loading && this.viewModel.stats?.paidOrderCount === 0) {
        ListItem() {
          Column({ space: 16 }) {
            Image($rawfile('icons/bag.svg')).width(40).height(40)
            Text('这个月还没有消费记录').fontSize(18).fontColor(Theme.PRIMARY)
            Text('好好使用每一件物品，Less, but better.').fontSize(14).fontColor(Theme.SECONDARY)
          }.width('100%').padding({ top: 24,bottom: 24 })
        }
      }
      ListItem() {
        Text('按上海自然月统计净支出，已扣除成功退款。日均按当月至今天数计算，历史月份按整月计算。')
          .fontSize(12).fontColor(Theme.SECONDARY).padding({ bottom: 24,top: 8 })
      }
    }.padding({ left: Theme.PAGE_MARGIN,right: Theme.PAGE_MARGIN }).width('100%').height('100%').backgroundColor(Theme.PAGE)
      .onVisibleAreaChange([0, 1], (visible: boolean) => {
        if (visible) { this.viewModel.synchronizeSession(); this.viewModel.load(); }
      })
  }
}
