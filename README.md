# HarmonyMall

《移动应用开发》五人课程项目：HarmonyOS NEXT 原生综合商城，面向数码、服饰、生活用品，强调理性消费、预算管理和消费统计。品牌理念：Less, but better.。

当前为 Phase 0 / V0.0。官方 Empty Ability 工程已创建，仅保留模板 Hello World；所有业务功能尚未实现。首次课堂汇报：2026年12月7日。

技术栈与约束见 [AGENTS.md](AGENTS.md)。采用单 HAP、轻量 MVVM 和业务模块化；过程采用增量模型。

## 文档入口

- [功能需求](docs/requirements/functional-requirements.md)
- [架构](docs/architecture/architecture-overview.md)
- [环境与构建](docs/development/environment.md)
- [团队所有权](docs/development/team-ownership.md)
- [Git 协作](docs/development/git-workflow.md)
- [UI 规范](docs/design/ui-design-spec.md)

## 目录

AppScope 为应用配置，entry 为唯一 HAP。entry/src/main/ets 下保留官方入口和页面，common 放公共基础能力，models 放公共模型，navigation 放导航，infrastructure 放持久化设施；features 下按 catalog、shopping、account、extras 分工，每模块含 pages、components、viewmodels、services、repositories。新增目录仅占位。

## 开始开发

安装团队统一的 DevEco Studio 及配套 SDK，用 IDE 打开根目录，同步 ohpm 依赖，选择 Phone 模拟器。首次运行先验证官方模板，再开发业务。环境版本及构建命令见环境文档。本机路径、签名及缓存不提交。

等待组长完整原型、公共模型及接口设计后再开始业务开发。预算仅提醒，不阻断消费。F23 个性化推荐暂不实现；不接入真实支付、后端、云认证、物流、真实库存或设备同步。

## 公共契约设计入口

- [公共数据模型](docs/architecture/data-models.md)
- [数据库表结构](docs/architecture/database-schema.md)
- [跨模块接口](docs/architecture/module-interfaces.md)

以上为设计基线，尚无实现；业务开发仍等待完整原型及组长实施安排。

公共基础代码已落地，组员接入请先阅读 [公共基础接入指南](docs/development/shared-foundation.md)。完整业务页面与服务尚未实现。
