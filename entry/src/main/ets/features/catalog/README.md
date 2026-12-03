# 商品模块功能说明与集成指南

HarmonyMall V0.1 的商品模块由组员 1 负责，包含商城首页、分类、搜索和商品详情。首页与搜索支持价格筛选、排序、刷新和分页。模块还提供浏览与搜索历史、搜索高亮、商品规格、同类商品和两件商品对比。

**当前集成状态**。商品模块源码已实现，接入后的独立演示工程已编译并打包。当前分支的团队主入口仍显示占位页，组长接入后即可从「首页」进入。详情中的加购、登录跳转、收藏和预算提醒已按公共接口接线，完整交易、认证、收藏数据和预算计算由对应组员提供，设备交互与跨模块联调待验收。 [当前团队主入口](../../pages/Index.ets)

## 已实现的功能

### 首页、分类和商品列表

| 功能 | 操作与结果 |
| --- | --- |
| 首页浏览 | 进入「首页」，在双列商品卡片上查看图片、名称和价格。点击卡片进入详情。游客可浏览。缺图时显示「暂无商品图片」。 |
| 分类浏览 | 点击横向分类栏中的「全部」或某一分类。分类数据来自 `CatalogService.listCategories()`。演示分类为日常家居、随身出行、办公文具和生活小物。列表只展示所选分类的在售商品。 |
| 排序 | 首页和搜索共用「默认排序」「价格从低到高」「价格从高到低」。默认按目录顺序，同价商品按 ID 固定排序。 |
| 价格筛选 | 点击「价格筛选」，可只填最低价、只填最高价或同时填写。输入以元为单位，支持非负数及最多两位小数，包含上下界。最低价超过最高价时会提示并保留输入。「清除价格」移除价格条件。 |
| 下拉刷新 | 按当前分类、关键词、价格和排序重新加载第一页。刷新失败时保留已显示的商品，并提供重试。 |
| 分页加载 | 默认每页 8 件，滑到底部或点「加载更多」可继续读取。重复触底不会发起同页并行请求，末页显示「已浏览全部商品」，失败后可重试原操作。 |
| 最近浏览 | 从未加筛选、使用默认排序的首页查看最近打开的在售商品，最多 6 件。重复打开会移到最前，点击可重新进入详情，也可点「清空记录」。 |

分类、价格、关键词和排序可以组合。改变条件会重新读取第一页，连续切换时以最新一次查询为准。列表和分类各自处理加载错误，空结果有提示，存在筛选条件时可以清除条件。复用团队的公共导航和主题，商品图片统一为 1:1。

### 搜索和搜索历史

1. 在首页点「搜索商品」，输入关键词后点「搜索」，也可使用键盘的搜索键。去除首尾空格后接收 1–100 个字符，并在商品名称、描述中查找字面匹配。可用「陶瓷杯」验证标题命中，用「咖啡」验证仅描述命中。英文字母按 ASCII 忽略大小写，`%`、`_` 按原字符匹配。
2. 名称命中的关键词以粗体和浅色背景显示。只有描述命中时，商品卡片增加一段带高亮的上下文。搜索页还可继续按分类、价格和排序缩小范围。
3. 空白或过长的关键词会提示。没有匹配项时显示「未找到符合条件的商品」。清空搜索框会退出当前结果，空白搜索页会显示可用的搜索历史。
4. 最近提交的 8 条有效关键词会保存。重复提交同一关键词会移到最前，去重时忽略大小写。点击历史词可直接重搜，点击「清空搜索历史」清除当前身份的关键词记录。

### 商品详情与对比

