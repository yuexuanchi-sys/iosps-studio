---
id: T-0804
title: 礼物交付校验与生日当天惊喜预案
milestone: M8
status: backlog
priority: P0
modules: docs, infra
features: F-01, F-03, F-04, F-05
depends: T-0803
verify: L0
owner: AI+用户
updated: 2026-12-02
---

# T-0804 · 礼物交付校验与生日当天惊喜预案

## 目标

在最终全功能 Release 包通过云端验收后，提供一份傻瓜化的本地私人祝福装填步骤、交付前 5 分钟核对单与朋友 Mac 首次打开指引，确保送出当天零意外。

## 对应源码

`content/README.md`、`docs/workflow/mac-install-guide.md`、`STATUS.md`。

## 实施顺序

1. 编写本机装入个人祝福文案、彩蛋照片与语音文件的三步操作说明（全程在本地完成，严禁提交 Git）。
2. 提供交付物核对清单：ZIP 包完整性、图文打开指引、朋友生日日期与连点爱心彩蛋验证、离线运行确认。
3. 衔接 [T-0805](../../../tasks/T-0805-restore-private-repository.md) 将临时公开的 GitHub 仓库恢复为私有。

## 验收标准

- [ ] AC1　装填与交付核对清单步骤清晰可直接照做，`git status` 确认无任何 `content/private/` 内容被追踪。
- [ ] AC2　图文安装说明与最终软件正式名称、界面截图一致。

## 验证与交接

运行 `python tools/check_repo.py` 确认 0 error，完成后进入 `T-0805` 恢复私有仓库。
