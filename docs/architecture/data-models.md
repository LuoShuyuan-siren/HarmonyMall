# 公共数据模型 v0.1

状态：组长授权进入设计阶段后的协作基线，尚无模型代码或数据库实现。完整页面原型仍待提供。变更由组长统一维护。

## 统一约定

ID 均为不可变 string（本地生成 UUID）；金额为人民币整数分，ArkTS number 必须通过安全整数校验；数量为 1—99 的整数。时间为 UTC epoch 毫秒，存储为 INTEGER；月度统计采用固定 Asia/Shanghai 自然月，区间左闭右开。月标识为 YYYY-MM。字符串必须校验长度及空白，不使用 any。下述 ? 表示可缺省，数据库对应可空；其他字段必填。

商品不设计 SKU、真实库存、优惠券、运费或折扣，结算总额等于商品行金额之和。未设预算用缺省值表示，不等同于零预算。

## 领域对象

| 对象 | 字段与类型 | 约束 |
|---|---|---|
| Category | id:string, name:string, sortOrder:number | 名称 1—40 字，排序整数 |
| Product | id:string, categoryId:string, name:string, description:string, priceCents:number, imageKey:string, isActive:boolean, sortOrder:number, updatedAt:number | 价格非负安全整数；imageKey 为本地资源键，不使用任意文件路径或远程 URL |
| UserProfile | id:string, username:string, displayName:string, createdAt:number, updatedAt:number | username 去首尾空格并转小写，3—32 位 ASCII 字母、数字或下划线；displayName 1—40 字 |
| Address | id:string, userId:string, recipient:string, phone:string, region:string, detail:string, isDefault:boolean, createdAt:number, updatedAt:number | 收件人 1—40 字、电话按字符串保存；region 1—120 字、detail 1—200 字；同用户至多一个默认地址 |
| CartItem | id:string, userId:string, productId:string, quantity:number, selected:boolean, createdAt:number, updatedAt:number | 同用户同商品唯一，商品信息由查询时关联获得 |
| Favorite | userId:string, productId:string, createdAt:number | 同用户同商品唯一，收藏即心愿单，不另建重复实体 |
| Budget | userId:string, month:string, limitCents:number, updatedAt:number | 月度上限非负安全整数，零为显式零预算；不自动复制至下月 |
| Order | id:string, userId:string, status:OrderStatus, totalCents:number, recipientSnapshot:string, phoneSnapshot:string, regionSnapshot:string, detailSnapshot:string, clientRequestId:string, createdAt:number, paidAt?:number, cancelledAt?:number | 地址快照独立于地址后续修改；同用户请求 ID 唯一 |
| OrderItem | id:string, orderId:string, productId:string, productNameSnapshot:string, categoryIdSnapshot:string, categoryNameSnapshot:string, imageKeySnapshot:string, unitPriceCents:number, quantity:number, lineTotalCents:number | 成交快照不可修改；行金额等于单价乘数量 |

认证专用 UserCredential：userId、passwordHash、salt、kdf、iterations。仅 Account Repository 使用，绝不返回页面、日志或跨模块 DTO。拟采用 CryptoArchitectureKit 提供的 PBKDF2-HMAC-SHA256、随机盐至少16字节、32字节派生值，迭代次数初值600000；实现前验证目标 SDK 支持与设备耗时，不自行发明加密算法。密码 8—64 字符，不 trim，不存明文。仅为课程本地演示认证。

## 订单状态与消费口径

OrderStatus：PENDING_PAYMENT、PAID、CANCELLED。
创建订单 → PENDING_PAYMENT；模拟支付成功 → PAID；仅未支付订单可取消 → CANCELLED。已支付订单不支持取消或退款，避免引入未定义的退款口径。模拟支付失败保持待支付，可重试。

消费仅计 status=PAID，归属月份按 paidAt。预算剩余=limitCents−已支付消费，可为负数。详情/购物车/订单确认的预计剩余=预算剩余−本次预计金额；只作提醒。创建待支付订单不计支出，不预占预算。取消未支付订单不影响统计。所有金额使用同一口径。

## 公共 DTO

| DTO | 字段 |
|---|---|
| ProductQuery | categoryId?, keyword?, minPriceCents?, maxPriceCents?, sort:DEFAULT/PRICE_ASC/PRICE_DESC, page:number, pageSize:number |
| PageResult<T> | items:T[], page:number, pageSize:number, hasMore:boolean |
| CartView | items:CartLine[], selectedTotalCents:number, selectedQuantity:number |
| CartLine | item:CartItem, product:Product, available:boolean |
| CheckoutQuote | quoteId:string, expiresAt:number, lines:QuoteLine[], totalCents:number, address:Address, budget:BudgetImpact |
| QuoteLine | cartItemId?:string, productId:string, quantity:number, name:string, categoryId:string, categoryName:string, imageKey:string, unitPriceCents:number, lineTotalCents:number |
| BudgetImpact | month:string, limitCents?:number, spentCents:number, remainingCents?:number, projectedCents:number, projectedRemainingCents?:number, exceedsBudget:boolean |
| MonthlyStats | month:string, totalCents:number, paidOrderCount:number, categories:CategorySpend[] |
| CategorySpend | categoryId:string, categoryName:string, amountCents:number |
| OrderDetail | order:Order, items:OrderItem[] |

page 从1开始，pageSize 1—50；默认排序 sortOrder、id，价格排序以 id 作相同价格时的次序。keyword 去首尾空格，最长100字，作为字面字符串查询，不拼接 SQL。minPriceCents≤maxPriceCents。Quote 有效期5分钟，用户隔离、内存保存；进程重启后失效，提交仍重新核验价格和商品可用性。

所有登录后接口从可信 SessionContext 获取 userId，不接受页面随意传入 userId。SessionContext 带 generation，退出/切换账号后旧异步请求不得写入新用户状态。

## 公共基础实现同步

公共类型已实现于 entry/src/main/ets/models/Models.ets；CheckoutQuote.budget 为可选，由页面组合预算服务以避免模块循环依赖。凭据算法与业务服务仍未实现。
