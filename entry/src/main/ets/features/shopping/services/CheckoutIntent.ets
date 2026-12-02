import { util } from '@kit.ArkTS';
import { CartCheckoutSource, CheckoutSource, DirectCheckoutSource } from '../../../models/Models';
import { openRoute, RouteName } from '../../../navigation/Routes';

export class CheckoutIntent {
  static source?: CheckoutSource;
  static requestId: string = '';

  static beginCart(cartItemIds: string[]): void {
    const copied: string[] = [];
    for (let index = 0; index < cartItemIds.length; index++) {
      copied.push(cartItemIds[index]);
    }
    const source: CartCheckoutSource = { kind: 'CART', cartItemIds: copied };
    CheckoutIntent.source = source;
    CheckoutIntent.requestId = util.generateRandomUUID();
    openRoute(RouteName.CHECKOUT);
  }

  static beginDirect(productId: string, quantity: number): void {
    const source: DirectCheckoutSource = { kind: 'DIRECT', productId: productId, quantity: quantity };
    CheckoutIntent.source = source;
    CheckoutIntent.requestId = util.generateRandomUUID();
    openRoute(RouteName.CHECKOUT);
  }
}
