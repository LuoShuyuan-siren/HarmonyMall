# Account 模块接入

组员 3 负责 F14–F19。Account 实现注册、登录和退出、我的页、昵称编辑、收货地址管理和历史订单列表。订单列表通过公共 `OrderService` 查询，订单详情继续走购物交易模块的 `ORDER_DETAIL`。

## 组长接入

在 `entry/src/main/ets/pages/Index.ets` 引入以下入口。

```typescript
import { AccountHome } from '../features/account/pages/AccountHome';
import { AccountDestination, isAccountDestination } from '../features/account/pages/AccountDestination';
import { registerAccountServices } from '../features/account/services/AccountServices';
```

1. 在应用初始化成功后、设置 `ready = true` 前调用 `registerAccountServices(appContainer)`。它向现有容器注册 `auth`、`profile`、`addresses`。
2. 用 `AccountHome()` 替换「我的」Tab 的占位内容。
3. 在根组件的 `destination(name)` 中匹配 `isAccountDestination(name)`，命中后直接渲染 `AccountDestination({ route: name })`，其余路径继续使用现有分支。Account 组件已经包含 `NavDestination`，由团队共用路径栈管理返回。
4. 购物交易模块注册 `appContainer.orders` 并接入 `ORDER_DETAIL` 后，可联调真实历史订单、分页和详情。结算通过 `appContainer.addresses.list()` 读取当前账户的地址。

## 行为约定

- 注册成功后进入登录页，退出或重启进程后需重新登录。密码保留原始空白，本地只保存加盐的 PBKDF2-HMAC-SHA256 派生值与参数。原生 API 用法见华为的 [PBKDF2 文档](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides-V5/crypto-key-derivation-using-pbkdf2-V5/)。
- 地址电话按字符串保存，接受 7–15 位数字及常见格式字符。首条地址自动默认。删除默认地址或取消其默认状态时，按创建时间和 ID 选出剩余首项。仅一条地址时保留默认状态。
- 个人信息和地址编辑有放弃确认。历史订单缺少订单服务时显示可重试的提示，有服务时只展示公共契约返回的订单。

## Phone 联调

使用两个演示账号检查注册、重名、错误密码、退出、昵称保存、添加和切换默认地址、删除默认地址及跨账号隔离。接入 Shopping 后，以一个账号生成订单并检查列表、空态、分页和详情，再切换账号验证历史记录隔离。首次设备验证需检查原生密码派生的兼容性和耗时。
