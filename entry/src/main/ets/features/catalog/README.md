# 商品模块需求与详细设计

范围为 HarmonyMall V0.1 商品浏览，由组员 1 负责。首页、分类、搜索和详情采用项目的公共主题与导航。首页附带最近浏览，搜索页和首页均可设置价格区间及排序。

## 功能需求

| 需求 | 用户操作 | 验收条件 |
| --- | --- | --- |
| F01 首页列表 | 打开首页或点选商品 | 首页可展示在售商品，商品卡显示图片、名称及价格，点击进入对应详情。 |
| F02 分类 | 选择全部商品或指定分类 | 分类标签来自公共商品服务，列表仅展示所选分类的匹配项。空分类有提示。 |
| F03 刷新 | 滑动列表或下拉刷新 | 保留当前分类、关键词、排序和价格条件，从第一页重新读取。刷新失败时保留当前列表并提供重试。 |
| F04 分页 | 滑到列表末尾 | 按当前条件加载下一页，同一页不会并发重复请求。到达末页时提示，无下一页请求。 |
| F05 详情 | 从首页或搜索打开商品 | 展示名称、图片、价格和描述。商品不存在或无法读取时显示提示。返回后能继续原有浏览。 |
| F06 搜索 | 输入关键词并提交 | 去除首尾空白后查询，范围为 1–100 字。空白输入不提交。无匹配时提示修改关键词。 |
| F07 排序与筛选 | 设置价格区间或切换排序 | 价格可设上下限，支持默认、价格升序和降序。筛选值无效时保留输入并指出错误。 |
| F08 加购入口 | 在详情页加入购物车 | 修改由购物模块执行，成功后展示反馈。游客加购时引导登录，失败时按服务错误给出反馈。 |

详情依团队规则显示收藏入口及预算预计影响。目录读取支持游客。收藏和预算属于用户数据，跨模块服务可用时按会话读取。预算超支提醒保留购买入口。

## 页面与状态

- 首页使用公共导航的「首页」标签，分类为商品列表的浏览条件。搜索使用公共 `RouteName.SEARCH`，详情使用公共 `RouteName.PRODUCT_DETAIL`，传入 `{ id: productId }`。行内价格筛选支持只设上限或下限，边界价格包含在结果里。
- 列表页区分首次加载、正常列表、无结果和首次加载失败。刷新或分页失败保留当前数据。筛选、排序或关键词提交后重置页码。出现连续切换时，只接受当前查询的结果。
- 详情根据商品 ID 读取数据。不存在显示无法找到，下架标记为不可购买，读取异常提供重试。纯浏览与用户专属操作分别处理，购物车、收藏、预算服务未注册时显示真实状态。
- 最近浏览记录只保存在当前进程中，自动去重，最多保留 6 件。切换会话时清空，首页也提供手动清空入口。
- 复用公共 `Theme` 中的背景、文字颜色、边距和圆角。商品图统一为 1:1，按本地资源键加载。图片缺失时显示占位提示。

## 服务与数据

采用 ArkTS、ArkUI、状态管理 V1 和轻量 MVVM。页面将交互交给 ViewModel，由 ViewModel 协调公共服务，通过 Repository 访问 RDB。

| 契约 | 行为 |
| --- | --- |
| `CatalogService.listCategories()` | 查询 `categories`，按 `sort_order`、`id` 排序。 |
| `CatalogService.listProducts(query)` | 从 `products` 读取在售商品。按分类、字面关键词和价格区间组合查询。页码从 1 起，页大小 1–50。 |
| `CatalogService.getProduct(id)` | 按 ID 查询商品数据。查不到返回 `NOT_FOUND`。展示购买操作时根据 `Product.isActive` 判断可用性。 |
| `CartService.add(productId, quantity)` | 调用购物模块，数量使用公共约束 1–99，详情显示服务结果。 |
| `FavoriteService.contains(id)`、`setFavorite(id, desired)` | 按当前会话读取与更新收藏。等待调用成功后回显结果。 |
| `BudgetService.getImpact(month, projectedCents)` | 按上海时区自然月提供预计影响。未设预算与零预算分别处理，预计金额不计入实际消费。 |

公共模型使用 `Category`、`Product`、`ProductQuery`、`PageResult<Product>` 和 `Result<T>`。金额使用人民币整数分，页面格式化为元。价格上下限须为非负安全整数，且最小值不超过最大值。搜索词和所有查询值使用参数绑定，排序列由 `ProductSort` 对应固定规则，价格相同时按商品 ID 排序。

Repository 使用 `Database.run`，在查询完成后关闭结果集。业务错误使用公共 `ErrorCode`，存储异常映射为可重试的 `STORAGE_ERROR`。列表查询通过多读一条判断是否还有下一页，默认按 `sort_order` 和 `id` 排序。

示例数据位于 `entry/src/main/resources/rawfile/catalog/catalog.json`，包含 4 个分类和 16 件商品。价格、描述和商品图用于课程演示。16 张商品图为本项目生成的方形产品图，随应用本地打包。导入先校验全部记录，再在公共事务中按固定 ID 插入；重复打开应用时保留数据库中已有的记录和状态。

## 组长接入

在公共入口 `entry/src/main/ets/pages/Index.ets` 引入以下组件和注册方法。

```typescript
import { CatalogHome } from '../features/catalog/pages/CatalogBrowse';
import { CatalogDestination, isCatalogDestination } from '../features/catalog/pages/CatalogDestination';
import { registerCatalogServices } from '../features/catalog/services/CatalogServices';
```

1. 完成数据库初始化后、将 `ready` 设为 `true` 前，调用 `await registerCatalogServices(appContainer, context)`。其中 `context` 使用公共入口已有的 UIAbilityContext。注册成功后，Shopping 和 Extras 可通过 `appContainer.catalog` 读取商品。
2. 在「首页」Tab 的内容里渲染 `CatalogHome()`。
3. 在现有 `destination(name)` 中判断 `isCatalogDestination(name)`。满足时渲染 `CatalogDestination({ route: name })`，它已包含 `NavDestination`，由公共路由栈管理跳转和返回。
4. 购物、认证、收藏和预算服务由对应模块注册。商品页直接使用公共契约。对外功能接入后可核对加购结果、登录返回、收藏状态和数量变化对应的预计预算。

## 验收

本机使用已接入 Catalog 的独立工程完成 ArkTS 构建和 HAP 打包。使用主机 SQLite 运行了商品导入和查询逻辑，检查了空结果、排序边界、页尾、价格转换、过期搜索响应、刷新失败重试、最近浏览隔离和预算数量。团队数据库结构检查同时通过。Phone 模拟器交互和其他模块的实际联调仍待验证。

设备验收覆盖以下情形。

1. 首页、分类和搜索结果打开同一商品，名称、价格及图片一致，返回后保留浏览条件。
2. 切换分类和排序，使用价格边界、空搜索、无结果搜索及包含 `%` 或 `_` 的字面关键词。
3. 快速切换查询、反复触底、末页触底、下拉刷新及请求失败后重试。
4. 验证不存在的商品、下架商品、无图片商品、空列表和数据库错误。
5. 联调加购、收藏、未登录和会话变化。验证未设置预算、零预算和超支提示，并检查超支时仍可继续购物。
