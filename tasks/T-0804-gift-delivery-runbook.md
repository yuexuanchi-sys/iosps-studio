---
id: T-0804
title: 礼物交付校验与生日当天惊喜预案
milestone: M8
status: done
priority: P0
modules: docs, infra
features: F-01, F-03, F-04, F-05
depends: T-0803
verify: L0
owner: AI+用户
updated: 2026-12-05
---

# T-0804 · 礼物交付校验与生日当天惊喜预案

## 目标

在最终全功能 Release 包通过云端验收后，提供一份傻瓜化的本地私人祝福装填步骤、交付前 5 分钟核对单与朋友 Mac 首次打开指引，确保送出当天零意外。

## 对应源码

`docs/workflow/gift-delivery-runbook.md`、`content/README.md`、`docs/workflow/mac-install-guide.md`、`docs/workflow/images/`、`STATUS.md`。

## 实施顺序

1. 编写本机装入个人祝福文案、彩蛋悄悄话签与语音文件的三步操作说明（全程在本地完成，严禁提交 Git）。
2. 提供交付物核对清单：ZIP 包完整性、图文打开指引、朋友生日日期与连点爱心彩蛋验证、吹蜡烛许愿与离线语音祝福验证、离线运行确认。
3. 更新 `docs/workflow/mac-install-guide.md` 与界面截图，对齐最终正式名称「拾光簿」、高清图标与最终发行包 SHA-256，衔接 [T-0805](T-0805-restore-private-repository.md) 将临时公开的 GitHub 仓库恢复为私有。

## 验收标准

- [x] AC1　装填与交付核对清单步骤清晰可直接照做，`git status` 确认无任何 `content/private/` 内容被追踪。
- [x] AC2　图文安装说明与最终软件正式名称、界面截图一致。

## 验收记录（2026-12-05）

- 已编写 [gift-delivery-runbook.md](../docs/workflow/gift-delivery-runbook.md)（三步本地装填私人祝福/多签彩蛋/语音、交付前 5 分钟核对单、生日当天惊喜预案与试演重置命令）并同步更新 [content/README.md](../content/README.md)。
- 已更新 [mac-install-guide.md](../docs/workflow/mac-install-guide.md) 对齐正式名称「拾光簿」、最终交付包 SHA-256 `b4425a2bda2d79cee1b1281b41fa86186749a7dd5c8875bae02e65b714350fe7`（`47607275813`）与实景截图 `docs/workflow/images/iosps-home.png`、`docs/workflow/images/iosps-about.png`。
- 静态核对 `git ls-files content/private` 为空，双工作区 `python tools/check_repo.py` 0 error。

## 验证与交接

运行 `python tools/check_repo.py` 确认 0 error，完成后进入 `T-0805` 恢复私有仓库。
