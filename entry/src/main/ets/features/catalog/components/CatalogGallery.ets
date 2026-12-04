import { Theme } from '../../../common/theme/Theme';
import { CatalogImage } from './CatalogImage';

@Component
export struct CatalogGallery {
  @Prop @Watch('reset') imageKeys: string[] = [];
  @Prop label: string = '';
  @State index: number = 0;
  private controller: SwiperController = new SwiperController();
  private reset(): void { this.index = 0; this.controller.changeIndex(0, false); }
  build() {
    Column({ space: 8 }) {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Swiper(this.controller) {
          ForEach(this.imageKeys, (key: string) => {
            CatalogImage({ imageKey: key, label: this.label })
          }, (key: string) => key)
        }.width('100%').aspectRatio(1).loop(false).autoPlay(false)
          .indicator(this.imageKeys.length > 1)
          .onChange((index: number) => { this.index = index; })
        Text((this.index + 1).toString() + ' / ' + this.imageKeys.length.toString())
          .fontSize(12).fontColor(Theme.PRIMARY).padding(8)
          .backgroundColor(Theme.CONTENT).borderRadius(Theme.IMAGE_RADIUS).margin(8)
      }.width('100%').aspectRatio(1)
      if (this.imageKeys.length > 1) {
        Row({ space: 8 }) {
          ForEach(this.imageKeys, (key: string, index: number) => {
            Column() { CatalogImage({ imageKey: key, label: this.label }) }
              .width(64).border({ width: this.index === index ? 1 : 0, color: Theme.PRIMARY })
              .borderRadius(Theme.IMAGE_RADIUS)
              .onClick(() => { this.controller.changeIndex(index, true); })
          }, (key: string) => key)
        }.width('100%')
      }
    }.width('100%')
  }
}
