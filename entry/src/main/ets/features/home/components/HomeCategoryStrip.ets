import { Theme } from '../../../common/theme/Theme';
import { CatalogImage } from '../../catalog/components/CatalogImage';
import { HomeCategory } from '../models/HomeActivity';

@Component
export struct HomeCategoryStrip {
  @Prop categories: HomeCategory[] = [];
  @Prop selectedId: string = '';
  onSelect: (id: string) => void = (id: string) => {};
  build() {
    Scroll() {
      Row({ space: 16 }) {
        ForEach(this.categories, (item: HomeCategory) => {
          Column({ space: 8 }) {
            CatalogImage({ imageKey: item.imageKey ?? '', label: item.category.name + '分类商品示意' })
            Text(item.category.name).fontSize(14).maxLines(1)
              .fontWeight(this.selectedId === item.category.id ? FontWeight.Bold : FontWeight.Regular)
              .fontColor(Theme.PRIMARY)
            Divider().color(this.selectedId === item.category.id ? Theme.PRIMARY : Theme.PAGE).strokeWidth(2)
          }.width(88).onClick(() => { this.onSelect(item.category.id); })
            .accessibilityGroup(true).accessibilityText(item.category.name + (this.selectedId === item.category.id ? '，已选择' : '，查看分类好物'))
        }, (item: HomeCategory): string => item.category.id)
      }.padding({ left: Theme.PAGE_MARGIN, right: Theme.PAGE_MARGIN })
    }.width('100%').scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off)
  }
}
