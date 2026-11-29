# 贡献指南

感谢愿意花时间改进答印机（answer-typer）。

## 先看这里

这个工具只做一件事：**把剪贴板里的文字以真实键盘输入送进输入框**。

它不做的事（也不打算做）：

- 替用户生成、编写或补全答案
- 绕过网站的登录、防作弊、限时或次数限制
- 抓取、上传或分析用户的任何数据

符合上述定位的改进非常欢迎；偏离定位的 PR 会被拒绝，请先开 issue 讨论。

## 提交之前

```powershell
# 语法检查（必须 0 错误）
$e = $null
[void][System.Management.Automation.Language.Parser]::ParseFile("answer-typer.ps1", [ref]$null, [ref]$e)
$e.Count
```

- **文件编码必须是 UTF-8 with BOM**。PowerShell 5.1 读不带 BOM 的中文脚本会乱码，直接把字符串解析崩掉（`UnexpectedToken`）。用 VSCode 右下角切到 `UTF-8 with BOM` 再保存。
- 变量名别用 `$home`、`$input`、`$args`、`$error` 这类自动变量——`$HOME` 是只读的，赋值会直接抛异常。
- 界面上的中文文案请保持简洁，面向非技术用户。

## 提 PR

1. fork → 新建分支（`fix/xxx`、`feat/xxx`）
2. 改动尽量小而聚焦，一个 PR 一件事
3. 说明**为什么**要改，以及你在什么环境下验证过（Windows 版本、缩放比例）
4. 涉及窗口位置、DPI、焦点切换的改动，请附上实际截图或 GIF

## 报 bug

请用 issue 模板，并尽量提供：

- Windows 版本与显示缩放（如 150%）
- 目标是什么程序/网站（能说就说，不方便可略）
- 状态栏最后显示的文字
- 同目录下 `answer-typer-error.txt` 的内容（如果有）

## 提交信息

用 `feat:` / `fix:` / `docs:` / `refactor:` / `chore:` 前缀，一句话说清改了什么。

## 许可

贡献的代码按 [MIT](LICENSE) 授权。