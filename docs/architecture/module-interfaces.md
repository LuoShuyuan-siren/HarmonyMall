# 跨模块接口设计 v0.1

仅设计，不创建 ArkTS 接口或实现。DTO 见 data-models.md，表与事务见 database-schema.md。所有接口异步，返回 Promise<Result<T>>；Result 表达成功 value 或失败 code/message/retryable，不同时含两者。预计业务失败不抛到页面；基础设施异常统一映射，禁止泄露 SQL 和凭据。

## 服务契约

签名为语言无关伪类型，void 表示操作成功无返回对象。所有用户数据接口由服务读取 SessionContext，不允许调用方指定其他 userId。

| 所有者/服务 | 方法与结果 | 调用方 |
|---|---|---|
| Account / AuthService | register(username,password,displayName):UserProfile；login(username,password):UserProfile；logout():void；getCurrentUser():UserProfile? | 应用框架及各模块 |
| Account / ProfileService | updateDisplayName(displayName):UserProfile | 我的 |
| Account / AddressService | list():Address[]；create(AddressInput):Address；update(id,AddressInput):Address；remove(id):void；setDefault(id):Address | Account、Shopping |
| Catalog / CatalogService | listCategories():Category[]；listProducts(ProductQuery):PageResult<Product>；getProduct(id):Product | Catalog、Shopping、Extras |
| Shopping / CartService | getCart():CartView；add(productId,quantity):CartView；setQuantity(itemId,quantity):CartView；setSelected(itemIds,selected):CartView；remove(itemIds):CartView | Catalog、Shopping |
| Shopping / CheckoutService | quote(CheckoutSource,addressId):CheckoutQuote；createOrder(quoteId,clientRequestId):OrderDetail | Shopping |
| Shopping / OrderService | listOrders(OrderQuery):PageResult<Order>；getOrder(id):OrderDetail；simulatePay(id):OrderDetail；cancel(id):OrderDetail | Shopping、Account |
| Extras / FavoriteService | list(ProductQuery分页部分):PageResult<Product>；contains(productId):boolean；setFavorite(productId,desired:boolean):boolean | Extras、Catalog |
| Extras / BudgetService | getBudget(month):Budget?；setBudget(month,limitCents):Budget；getImpact(month,projectedCents):BudgetImpact | Extras、Catalog、Shopping |
| Extras / StatisticsService | getMonthlyStats(month):MonthlyStats | 消费页 |
| Common / SessionContext | current():SessionSnapshot；内部串行切换会话 | 注入全部用户服务 |
| Shopping / SpendingReadPort | getMonthlySpend(month):MonthlyStats | Extras，通过注入读取，不访问 Shopping 私有 Repository |

AddressInput：recipient、phone、region、detail、isDefault；不含 userId。CheckoutSource 是 CART（cartItemIds）或 DIRECT（productId、quantity），两种互斥；购物车来源必须非空、去重且全部属于当前用户。OrderQuery 为可选 status 加 page/pageSize，按 createdAt DESC、id DESC 排序。SessionSnapshot 含 userId、generation；退出清空内存会话，不存密码，演示版进程重启需重新登录。

## 依赖与调用顺序

组长在应用组合入口注入服务和 Repository。公开 DTO/契约未来放 models/contracts；业务实现放各自 features，RDB 打开与事务封装放 infrastructure。当前不创建这些代码。

- Catalog 通过 CartService 加购、FavoriteService 收藏、BudgetService 获取预计影响。
- Shopping 通过 CatalogService 查商品、AddressService 读地址；写事务中由共享事务上下文再次读取数据校验，不把多个独立服务调用误认为原子事务。
- Extras 通过 SpendingReadPort 读取 Shopping 已支付快照聚合。为避免 Shopping ↔ Extras 循环：BudgetService 只做额度与消费组合；Checkout 核心不依赖 BudgetService，页面组合报价与预算提醒，超支永不成为 createOrder/pay 的失败码。
- Account 历史订单调用 OrderService，不直接读订单表。跨模块不导入对方私有实现，通过公共契约和组合入口注入。

quote 绑定用户、来源与数量、价格及地址，5分钟有效。createOrder 先按当前用户和 clientRequestId 查已有订单，命中直接返回，哪怕 quote 已失效；首次提交才校验 quote。客户端重试复用请求 ID，用户明确开始新订单才生成新 ID。重复请求不得重复扣购物车。无报价、过期、价格变化或购物车变化要求重新报价，不悄悄接受新价格。

订单提交后通知购物车和订单查询失效；支付后通知订单、预算及统计失效；取消后通知订单失效；预算修改后通知预算视图失效。可用进程内订阅，事件在提交成功后发出，携带 userId/generation 和实体 ID，不携带密码或地址内容。页面恢复可见时重新查询作为兜底，事件不是持久化真相。

## 错误码

| code | 语义/处理 |
|---|---|
| VALIDATION_ERROR | 输入、数量或金额非法，定位字段 |
| UNAUTHENTICATED / SESSION_CHANGED | 引导登录或丢弃旧请求结果 |
| USERNAME_TAKEN / INVALID_CREDENTIALS | 注册重名或统一登录失败提示 |
| NOT_FOUND | 不存在或不属于当前用户，统一提示避免泄露归属 |
| PRODUCT_UNAVAILABLE | 下架或不可购买，保留购物车并提示 |
| QUOTE_EXPIRED / PRICE_CHANGED / CART_CHANGED | 刷新报价并再次确认 |
| INVALID_ORDER_STATE | 支付与取消状态不允许，刷新订单 |
| STORAGE_ERROR | 存储异常，提示重试，不显示成功 |
| SIMULATED_PAYMENT_FAILED | 模拟失败，保持待支付，可重试 |

未设预算返回正常结果，exceedsBudget=false、相关剩余额度缺省，不返回错误。模拟支付默认成功；失败演示由测试注入确定行为，不采用随机失败。retryable=true 不代表可直接重复创建订单，必须携带原幂等 ID。

## 联调验收清单（待实现后执行）

跨用户购物车/地址/订单访问被拒绝；重复加购不产生重复行；99以上数量报错；报价后改价/改数量要求重报；重复提交只生成一个订单；写失败全事务回滚；支付与取消竞争只有一个成功；重复支付不重复计费；上海月初边界正确；分类合计等于月总额；零预算与未设预算区分；超预算仍能提交支付；退出后旧请求不污染新用户。

设计变更更新三份文档、标明兼容影响并由组长统一决定。完整原型未提供前不启动 UI 或业务实现。

## 实现阶段更新

组长已授权并实现公共契约、数据库基础设施与导航骨架，接入说明见 ../development/shared-foundation.md。CheckoutQuote.budget 为可选，界面组合 BudgetService；Result 的成功判别字段为 ok。业务服务目前仅有接口，未实现。