| 功能 | 操作与结果 |
| --- | --- |
| 基础详情 | 通过商品 ID 加载图片、名称、单价和描述。读取失败时按可重试状态提供重试。商品找不到时提示，下架商品标明状态并隐藏加购操作。使用公共二级页返回机制。 |
| 商品规格 | 展示材质、尺寸和其他规格。其他规格可填写容量、灯座、页数、净含量等。16 件商品均有示例规格，缺少规格时显示「暂无规格信息」。 |
| 同类商品 | 详情下方按默认目录顺序显示最多 4 件同分类在售商品，排除当前商品。点击可进入对应详情，无结果时隐藏区域，加载失败可单独重试。 |
| 商品对比 | 在两个同分类的在售商品详情中分别点「加入对比」，再点「查看对比」。面板并排显示名称、价格、材质、尺寸和其他规格，可移除已选项后更换。不同分类或尝试加入第三件时会提示。 |
| 数量和小计 | 在售商品默认数量为 1，可通过加减按钮调整至 99 件。系统还限制乘积在安全整数范围内。详情底部按单价乘数量更新小计。 |
| 加入购物车 | 游客点「登录后加购」进入登录页。登录用户点「加入购物车」后调用购物模块，等待结果期间禁用按钮。成功显示「已加入购物车」，失败显示服务错误。登录返回后由用户再次点击加购。 |
| 收藏入口 | 收藏服务已注册时显示收藏按钮。登录用户打开详情会读取当前状态，点击后按服务返回的实际状态更新。游客点收藏会进入登录页。 |
| 本月预算提醒 | 登录且预算服务可用时，以北京时间的自然月和当前小计读取预计影响。改变数量会重新计算。未设额度时提供「设置预算」入口，显式零预算按已设置处理。超出额度时提示预计超支，仍可加购。 |

对比选择在当前应用会话内可跨详情页使用，切换会话或退出应用后重新选择。演示时可选「釉色陶瓷杯」与「洞石小台灯」，两件同属日常家居。

### 历史记录保存规则

- 浏览历史保存商品 ID，展示时重新读商品的最新信息。不存在或已下架的记录会跳过。
- 搜索和浏览历史分别存入本地 ArkData Preferences。游客和每个用户 ID 对应各自的记录。退出登录后显示原来的游客记录，重新登录同一账号后恢复该账号的记录。两个清空入口分别只作用于当前身份的对应记录。
- 存储操作串行执行，页面丢弃过期会话的异步结果。Preferences 不可用时当前进程仍可使用内存记录。之后重启是否恢复登录身份由 Account 负责，恢复账号历史以同一稳定用户 ID 为准。

## 组长接入团队主工程

接入位置为 [Index.ets](../../pages/Index.ets)。沿用现有 `Navigation(appPathStack)`、四栏 Tabs 和 `destination(name)`。在该文件增加以下导入。

```typescript
import { CatalogHome } from '../features/catalog/pages/CatalogBrowse';
import { CatalogDestination, isCatalogDestination } from '../features/catalog/pages/CatalogDestination';
import { registerCatalogServices } from '../features/catalog/services/CatalogServices';
```

1. 在 `initialize()` 中使用现有 `UIAbilityContext`。依次完成公共数据库和显示偏好初始化，调用 `await registerCatalogServices(appContainer, context)`，再把 `ready` 设为 `true`。注册会读取并校验商品数据、事务导入 RDB、载入规格和历史存储，最后设置 `appContainer.catalog`。初始化出错走主入口已有的重试。
2. 在现有「首页」标签的 `TabContent` 内渲染 `CatalogHome()`。其他标签由对应模块提供内容。
3. 在 `destination(name)` 中先判断 `isCatalogDestination(name)`。匹配 `SEARCH` 或 `PRODUCT_DETAIL` 时，直接渲染 `CatalogDestination({ route: name })`。该组件自带 `NavDestination`。其余路由由团队入口分发，包括 Account 的 `LOGIN` 和 Extras 的 `BUDGET`。
4. 在组合入口注册对应业务服务。购物车、收藏和预算已通过公共字段注入。接好真实服务后，按下节分工一起验收。

其他页面可通过 `openRoute(RouteName.SEARCH)` 打开搜索，通过 `openRoute(RouteName.PRODUCT_DETAIL, { id: productId })` 打开详情。详情入口统一传商品 ID，购物车、收藏列表都可用同一跳转。 [公共路由](../../navigation/Routes.ets)

## 各组员联调要点

