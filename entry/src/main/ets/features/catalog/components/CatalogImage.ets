import { Theme } from '../../../common/theme/Theme';

@Component
export struct CatalogImage {
  @Prop @Watch('resetImage') imageKey: string = '';
  @Prop label: string = '';
  @State private failed: boolean = false;

  private resetImage(): void {
    this.failed = false;
  }

  build() {
    Stack() {
      if (!this.failed && /^[a-z0-9_]+$/.test(this.imageKey)) {
        Image($rawfile('catalog/' + this.imageKey + (/_view[23]$/.test(this.imageKey) ? '.png' : '.jpg')))
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Cover)
          .accessibilityText(this.label)
          .onError(() => { this.failed = true; })
      } else {
        Text('暂无商品图片')
          .fontSize(12)
          .fontColor(Theme.SECONDARY)
          .textAlign(TextAlign.Center)
          .padding(8)
      }
    }
    .width('100%')
    .aspectRatio(1)
    .backgroundColor(Theme.DIVIDER)
    .borderRadius(Theme.IMAGE_RADIUS)
    .clip(true)
  }
}
