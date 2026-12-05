import { Theme } from '../../../common/theme/Theme';
import { CatalogImage } from '../../catalog/components/CatalogImage';
import { HomeActivity } from '../models/HomeActivity';

@Component
export struct HomeBannerCarousel {
  @Prop @Watch('resetIndex') activities: HomeActivity[] = [];
  @Prop active: boolean = false;
  onSelect: (categoryId: string) => void = (categoryId: string) => {};
  @State private index: number = 0;
  @State private visible: boolean = false;

  private resetIndex(): void { this.index = 0; }
  aboutToDisappear(): void { this.visible = false; }

  build() {
    Column({ space: 8 }) {
      if (this.activities.length > 0) {
        Swiper() {
          ForEach(this.activities, (activity: HomeActivity) => {
            Stack({ alignContent: Alignment.BottomStart }) {
              CatalogImage({ imageKey: activity.imageKey ?? '', label: activity.title })
              Column({ space: 8 }) {
                Text('JIANWU · 主题选物').fontSize(12).fontColor(Theme.SECONDARY)
                Text(activity.title).fontSize(26).fontWeight(FontWeight.Medium).fontColor(Theme.PRIMARY)
                Text(activity.description).fontSize(14).fontColor(Theme.SECONDARY)
                Text('发现这一类好物  ›').fontSize(14).fontColor(Theme.PRIMARY)
              }.alignItems(HorizontalAlign.Start).padding(16).width('84%')
                .backgroundColor(Theme.CONTENT).margin({ left: 16, bottom: 32 })
            }.width('100%').height('100%')
              .accessibilityGroup(true).accessibilityText(activity.title + '，' + activity.description + '，点击查看分类商品')
              .onClick(() => { this.onSelect(activity.categoryId); })
          }, (activity: HomeActivity): string => activity.id)
        }.width('100%').aspectRatio(1)
          .index(this.index).loop(this.activities.length > 1)
          .autoPlay(this.active && this.visible && this.activities.length > 1).interval(4500)
          .indicator(Indicator.dot().color(Theme.DIVIDER).selectedColor(Theme.PRIMARY).bottom(8))
          .indicatorInteractive(true)
          .onChange((index: number) => { this.index = index; })
        Text((this.index + 1).toString() + ' / ' + this.activities.length + ' · 左右滑动发现好物')
          .fontSize(12).fontColor(Theme.SECONDARY)
      } else {
        Column({ space: 12 }) {
          Text('把日常过得简单一些').fontSize(24).fontColor(Theme.PRIMARY)
          Text('主题选物准备中，仍可继续浏览商品。').fontSize(14).fontColor(Theme.SECONDARY)
        }.height(240).width('100%').justifyContent(FlexAlign.Center).backgroundColor(Theme.CONTENT)
      }
    }.width('100%').onVisibleAreaChange([0, 1], (visible: boolean) => { this.visible = visible; })
  }
}
