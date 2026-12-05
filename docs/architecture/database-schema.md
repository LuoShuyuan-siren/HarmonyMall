# 本地数据库设计 v0.1

设计稿；不执行建表、不生成数据库文件。计划使用单个 HarmonyMall RDB，初始 schemaVersion=1，Preferences 仅用于非敏感偏好。公共初始化、事务及迁移由组长负责。

## 类型与约束

下列 PK 为主键，FK 为外键，UQ 为唯一约束；除标注 NULL 外均 NOT NULL。string→TEXT，number→INTEGER，boolean→INTEGER CHECK(value IN (0,1))。ID 不自增。金额限制 0—9007199254740991，数量 CHECK 1—99，聚合与乘法在服务层额外检查安全整数。手机号 TEXT。所有 SQL 参数绑定。

| 表 | 列及约束 |
|---|---|
| categories | id TEXT PK, name TEXT, sort_order INTEGER |
| products | id TEXT PK, category_id TEXT FK categories(id) RESTRICT, name TEXT, description TEXT, price_cents INTEGER CHECK非负安全整数, image_key TEXT, is_active INTEGER CHECK布尔, sort_order INTEGER, updated_at INTEGER |
| users | id TEXT PK, username TEXT UQ, display_name TEXT, created_at INTEGER, updated_at INTEGER |
| user_credentials | user_id TEXT PK FK users(id) CASCADE, password_hash TEXT, salt TEXT, kdf TEXT, iterations INTEGER CHECK>0 |
| addresses | id TEXT PK, user_id TEXT FK users(id) CASCADE, recipient TEXT, phone TEXT, region TEXT, detail TEXT, is_default INTEGER CHECK布尔, created_at INTEGER, updated_at INTEGER |
| cart_items | id TEXT PK, user_id TEXT FK users(id) CASCADE, product_id TEXT FK products(id) RESTRICT, quantity INTEGER CHECK 1—99, selected INTEGER CHECK布尔, created_at INTEGER, updated_at INTEGER, UQ(user_id,product_id) |
| favorites | user_id TEXT FK users(id) CASCADE, product_id TEXT FK products(id) RESTRICT, created_at INTEGER, PK(user_id,product_id) |
| budgets | user_id TEXT FK users(id) CASCADE, month TEXT, limit_cents INTEGER CHECK非负安全整数, updated_at INTEGER, PK(user_id,month) |
| orders | id TEXT PK, user_id TEXT FK users(id) RESTRICT, status TEXT CHECK枚举, total_cents INTEGER CHECK非负安全整数, recipient_snapshot TEXT, phone_snapshot TEXT, region_snapshot TEXT, detail_snapshot TEXT, client_request_id TEXT, created_at INTEGER, paid_at INTEGER NULL, cancelled_at INTEGER NULL, UQ(user_id,client_request_id) |
| order_items | id TEXT PK, order_id TEXT FK orders(id) RESTRICT, product_id TEXT, product_name_snapshot TEXT, category_id_snapshot TEXT, category_name_snapshot TEXT, image_key_snapshot TEXT, unit_price_cents INTEGER CHECK非负安全整数, quantity INTEGER CHECK 1—99, line_total_cents INTEGER CHECK非负安全整数 |

orders 额外 CHECK：待支付两个状态时间均 NULL；已支付 paid_at 非空且 cancelled_at 为 NULL；已取消反之。时间非负，状态时间不得早于 created_at。行金额等式、订单总额等式在事务中核验；长度、月份格式与标准化用户名遵循 data-models.md。

order_items 的 product_id/category_id_snapshot 不设置商品外键，历史快照不依赖目录数据生存。商品下架使用 is_active，不物理删除；用户与订单无删除接口。订单和快照创建后不可修改内容，仅允许规定状态转换。

## 索引

- products(category_id,is_active,sort_order,id)；products(is_active,price_cents,id)。
- addresses(user_id,is_default)、cart_items(user_id,selected)、favorites(user_id,created_at)。
- orders(user_id,status,paid_at)、orders(user_id,created_at,id)、order_items(order_id)。
- 唯一键本身提供用户名、购物车、收藏、预算及幂等请求查找索引。

同用户默认地址至多一个通过写事务先清除原默认再设置保证；首个地址自动默认，删除默认地址后按 created_at、id 选择剩余首项。地址操作全部串行写入。实现时可验证 RDB 部分唯一索引能力后再加强约束，不能仅依赖页面校验。

## 事务边界

1. 初始化：启用并验证外键；创建 schema 和索引；校验本地商品 JSON 引用与金额后，在事务中幂等导入。种子版本单独记录，失败回滚，不清空用户业务数据。
2. 注册：标准化用户名、生成凭据、users 与 user_credentials 原子插入；唯一冲突返回 USERNAME_TAKEN。
3. 订单创建：检查 SessionContext、幂等请求、报价、地址归属、最新价格与可用性；插入 orders/items；仅清除本次仍与报价一致的购物车项；全部同事务提交。中途购物车变更返回 CART_CHANGED，保留用户数据。
4. 模拟支付：条件更新 WHERE id=? AND user_id=? AND status=PENDING_PAYMENT；同事务记录 paid_at。已支付重复调用返回原结果；已取消则失败。取消使用同类条件更新。支付与取消并发仅一方成功。
5. 地址默认切换、购物车 upsert、收藏切换均在串行写入事务内执行，依靠唯一约束防重。数量超99返回校验错误，不静默截断。
6. 月度统计在一致读事务内汇总已支付订单及快照，不建独立消费流水表；分类合计必须等于总消费。预算影响读取相同消费口径。

每次读写带 user_id 条件；order_items 必须通过归属用户的订单关联查询。公开商品目录不要求登录。退出或切换用户等待旧写事务结束，再更换会话，避免校验后身份变化。

## 升级与恢复

使用 RDB version 驱动有序迁移，每次迁移事务内完成，失败保留旧数据并报错，不通过删库恢复。未知更高版本拒绝写入。禁止把真实用户数据库提交到仓库。数据库文件及认证凭据不得写日志；不依赖官方模板自动备份保存凭据，实施前检查并排除敏感数据备份。

## 公共基础实现同步

schema v1、十张表和索引已实现于 Schema.ets，Database.ets 提供加密 S3 打开、外键启用、初始事务建表及串行事务入口。默认地址另有部分唯一索引增强约束。种子数据导入及业务 Repository 尚未实现；新版迁移需显式新增，禁止清库升级。

## 签到优惠券扩展（schema v4）

本次授权增加checkins(user_id,day,created_at)，主键(user_id,day)，记录每日签到；checkin_rewards(user_id,cycle,coupon_id)，主键(user_id,cycle)，coupon_id唯一，保证每累计30天奖励一次。两表用户与券字段为外键。coupons.order_id改为可空：订单抽奖券保留订单引用及唯一约束，签到券无订单引用，通过checkin_rewards关联来源。升级保留已有券及支付记录，方案与验证见[签到说明](../development/checkin-coupons.md)。

## 退款售后扩展（schema v5）

refunds记录每个order_items的整项售后（item_id唯一）：用户、状态PROCESSING/SUCCESS、原因、整数分实退金额、申请及完成时间；support_messages记录按用户隔离的USER/SUPPORT本地对话。售后不覆盖原支付流水或删除订单。成功退款从消费统计扣除，详见[售后说明](../development/after-sales.md)。
