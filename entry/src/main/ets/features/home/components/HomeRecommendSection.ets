import { Theme } from '../../../common/theme/Theme';
import { HomeViewModel } from '../viewmodels/HomeViewModel';
import { CatalogProductCard } from '../../catalog/components/CatalogProductCard';
import { Product } from '../../../models/Models';

@Component
export struct HomeRecommendSection {
  @ObjectLink viewModel: HomeViewModel;
  build() {
    Column({ space: 16 }) {
      Row() {
        Column({ space: 4 }) {
          Text('精选好物').fontSize(24).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
          Text(this.viewModel.selectedCategoryName()).fontSize(13).fontColor(Theme.SECONDARY)
        }.alignItems(HorizontalAlign.Start)
        Blank()
        if (this.viewModel.selectedCategoryId.length > 0) {
          Button('全部分类').fontSize(13).fontColor(Theme.SECONDARY).backgroundColor(Theme.PAGE)
            .onClick(() => { this.viewModel.selectCategory(''); })
        }
      }.width('100%')
      ForEach(this.viewModel.recommendations.filter((item: Product, index: number): boolean => index % 2 === 0),
        (left: Product, row: number) => {
          Row({ space: 12 }) {
            Column() { CatalogProductCard({ product: left }) }.layoutWeight(1)
            if (row * 2 + 1 < this.viewModel.recommendations.length) {
              Column() { CatalogProductCard({ product: this.viewModel.recommendations[row * 2 + 1] }) }.layoutWeight(1)
            } else { Blank().layoutWeight(1) }
          }.width('100%').alignItems(VerticalAlign.Top)
        }, (product: Product): string => product.id)
      if (this.viewModel.recommendationLoading) {
        LoadingProgress().width(28).height(28).color(Theme.PRIMARY)
        Text('正在读取好物').fontColor(Theme.SECONDARY)
      } else if (this.viewModel.recommendationError.length > 0) {
        Text(this.viewModel.recommendationError).fontColor(Theme.SECONDARY)
        Button('重试').backgroundColor(Theme.PRIMARY).onClick(() => { this.viewModel.loadRecommendations(); })
      } else if (this.viewModel.recommendations.length === 0) {
        Text('当前分类暂无可展示的商品').fontColor(Theme.SECONDARY)
      } else if (this.viewModel.hasMore) {
        Button('更多精选好物').backgroundColor(Theme.PRIMARY).onClick(() => { this.viewModel.loadRecommendations(true); })
      } else { Text('好物不必多，合适就好。').fontSize(13).fontColor(Theme.SECONDARY) }
    }.padding({ left: Theme.PAGE_MARGIN, right: Theme.PAGE_MARGIN }).width('100%')
  }
}
