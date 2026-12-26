# 开发说明

## 构建

需要：

- Lazarus 4.4 和 FPC 3.2.2
- TyControls（`tycontrols` 包），并已在 Lazarus 里注册（`lazbuild` 和 IDE 要能找到它）

然后在项目目录下：

```
lazbuild TyReader.lpi
```

生成 `TyReader.exe`（Linux 和 macOS 上没有 `.exe` 后缀）。目前只在 Windows 上编译和运行过。Linux 上用 Lazarus 4.8 / FPC 3.2.2（WSL 的 Ubuntu）加 `--ws=gtk2` 编译通过，能生成可执行文件；那台机器没有图形显示，所以还没有真正运行过。macOS 没有试过。

程序启动时从它旁边的 `languages` 文件夹加载 TyControls 对话框的中文文字（`tycontrols.strconsts.zh_CN.po`，从 TyControls 的 `languages` 目录原样复制而来；TyControls 的界面文字变了要重新复制）。发布时要把这个文件夹和程序放在一起，缺了它对话框按钮会是英文。

## 运行测试

```
lazbuild tests\tyreadertests.lpi
tests\tyreadertests.exe --all --format=plain *> tests\out.txt
```

`*>` 是 PowerShell 的写法；在 cmd 里写成 `> tests\out.txt 2>&1`。LCL 程序的输出要重定向到文件再看。只跑一组测试用 `--suite=TSessionTest` 这样的参数。

打开大文件的耗时测试和绘制耗时测试需要样本文件，先生成：

```
powershell -File tools\make-fixtures.ps1
```

样本写在 `tests\fixtures\`（不进 git）。没有样本时这些测试会跳过。外观样张和绘制耗时（`paint-times.txt`）写在 `tests\out\`。

## 数据存在哪

设置和阅读记录是两个 JSON 文件（`settings.json`、`library.json`），可以直接查看和手工备份。

- 默认存在当前用户配置目录下的 `TyReader` 文件夹（Windows 上是 `%LOCALAPPDATA%\TyReader`），和程序文件叫什么无关。
- 程序所在目录下有 `data` 文件夹时，改存到那里，这就是便携模式。
- 命令行参数 `--data-dir=<路径>` 可以指定别的目录，优先级最高。

例如：`TyReader.exe --data-dir=D:\books\data D:\books\小说.txt`
