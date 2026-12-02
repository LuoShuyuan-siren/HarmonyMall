# 开发环境与验证

记录日期：2026-12-02。团队应统一版本，以下为本机实际检测值，不作为成员机器绝对路径配置。

| 工具 | 实际版本 |
|---|---|
| DevEco Studio | 26.0.1.450 Release |
| SDK | API 26，26.0.1.130 |
| Compatible SDK | 6.1.1(24) |
| 配套 Node.js | 24.14.1 |
| Git | 2.53.0.windows.1 |

使用 IDE 配套 tools/hvigor、tools/ohpm、tools/node，以及 sdk/default 下工具链。安装目录通过本机 IDE 设置确定，不向仓库写入成员专属路径。local.properties 不提交。

打开根目录，同步依赖，选 Phone 模拟器运行 EntryAbility。命令行用配套 Node.js 执行配套 tools/hvigor/bin/hvigorw.js，参数：

```text
--mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon
```

DEVECO_SDK_HOME 指向本机 IDE sdk，JAVA_HOME 指向配套 jbr；只设置当前终端环境，不要求修改全局 PATH。

实际验证：基础工程 BUILD SUCCESSFUL，生成 entry/build/default/outputs/default/entry-default-unsigned.hap。未配置签名；本地模拟器 hdc 安装返回 install bundle successfully，aa start 返回 start ability successfully。用户确认模拟器已开机；Hello World 画面待人工目视确认。

曾遇 Windows 应用控制拦截 SDK DLL，用户处理后重构建通过。不得将安全策略变更作为团队必要配置。
