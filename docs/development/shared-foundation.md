# 公共基础接入指南

2026-12-02：已实现公共契约、RDB 初始化和导航骨架，业务服务实现仍由各模块提供。

## 代码入口

| 位置（entry/src/main/ets 下） | 用法 |
|---|---|
| models/Models.ets | 导入公共领域对象、DTO 和枚举，不自行复制 |
| models/contracts/Services.ets | 模块 implements 对应服务接口；不跨模块导入私有实现 |
| models/contracts/Result.ets | 返回成功或失败联合类型，错误码统一 |
| infrastructure/AppContainer.ets | appContainer 统一持有数据库、会话、偏好及待注册服务 |
| infrastructure/database/Database.ets | initialize、run、transaction；应用首页等待初始化后显示导航 |
| infrastructure/database/Schema.ets | schema v1 十张表、索引与约束，公共变更由组长维护 |
| infrastructure/SessionContext.ets | current、isCurrent、replace；Account 完成凭据验证后切换会话 |
| infrastructure/preferences/AppPreferences.ets | 仅非敏感显示偏好，不能保存认证凭据 |
| navigation/Routes.ets | openRoute(RouteName.PRODUCT_DETAIL, { id: productId })；统一路径栈 |
| common/theme/Theme.ets | 统一颜色、边距、圆角和按钮尺寸 |
| common/utils/DomainRules.ets | 整数分、行金额、上海月度时间区间 |

仓库首页为 ArkUI Navigation + Tabs 四栏骨架。二级页使用 NavDestination 默认返回机制；我的页提供登录、订单占位入口。组员提交业务根组件后，由组长替换 Index 的 section 和 destination 分支，不由各模块创建自己的一级导航。缺省页面不伪造用户、订单或统计数据。

## 服务注册与数据访问

组长在组合入口构造业务服务并赋给 appContainer 对应字段。未接入服务为 undefined；页面必须处理未注册状态，不强制断言为已实现。不提供会误报成功的假服务。

Repository 使用 database.run(store => ...) 读写，复合写入使用 database.transaction(store => ...)。回调内直接使用传入 store，不再次调用 run/transaction，避免队列自锁。查询结果必须 finally close。仅在事务成功后发出业务更新通知。

事务与会话切换共享串行队列。用户服务先捕获 session.current()，进入数据库队列后再次检查 isCurrent 及 userId，SQL 始终绑定该 userId；异步返回页面前也复查 generation。replace 仅由认证服务在验证后调用，不是页面登录后门。SessionContext 不实现身份校验，Account 负责认证。

数据库打开启用加密及 S3，execute 在写连接上设置并核验 foreign_keys；初次初始化在事务中建表并设置版本，高于支持版本拒绝打开，不删库恢复。未来版本需新增迁移；当前只支持 v0→v1。自动备份已关闭，避免未来凭据进入模板备份。

## 明确未实现

商品种子数据导入、认证加密算法、各业务 Repository/Service、完整页面及刷新事件总线尚未实现。商品数据和资源清单确认后由 Catalog 与组长统一安排导入，不擅自填入外部图片。事务总额、用户归属和幂等规则仍须在业务实现中落实，基础设施不自动替服务完成校验。

CheckoutQuote.budget 调整为可选，避免 Checkout 核心反向依赖 Extras；界面可通过 BudgetService 组合提醒。Result 使用 ok/value 或 ok/code/message/retryable 联合类型；FavoriteService.list 使用 Pagination。其余字段以 Models.ets 为编译契约。

## 已执行验证

- assembleHap 构建通过；仍有 RDB 可能抛异常的 SDK 提示，未配置签名。
- python scripts/check_schema.py：十张表、外键、数量、唯一键、默认地址、月份、零预算、订单状态、幂等键、行金额及回滚约束通过。该测试为主机 SQLite，不替代设备 RDB。
- 本地 Phone 模拟器安装及启动成功；布局读取确认初始化结束，显示 HarmonyMall. 及首页、购物车、消费、我的。
- 首次设备验证发现 querySql 与写连接的 PRAGMA 状态不同，已改为 execute 在写连接设置与读取，设备初始化通过。

后续必须补业务服务测试与跨用户、重复提交、支付取消竞争等集成测试，不能将本次骨架验证当作完整业务验收。
