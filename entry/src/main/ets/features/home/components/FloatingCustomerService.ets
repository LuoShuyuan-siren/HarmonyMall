import { Theme } from '../../../common/theme/Theme';
import { openRoute, RouteName } from '../../../navigation/Routes';

@Component
export struct FloatingCustomerService {
  build() {
    Button({ type: ButtonType.Circle }) {
      Column({ space: 4 }) {
        Image($rawfile('icons/chat.svg')).width(24).height(24).objectFit(ImageFit.Contain)
        Text('在线客服').fontSize(11).fontColor(Theme.PRIMARY)
      }.padding(0)
    }.width(72).height(72).padding(0)
      .backgroundColor('#D1' + Theme.CONTENT.substring(1))
      .accessibilityText('简物客服，本地模拟客服入口')
      .onClick(() => { openRoute(RouteName.SUPPORT); })
  }
}
