import { Theme } from '../../../common/theme/Theme';
import { Product } from '../../../models/Models';
import { FavoritesViewModel } from '../viewmodels/FavoritesViewModel';
import { formatCents } from '../components/ExtrasFormatting';

// The owner supplies the existing navigation callbacks and approved local image mapping.
@Component
export struct FavoritesPage {
  @ObjectLink viewModel: FavoritesViewModel;
  onBack: () => void = () => {};
  onProduct?: (id: string) => void;
  resolveImage: (key: string) => Resource | undefined = (key: string): Resource | undefined => undefined;

  @Builder
  productImage(product: Product) {
    if (this.resolveImage(product.imageKey) !== undefined) {
      Image(this.resolveImage(product.imageKey)).width(80).height(80)
        .objectFit(ImageFit.Contain).borderRadius(Theme.IMAGE_RADIUS)
        .alt('商品图片暂不可用').accessibilityText(product.name)
    } else {
      Text('图片暂不可用').width(80).height(80).textAlign(TextAlign.Center)
        .fontColor(Theme.SECONDARY).backgroundColor(Theme.PAGE).borderRadius(Theme.IMAGE_RADIUS)
    }
  }

  build() {
    Column({ space: 16 }) {
      Row() {
        Button('返回').backgroundColor('#4F6D8A').fontColor(Theme.CONTENT).onClick(() => { this.onBack(); })
        Text('我的收藏').fontSize(24).fontWeight(FontWeight.Medium).layoutWeight(1).textAlign(TextAlign.Center)
        Button('刷新').backgroundColor('#4F6D8A').fontColor(Theme.CONTENT).enabled(!this.viewModel.refreshing && !this.viewModel.loading)
          .onClick(() => { this.viewModel.load(true); })
      }.width('100%')
      Text('已加载 ' + this.viewModel.items.length + ' 件收藏').fontColor(Theme.SECONDARY)
      if (this.viewModel.error.length > 0) {
        Text(this.viewModel.error).fontColor(Theme.PRIMARY)
        Button('重试').backgroundColor('#4F6D8A').fontColor(Theme.CONTENT).onClick(() => {
          this.viewModel.load(true);
        })
      }
      if (this.viewModel.loading) {
        LoadingProgress().width(32).height(32)
        Text('正在读取收藏')
      } else if (this.viewModel.empty) {
        Text('还没有收藏商品').fontSize(20)
        Text('浏览商品时可以将喜欢的商品加入收藏。').fontColor(Theme.SECONDARY)
      }
      Refresh({ refreshing: $$this.viewModel.refreshing }) {
        List({ space: 12 }) {
          ForEach(this.viewModel.items, (product: Product) => {
            ListItem() {
              Row({ space: 12 }) {
                this.productImage(product)
                Column({ space: 8 }) {
                  Text(product.name).fontSize(18).maxLines(2)
                  if (this.onProduct !== undefined) {
                    Button('查看详情').backgroundColor('#4F6D8A').fontColor(Theme.CONTENT).onClick(() => { if (this.onProduct !== undefined) { this.onProduct(product.id); } })
                  }
                  Text(formatCents(product.priceCents)).fontColor(Theme.PRIMARY)
                  Text(product.isActive ? '已收藏' : '已收藏 · 商品已下架').fontColor(Theme.SECONDARY)
                  Button(this.viewModel.removingIds.includes(product.id) ? '正在取消' : '取消收藏').backgroundColor('#4F6D8A').fontColor(Theme.CONTENT)
                    .enabled(this.viewModel.removingIds.length === 0 && !this.viewModel.refreshing)
                    .onClick(() => { this.viewModel.remove(product.id); })
                }.layoutWeight(1).alignItems(HorizontalAlign.Start)
              }.padding(12).width('100%').backgroundColor(Theme.CONTENT).borderRadius(Theme.CARD_RADIUS)
            }
          }, (product: Product): string => product.id)
          ListItem() {
            if (this.viewModel.loadingMore) { Text('正在加载更多').fontColor(Theme.SECONDARY) }
            else if (this.viewModel.hasMore) {
              Button('加载更多').backgroundColor('#4F6D8A').fontColor(Theme.CONTENT).onClick(() => { this.viewModel.loadMore(); })
            } else if (this.viewModel.items.length > 0) { Text('已显示全部收藏').fontColor(Theme.SECONDARY) }
          }
        }.onReachEnd(() => { this.viewModel.loadMore(); }).width('100%').height('100%')
      }.onRefreshing(() => { this.viewModel.load(true); }).layoutWeight(1)
    }.padding(Theme.PAGE_MARGIN).width('100%').height('100%').backgroundColor(Theme.PAGE)
    .onVisibleAreaChange([0, 1], (visible: boolean) => {
      if (visible) { this.viewModel.synchronizeSession(); this.viewModel.load(true); }
    })
  }
}
