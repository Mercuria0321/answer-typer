# Answer Typer · 打字机

[![release](https://img.shields.io/github/v/release/Mercuria0321/answer-typer?color=blue)](https://github.com/Mercuria0321/answer-typer/releases/latest)
[![license](https://img.shields.io/github/license/Mercuria0321/answer-typer)](LICENSE)
[![platform](https://img.shields.io/badge/platform-Windows%2010%20%2F%2011-0078d4)](https://github.com/Mercuria0321/answer-typer/releases/latest)

**中文** · [English](README.en.md)

把剪贴板里的文字，以**真实键盘输入**的方式送进任意输入框。

专治一类网站：富文本答题框禁用了粘贴，Ctrl+V 要么没反应，要么文字能显示但一换题、一刷新就消失。

```text
复制答案  →  点进输入框  →  点【开始输入】  →  自动逐字打完
```

![演示](docs/demo.gif)

<sub>演示：左侧是目标输入框（逐字出现），右侧是打字机窗口。没开加速，实际就是这个速度。</sub>

---

## 它解决的是什么问题

很多在线答题/作业系统用的是 wangEditor、Quill、TinyMCE 这类**受控富文本编辑器**。内容存在编辑器自己的数据模型里，页面上看到的只是渲染结果。

于是：

| 做法 | 现象 |
| --- | --- |
| `Ctrl+V` | 文字出现了，但切题或刷新后消失（模型没收到） |
| 控制台改 DOM / `execCommand` | 同上，下次渲染被覆盖 |
| 脚本模拟剪贴板事件 | 部分站点能过，但同样绕不过模型校验 |
| **手打** | 正常保存 |

这个工具把手打的过程自动化了。

## 原理

用 Windows 的 `SendInput` + `KEYEVENTF_UNICODE`，把每个字符作为一次真实的键盘事件发送：

```csharp
INPUT[] a = new INPUT[2];
a[0].u.ki.wScan   = (ushort)c;
a[0].u.ki.dwFlags = KEYEVENTF_UNICODE;              // 按下
a[1] = a[0];
a[1].u.ki.dwFlags = KEYEVENTF_UNICODE | KEYEVENTF_KEYUP; // 抬起
SendInput(2, a, Marshal.SizeOf(typeof(INPUT)));
```

对操作系统和浏览器而言，这和你在键盘上敲字没有任何区别——不经过剪贴板，不触发 `paste` 事件，编辑器会把内容写进自己的模型，因此**切换题目不会丢**。

因为是码点直接输入，中文、标点、换行都不需要输入法，也不会有候选框。

## 下载

去 [Releases](https://github.com/Mercuria0321/answer-typer/releases/latest) 下载最新版本的 zip，解压到任意目录即可，无需安装。

解压后得到 5 个文件（没有子目录）：

```
answer-typer.ps1    主程序
answer-typer.cmd    启动器（双击这个）
使用说明.txt
README.md
LICENSE
```

系统要求：Windows 10 / 11，自带 PowerShell 5.1 即可，不需要装任何东西。

> 为什么不提供 .exe：自己编译的二进制没有签名，每次双击都会被 Microsoft Defender SmartScreen 拦住。用 PowerShell 承载界面就不会有这个问题。详见[下文](#为什么是-powershell-脚本不是-exe)。

## 用法

1. 复制要输入的文字（Ctrl+C）
2. 双击 `answer-typer.cmd`（或建个快捷方式指向它）
3. 用鼠标点进目标输入框，让光标在里面闪
4. 窗口底部确认「目标窗口：xxx」是你要输入的地方
5. 点【开始输入】

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\answer-typer.ps1
```

可选参数：

```powershell
# 每字符间隔 2 毫秒（默认 6，越小越快）
powershell -NoProfile -ExecutionPolicy Bypass -File .\answer-typer.ps1 -Speed 2
```

### 界面

| 控件 | 作用 |
| --- | --- |
| **开始输入** | 把剪贴板内容打进「目标窗口」 |
| **重新读取剪贴板** | 换了内容后点一下，更新字数显示 |
| **归位** | 窗口挪回右下角 |
| **自动清洗 Markdown** | 默认勾选，打字前把 ` ** `、` ✳ `、` # `、表格竖线等去掉 |
| 底部灰字 | 当前记住的目标窗口，文字会去这里 |
| 状态栏 | 进度、字数、以及出错原因 |

### 清洗 Markdown 符号

从网页、AI 对话、笔记软件复制内容时，剪贴板里往往存的是 **Markdown 源码**而不是纯文本。直接打进去就会变成 `✳**帧是如何生成的**：…` 这种东西。

勾选「自动清洗 Markdown 符号」（默认开）后，打字前会先做这些处理：

| 原文 | 变成 |
| --- | --- |
| `**粗体**`、`__粗体__`、`~~删除~~` | `粗体`、`粗体`、`删除` |
| `*斜体*`、`_斜体_` | `斜体` |
| `## 标题` | `标题` |
| `- 列表项`、`* 列表项` | `列表项`（保留缩进） |
| `> 引用` | `引用` |
| `[文字](https://…)`、`![图](a.png)` | `文字`、`图` |
| 表格数据行（｜ 列1 ｜ 列2 ｜ 形式） | 去掉两端竖线，中间竖线换成空格 |
| 表格分隔行（｜---｜---｜） | 整行丢弃 |
| 行内代码 `` `code` `` | `code` |
| 装饰符号 `✳ ✱ ✲ ✻ ✼ ✨ ✅` | 去掉 |
| 零宽字符、3 行以上连续空行 | 去掉 / 压成 1 行 |

刻意**不动**的：`2*3*4` 这类算式、`snake_case_name` 这类标识符——单星号和下划线只在两侧都不是字母数字时才当作强调处理。

窗口第二行会显示「剪贴板 83 字 → 清洗后 78 字」并预览清洗结果；不想清洗就把勾去掉，原样输入。
### 窗口位置

- 默认出现在屏幕右下角，离边缘 24px，不压任务栏
- 拖标题栏可随意移动，关闭时记住位置
- 记录的位置若超出屏幕范围（换显示器、改分辨率），自动回退到右下角
- 位置保存在脚本同目录的 `answer-typer-position.txt`，删掉即恢复默认

## 为什么是 PowerShell 脚本，不是 exe

一开始编译成了 exe，但这台机器每次双击都会被 **Microsoft Defender SmartScreen** 拦住（「阻止了无法识别的应用启动」）——自己编译的二进制没有数字签名，按文件声誉判定，加杀毒软件白名单也管不了。

改成 PowerShell（系统自带、有微软签名）承载 WinForms 界面后，不再触发 SmartScreen，也不留下任何二进制文件。

## 已知限制

- 只管纯文本。图片、表格、带格式的内容打不出来
- 有字数上限的输入框，超出部分会被丢弃（和手打一致）
- 个别密码框、银行安全控件会屏蔽合成输入
- 极少数字符（如代理对表情符号）可能显示为方框
- 需要目标程序接受键盘输入（画布自绘且不处理按键的组件除外）
- 速度约 6ms/字符，1000 字约 6 秒

## 安全说明

- 纯本地运行，不联网
- 只读剪贴板 + 模拟键盘，不读写文件（除位置文件和错误日志）
- 源码就是 `answer-typer.ps1` 本身，可用记事本逐行阅读

需要说明的是：这类程序的行为特征（读剪贴板 + 模拟按键）和键盘记录器一致，部分安全软件会拦。这是它的性质决定的，请自行判断是否信任。

## 使用边界

这个工具只负责**把文字送进去**。它不会替你写答案，也不改变任何网站的规则。用它提交内容前，请确认这样做符合你所在机构的规定。

## 环境

- Windows 10 / 11
- PowerShell 5.1（系统自带）

## License

[MIT](LICENSE)