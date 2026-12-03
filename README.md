# HarmonyMall

《移动应用开发》五人课程项目：HarmonyOS NEXT 原生综合商城，面向数码、服饰、生活用品，强调理性消费、预算管理和消费统计。品牌理念：Less, but better.。

首次课堂汇报为 2026 年 12 月 7 日。团队主入口当前为公共导航与服务骨架。商品模块已在 `feature/catalog` 工作分支实现 V0.1 的首页、分类、搜索和详情，并完成独立演示构建。主入口接入与跨模块联调待完成。

技术栈与约束见 [AGENTS.md](AGENTS.md)。采用单 HAP、轻量 MVVM 和业务模块化；过程采用增量模型。

## 文档入口

- [功能需求](docs/requirements/functional-requirements.md)
- [架构](docs/architecture/architecture-overview.md)
- [环境与构建](docs/development/environment.md)
- [团队所有权](docs/development/team-ownership.md)
- [Git 协作](docs/development/git-workflow.md)
- [UI 规范](docs/design/ui-design-spec.md)
- [商品模块功能、组员对接与验收](entry/src/main/ets/features/catalog/README.md)

## 目录

AppScope 为应用配置，entry 为唯一 HAP。`entry/src/main/ets` 下的 `pages` 管理团队入口与公共页面，`common` 放公共基础能力，`models` 放公共模型，`navigation` 放导航，`infrastructure` 放持久化设施。`features` 下按 `catalog`、`shopping`、`account`、`extras` 分工。

## 开始开发

安装团队统一的 DevEco Studio 及配套 SDK，用 IDE 打开根目录，同步 ohpm 依赖，选择 Phone 模拟器。环境版本、构建命令和本地配置规则见环境文档。

各模块按公共契约和团队分工开发。预算用于提示预计影响，超支时保留购买操作。支付与认证采用课程演示方案，个性化推荐暂不纳入本阶段。

## 公共契约设计入口

- [公共数据模型](docs/architecture/data-models.md)
- [数据库表结构](docs/architecture/database-schema.md)
- [跨模块接口](docs/architecture/module-interfaces.md)

公共基础代码已落地，组员接入请阅读 [公共基础接入指南](docs/development/shared-foundation.md)。
