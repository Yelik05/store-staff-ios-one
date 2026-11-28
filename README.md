# 塔斯汀门店 iOS App（统一端）

原生 SwiftUI 工程，一个 App 内按账号角色区分权限：

| 角色 | 底栏 |
| --- | --- |
| 员工（staff）/ 店长（manager） | 首页 / 任务 / 排班 / 食安 / 我的 |
| 管理员（admin） | 首页 / 审核 / 团队 / 食安 / 我的 |
| 超级管理员（superadmin） | 首页 / 审核 / 团队 / 食安 / 我的（含报销审批与健康证核验） |

## 功能

- 登录、会话续期、个人资料与头像、修改密码、退出
- 首页：今日排班、待办任务、未读通知、快捷入口
- 任务：员工提交/查看审核结果；管理端审核通过/驳回
- 排班：员工查看、申请排班与排休；管理端审批
- 食安中心：制冰机消毒、测油换油、滤芯更换、产品留样、添加剂使用；效期检查；健康证公示与超管核验
- 消息：公告与私信、未读角标、通知深链
- 我的：考勤、薪资、量化分、报销、通讯录、日程
- 管理：员工名册、任务模板启停、健康证核验

## 云端构建

见仓库根目录 `codemagic.yaml`：

| Workflow | 用途 | 产物 |
| --- | --- | --- |
| `ios-one-unsigned-ipa` | 未签名，无需证书 | `StoreStaffOne-unsigned.ipa` |
| `ios-one-signed-ipa` | Ad Hoc 签名 | `build/ios/ipa/*.ipa` |

签名材料在 Codemagic → Code signing identities 配置，Bundle ID 可用环境变量 `BUNDLE_ID` 覆盖。
未签名包可用 Sideloadly / AltStore 自签安装。

## 本地要求

- Xcode 15+，iOS 16.0+
- 无需 CocoaPods / SPM 依赖
