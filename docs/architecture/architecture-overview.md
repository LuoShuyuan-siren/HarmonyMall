# 架构概览

Phase 0 架构原则，未实现业务架构代码，不冻结字段、接口或数据库表。

单 entry HAP，保留 Stage / UIAbility 官方入口。按 catalog、shopping、account、extras 模块划分，采用轻量 MVVM：页面展示与事件 → ViewModel 状态协调 → Service / Repository → infrastructure。页面不得直接操作数据库。

common 提供公共组件、主题、常量与工具；models 是公共数据契约；navigation 统一维护 Navigation + NavPathStack 和四栏导航。业务依赖公共契约与设施，不直接引用其他模块私有页面或 Repository 实现。跨模块协作由组长先确认公共接口。

ArkUI 状态管理 V1；Preferences 用于轻量偏好，RelationalStore 用于关系数据，本地 JSON 提供模拟商品，本地图片提供商品展示。具体存储职责及事务设计后续统一确定。

金额整数分，用户数据按 ID 隔离，订单保留成交快照，统计基于有效订单。禁止明文密码，模拟支付不接真实渠道。

本阶段仅目录占位。完整原型、公共模型及接口到位后，先确认公共契约，再并行开展组员业务。公共主题与导航须组长批准修改。

## 设计阶段更新

2026-12-02 组长已授权进入公共数据模型、数据库表和跨模块契约设计，新增 data-models.md、database-schema.md、module-interfaces.md 作为 v0.1 协作设计基线，取代本文前述“尚不冻结具体字段”的阶段状态。当前仍未实现接口、数据库或业务功能，页面原型仍待提供。
