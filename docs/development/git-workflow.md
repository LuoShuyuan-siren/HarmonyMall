# Git 协作

main 为稳定发布分支；develop 为集成分支。feature/catalog、feature/shopping、feature/account、feature/extras 均从统一 develop 基线创建。

首次克隆后切换本人业务分支，开发前同步 develop。仅提交所属模块；公共变更先获组长批准。向 develop 提 Pull Request，描述行为变化、验证结果及限制，由组长审查合并；阶段验收后由组长合并至 main。不要直接向 main 推送或强制覆盖共享历史。

提交使用 Conventional Commits，例如 feat(catalog): add product list、fix(shopping): correct cart total、docs: update development guide。首次提交为 chore: initialize HarmonyMall project structure。

提交前检查 git status、git diff、git diff --cached，运行相关验证。保留构建配置及依赖锁；排除缓存、产物、local.properties、签名和凭据，不上传原始课件或受限资料。禁止真实个人测试信息。

远程仓库必须 Private，组长确认账号、仓库名、文件与分支后再创建和推送。成员账号提供后再配置协作者。建议后续启用 main/develop PR 审查保护；未实际设置前不得声称已保护。
