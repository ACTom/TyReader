# TyReader

TyReader 是一个本地小说阅读器，是 AwayReader（Delphi，仅 Windows，2008–2017）的新版。
它用 Lazarus 和 FPC 重写，界面全部使用 TyControls 皮肤控件，目标是同一份代码能在 Windows、Linux、macOS 上编译运行。
原来的域名已经过期，所以产品改名为 Ty 开头。

## 现在能做什么（阶段 1：能读）

- 打开 TXT 文件：对话框、拖放、命令行参数、最近阅读都可以。
- 自动识别编码：带 BOM 的 UTF-8 / UTF-16、无 BOM 的 UTF-8、GBK、Big5；可在菜单里手动指定，并按书记住。
- 阅读区按比例字体排版，只排版用到的段落；支持按行、按页、按段翻页，鼠标滚轮，可选的右侧滚动条，底部进度条。
- 记住每本书读到哪：位置变化后 10 秒内写盘，关闭和换书时也写盘。书在磁盘上挪了位置也认得（按大小和文件头的哈希识别）；同一路径的文件被改过（比如追加了章节），按路径认出，位置按新长度折算。
- 没开书时显示最近阅读列表：书名、进度、上次阅读时间。选中一本按 Delete 键，就把它连同阅读位置从列表里移除（不删文件，也不再确认）。
- 外观设置：主题和明暗模式、字体、字号、行距、段距、首行缩进、四边距、是否显示滚动条。改动即时生效。（字距的设置项在阶段 3 加入。）
- 界面只有简体中文。

## 计划

- 阶段 2，能找：侧栏、自动目录和目录规则、书签、查找、跳转。
- 阶段 3，读得舒服：全屏、自动翻页、阅读配色和背景图、快捷键自定义、复制当前页、另存为。
- 阶段 4，附加：朗读、简繁转换、托盘和老板键、休息提醒、UMD 和 EPUB、关于窗口。

## 构建

需要：

- Lazarus 4.4 和 FPC 3.2.2
- TyControls（`tycontrols` 包），并已在 Lazarus 里注册（`lazbuild` 和 IDE 要能找到它）

然后在项目目录下：

```
lazbuild TyReader.lpi
```

生成 `TyReader.exe`（Linux 和 macOS 上没有 `.exe` 后缀）。目前只在 Windows 上编译和运行过，其他平台还没有验证。

## 运行测试

```
lazbuild tests\tyreadertests.lpi
tests\tyreadertests.exe --all --format=plain *> tests\out.txt
```

`*>` 是 PowerShell 的写法；在 cmd 里写成 `> tests\out.txt 2>&1`。LCL 程序的输出要重定向到文件再看。只跑一组测试用 `--suite=TSessionTest` 这样的参数。

打开大文件的耗时测试需要样本文件，先生成：

```
powershell -File tools\make-fixtures.ps1
```

样本写在 `tests\fixtures\`（不进 git）。没有样本时这个测试会跳过。

## 数据存在哪

设置和阅读记录是两个 JSON 文件（`settings.json`、`library.json`），可以直接查看和手工备份。

- 默认存在当前用户配置目录下的 `TyReader` 文件夹（Windows 上是 `%LOCALAPPDATA%\TyReader`），和程序文件叫什么无关。
- 程序所在目录下有 `data` 文件夹时，改存到那里，这就是便携模式。
- 命令行参数 `--data-dir=<路径>` 可以指定别的目录，优先级最高。

例如：`TyReader.exe --data-dir=D:\books\data D:\books\小说.txt`

## 许可证

计划沿用 AwayReader 的 Apache-2.0 许可证；许可证文件还没有加入仓库。