| 对接人 | 所需服务与约定 | 联调验收 |
| --- | --- | --- |
| 组长 | 在显示导航前完成商品注册，接好首页和两个商品路由。商品服务公开入口是 `appContainer.catalog`，输入输出以公共 `Services.ets` 和 `Models.ets` 为准。 | 从首页打开搜索和详情，再返回原页面。购物车和收藏页用同一个商品 ID 跳转时展示同一商品。 |
| 组员 2 · Shopping | Catalog 调用 `appContainer.cart.add(productId, quantity)`，期望 `Result<CartView>`。购物模块在购物车写入时按当前用户、商品在售状态和累计数量校验。可用 `appContainer.catalog.getProduct(id)` 查询商品。结算时在购物模块事务内复核实时价格和状态，成交后保存订单商品快照。 | 加购成功后到购物车核对商品、数量和金额。验证同一商品重复加购、超限、下架和服务失败时的反馈。 |
| 组员 3 · Account | 接入 `RouteName.LOGIN`。认证成功后通过公共 `appContainer.session.replace(userId)` 切换到稳定用户 ID，退出时调用 `replace()`。详情重新显示时会重读会话和用户状态。 | 游客进入登录、登录后返回原详情并手动加购。用两个测试账号分别搜索和浏览，切回原账号检查历史。 |
| 组员 4 · Extras / 系统测试 | 注册 `appContainer.favorites` 与 `appContainer.budget`。收藏使用 `contains(productId)` 和 `setFavorite(productId, desired)`，成功值是实际收藏状态。预算用 `getImpact(month, projectedCents)`，月份格式为 `YYYY-MM`，传入金额是详情单价乘当前数量。无额度用 `limitCents === undefined`，显式零预算用 `0`。 | 验证收藏状态和取消收藏回显，每个账号独立。检查未设预算、零预算、预计剩余及超支提示。改变数量后预算影响应更新，超支时仍应可以加购。 |

公共金额统一为人民币**整数分**，例如 4900 表示 ¥49.00。预算来源采用团队定义的已支付订单口径，详情传入的小计是预计金额。收藏和预算仅读取当前用户的数据。服务失败统一返回 `Result<T>` 的 `code`、`message` 和 `retryable`。下游可用公共容器与契约访问服务，避免把其他模块的私有仓储作为调用入口。 [公共服务契约](../../models/contracts/Services.ets) · [数据模型](../../models/Models.ets) · [接入指南](../../../../../../docs/development/shared-foundation.md)

加购服务未注册时，登录用户点击按钮会看到「购物车服务暂不可用」。收藏服务未注册时不显示收藏按钮。预算服务未注册或当前为游客时不显示预算卡片。若收到 `UNAUTHENTICATED`，加购和收藏会转到团队登录页。

## CatalogService 查询约定

| 方法 | 调用约定与结果 |
| --- | --- |
| `listCategories()` | 返回 `Result<Category[]>`，按 `sortOrder` 和 ID 排序。 |
| `listProducts(query)` | 返回 `Result<PageResult<Product>>`，包含 `items`、`page`、`pageSize`、`hasMore`。只查在售商品。页码从 1 起，页大小 1–50。 |
| `getProduct(id)` | 返回 `Result<Product>`，能读到下架商品，按 `isActive` 判断是否可购。找不到返回 `NOT_FOUND`，空白 ID 返回参数错误。 |

`ProductQuery` 必填 `page`、`pageSize` 和 `sort`，可选 `categoryId`、`keyword`、`minPriceCents`、`maxPriceCents`。省略分类表示全部分类。价格上下限须为非负安全整数且顺序有效。搜索词从首尾去空白，空值表示不限关键词。排序只接受 `ProductSort.DEFAULT`、`PRICE_ASC`、`PRICE_DESC`。错误参数返回 `VALIDATION_ERROR`，RDB 读取异常返回可重试的 `STORAGE_ERROR`。

## 数据、资源和代码位置

