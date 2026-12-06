# 本地生日素材

组装「拾光簿」的生日祝福、悄悄话彩蛋与专属语音时，个人素材只放在已忽略的 `content/private/`，通过可信的私下渠道在目标 Mac 准备。基础 ZIP、Git、CI、截图和测试数据只使用许可明确或虚构素材。「作品回忆」的时间线来自 App 内成功保存的修图作品，按 [PRD §3](../docs/product/prd.md) 和 [T-0302](../tasks/T-0302-edited-photo-memories.md) 验收。完整三步装填与交付前 5 分钟核对单见 [礼物交付与生日惊喜预案](../docs/workflow/gift-delivery-runbook.md)。

## 准备清单

| 项 | 推荐准备 | 写到哪里 |
|---|---|---|
| 生日祝福 | 首页与全屏生日模式使用的自写文字，UTF-8 纯文本，可换行 | `wishes.txt` |
| 彩蛋悄悄话 | 私下的祝福、暗号或梗，由首页「连点爱心」3 下或 `⌘⇧E` 打开；支持用单独一行 `---` 分隔多条悄悄话签 | `easter-egg.txt` |
| 生日歌或语音祝福 | 可选：自录的 `.m4a` 或 `.mp3`；缺省或损坏时自动优雅回退至内置原创八音盒旋律 | `audio/` |
| 重要日期 | 倒计时、年龄与相识天数纪念标签的可选素材 | `memories.json` 的 `birthday`、`metOn` |

在 Windows PowerShell 中创建本地暂存目录（已被 `.gitignore` 忽略，严禁入库）：

```powershell
New-Item -ItemType Directory -Force content/private, content/private/audio
```

在目标 Mac 上创建「拾光簿」运行时读取目录：

```bash
mkdir -p "$HOME/Library/Application Support/org.iosps.birthday/content/private/audio"
```

## 本地素材目录结构

```text
content/private/
├── memories.json
├── wishes.txt
├── easter-egg.txt
└── audio/
    └── sample-wish.m4a
```

## 兼容的生日素材清单 v1

字段和文件名沿用经过验证的 GiftKit v1。以下是虚构数据，生日配置的 `memories` 填空数组。旧原型的合成事件与照片继续用于 [v1 兼容性测试](../app/Tests/GiftKitTests/GiftManifestTests.swift)。

```json
{
  "schemaVersion": 1,
  "birthday": "2000-02-29",
  "metOn": "2024-05-04",
  "wishesPath": "wishes.txt",
  "audioPath": "audio/sample-wish.m4a",
  "easterEggPath": "easter-egg.txt",
  "memories": []
}
```

| 字段 | 约定 |
|---|---|
| `schemaVersion`、`memories` | v1 解析器必填。生日配置使用整数 1 和空数组 |
| `birthday`、`metOn` | 可省略的公历日期 `YYYY-MM-DD` |
| `wishesPath`、`audioPath`、`easterEggPath` | 可省略，填写时引用存在且类型正确的普通文件（音频支持 `.m4a`/`.mp3`） |
| 路径 | 以包根目录为基准，用 `/` 分隔。使用真实文件大小写。不得含空段、`.`、`..`、冒号、绝对路径、反斜杠和 ASCII 控制字符；路径组件不可用空格或点结尾。导入层拒绝符号链接和逃逸根目录的解析结果 |

生日素材配置由 GiftKit 解析，Mac 壳检查路径、类型、文件存在与音频可解码性。清单配置失败时保留上一份成功版本；本地音频缺失、损坏或为非法符号链接时，保留完整文字祝福并自动切换至内置原创八音盒旋律且给出温和中文提示。生日与相识计算按本机公历自然日，2 月 29 日沿 D-10 处理。

已安装的「拾光簿」从 `~/Library/Application Support/org.iosps.birthday/content/private/` 读取 `memories.json` 及其引用的祝福、彩蛋与语音文件。私下准备或更新素材后，可在顶部「生日」菜单选择 **「重新加载生日素材」** 立即生效。私密素材绝不放进 App 包或 Git 仓库。

准备完毕后，只需确认「生日素材已放好」与素材种类和数量。真实日期、祝福、录音和暗号只留在本地目录。