- [catalog.json](../../../resources/rawfile/catalog/catalog.json) 含 4 个分类和 16 件在售样例。商品和分类使用固定 ID，图片键对应同目录的 `<imageKey>.jpg`。跨模块关联使用商品 ID，图片按键读取，商品名可用于展示。
- 导入在共享 RDB 事务内执行，并用 `INSERT OR IGNORE` 保留已有记录。因此，仅修改 JSON 中已有 ID 的名称或价格后重新运行，设备已有的数据库值仍会保留。正式更新已有目录数据时，由组长协调更新或迁移方案。相同 ID 的规格从当前包内 JSON 读取，规格单独在 Catalog 内按 ID 映射。
- 查询使用公共 `Database.run`、绑定参数和固定排序规则，在 `finally` 关闭结果集。列表多读一条判断 `hasMore`。历史偏好文件名为 `HarmonyMallCatalogHistory`，由 Catalog 管理。
- 平台与工程使用 ArkTS、ArkUI V1、轻量 MVVM 和单 HAP。商品模块沿用 `Product`、`Category` 与已有 RDB 表结构，无额外依赖。项目整体 SDK、构建和 Git 流程以团队文档为准。 [环境与构建](../../../../../../docs/development/environment.md) · [Git 协作](../../../../../../docs/development/git-workflow.md)

| 查找内容 | 源码入口 |
| --- | --- |
| 首页、分类、搜索、价格筛选、列表状态 | [CatalogBrowse.ets](pages/CatalogBrowse.ets) · [CatalogListViewModel.ets](viewmodels/CatalogListViewModel.ets) |
| 路由、商品详情、购物联动 | [CatalogDestination.ets](pages/CatalogDestination.ets) · [CatalogProductPage.ets](pages/CatalogProductPage.ets) · [CatalogDetailViewModel.ets](viewmodels/CatalogDetailViewModel.ets) |
| 高亮、规格、对比 | [CatalogHighlight.ets](components/CatalogHighlight.ets) · [CatalogSpecifications.ets](services/CatalogSpecifications.ets) · [CatalogComparisonSheet.ets](components/CatalogComparisonSheet.ets) |
| 搜索历史、最近浏览、偏好持久化 | [CatalogSearchHistory.ets](viewmodels/CatalogSearchHistory.ets) · [CatalogRecentViews.ets](viewmodels/CatalogRecentViews.ets) · [CatalogHistoryStore.ets](services/CatalogHistoryStore.ets) |
| 服务注册、种子导入、数据库查询 | [CatalogServices.ets](services/CatalogServices.ets) · [CatalogRepository.ets](repositories/CatalogRepository.ets) |

## 演示与验收

本机已用独立演示工程完成 ArkTS 编译并打包 `HarmonyMall-Catalog-Demo.hap`。该包是本地生成的未签名演示产物，源码仓库按团队规则忽略 HAP。主机 SQLite 和模块逻辑测试已覆盖导入、搜索、价格筛选、排序、分页、同类商品、规格和对比限制。历史恢复使用模拟 Preferences 验证了重新创建服务后的读回，以及去重、清空和账号隔离。团队数据库结构检查 `python scripts/check_schema.py` 已通过。以下模拟器操作和跨模块结果仍需实际验收。

| 场景 | 验收操作 |
| --- | --- |
| 首页与分类 | 检查 4 个分类与「全部」，按价格升序、降序查看结果。仅设最低价或最高价时检查边界商品。确认刷新保留条件，分页到底后停止请求。 |
| 搜索与错误状态 | 搜「陶瓷杯」和「咖啡」分别看标题高亮和描述片段。检查空输入、无结果和字面特殊符号。快速修改条件，页面只显示最后一次查询。验证加载失败后的重试。 |
| 详情与对比 | 打开杯子及同类推荐中的台灯，检查商品详情、规格和返回路径。加入对比后核对两列数据，再移除一件。尝试第三件或异类商品时应提示。 |
| 历史存储 | 搜索并浏览几件商品，关闭后重开应用检查恢复。然后分别登录两个测试账号，核对各自历史。清空其中一个账号的一类历史，再重开检查清空结果和另一个账号的记录。 |
| 跨模块 | 从游客进入登录后回到详情，手动加购，再去购物车查结果。从购物车和收藏页返回详情。修改数量时核对预算提醒，超支时确认仍可加购。 |

团队联调以 `develop` 的集成版本为准。商品分支的交付随源码、JSON 和配套图片一起合入，HAP、构建缓存、签名文件和本机配置按团队规则留在本地。
