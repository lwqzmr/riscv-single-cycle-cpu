# CONTRIBUTING.md — 新手 git 操作手册

> 目标读者：**从没用过 git、只下载过 ZIP 包**的同学。
> 每条命令都可以直接复制粘贴到 PowerShell 里，按顺序执行。
> 遇到看不懂的报错，翻到 [第 9 节](#9-报错翻译表)。

---

## 0. 一次性配置（只做一次）

### 0.1 装 Git

已经装好了就跳过。检查方法：

```powershell
git --version
```

看到 `git version 2.x.x` 就说明有。没有的话去 https://git-scm.com/download/win 下载，一路 Next。

### 0.2 告诉 git 你是谁

```powershell
git config --global user.name "你的名字"
git config --global user.email "你的邮箱"
```

> 这里的名字会出现在每一次提交记录里，写真实姓名或 GitHub 昵称都行，全组统一一下。

### 0.3 第一次克隆仓库

```powershell
cd C:\Users\你的用户名\Desktop
git clone https://github.com/lwqzmr/riscv-single-cycle-cpu.git
cd riscv-single-cycle-cpu
```

第一次 `clone` 会弹浏览器让你登录 GitHub，登录一次以后就不用再登了。

### 0.4 在仓库里单独设一次身份（推荐）

这样不会改到电脑上其他仓库的设置：

```powershell
git config user.name "你的名字"
git config user.email "你的邮箱"
```

注意这条**没有** `--global`，只对当前仓库生效。

---

## 1. 每天开工前（30 秒）

```powershell
git switch main
git pull
```

- `switch main` = 回到主干
- `pull` = 把别人昨天推的代码拉下来

**不 pull 就直接改，是新手冲突的第一大来源。**

---

## 2. 开一条自己的分支

```powershell
git switch -c mod/alu
```

分支名规则见 README 5.3 节。你写哪个模块就写哪个名字，例如 `mod/decoder`、`tb/regfile`、`fix/pc-plus8`。

> 分支 = 你自己的平行世界。在这里怎么改都不影响别人，改坏了直接删掉重来。

---

## 3. 改代码 → 提交

### 3.1 先看自己改了什么

```powershell
git status
```

红色的是改过但还没提交的文件。

### 3.2 只添加你自己的文件

```powershell
git add rtl/alu.v
git add tb/tb_alu.v
```

**绝对不要用 `git add .`**。那会把 Vivado 缓存、临时文件、别人的改动一起塞进去。

### 3.3 提交

```powershell
git commit -m "feat(alu): 实现加减与或四种运算"
```

提交信息格式见 README 5.4 节。一句话说清"改了什么模块、做了什么"。

用了 AI 帮忙的，再补一行：

```powershell
git commit -m "feat(alu): 实现加减与或" -m "AI-assisted: AI 生成初稿，人工修正减法分支"
```

### 3.4 推上去

```powershell
git push -u origin mod/alu
```

`-u` 只需要第一次带，以后直接 `git push` 就行。

---

## 4. 开 Pull Request（PR）

推送成功后，命令行会打印一个链接，形如：

```
https://github.com/lwqzmr/riscv-single-cycle-cpu/pull/new/mod/alu
```

点开它，或者在浏览器里进仓库首页，会看到黄色的 **Compare & pull request** 按钮。

填写要求（模板会自动出现）：

1. 标题：`feat(alu): 实现加减与或`
2. 描述：一句话说明改了什么
3. **贴仿真输出**：把 Vivado Tcl Console 里 `$display` 打印的内容复制进去（要文本，不要截图）
4. 勾选自检清单
5. 点 **Create pull request**

然后等集成 review。集成会看：端口对不对、tb 有没有跑绿、有没有 latch 警告。

---

## 5. 集成怎么合并

1. 打开 PR → **Files changed** 逐个看
2. 确认只改了他自己 owner 的文件
3. 本地拉下来跑一遍回归：

```powershell
git switch main
git pull
git switch -c integrate/alu
git merge mod/alu
# 在 Vivado 里跑 sim/ 的回归
```

4. 通过就回网页点 **Merge pull request** → **Delete branch**
5. 打 tag（每周一次）：

```powershell
git tag -a v0.2-w2 -m "第 2 周：addi/add/sw 跑通，mem[0]=8"
git push --tags
```

> 如果 PR 有冲突（页面显示 `This branch has conflicts`），让作者自己 `git pull` 解决，**不要用网页的 "Resolve conflicts" 瞎点**。

---

## 6. 冲突了怎么办

场景：你和别人改了同一个文件，`git pull` 后出现：

```
CONFLICT (content): Merge conflict in rtl/decoder.v
```

### 三步解决

**第一步**：看哪些文件冲突

```powershell
git status
```

`both modified: rtl/decoder.v` 就是冲突文件。

**第二步**：打开文件，找到这样的标记

```verilog
<<<<<<< HEAD
assign reg_we = is_addi | is_add | is_lw;
=======
assign reg_we = is_addi | is_add | is_lw | is_jal;
>>>>>>> mod/decoder
```

- `<<<<<<< HEAD` 到 `=======` 之间：**你本地的版本**
- `=======` 到 `>>>>>>>` 之间：**别人的版本**

把整段改成**最终想要的样子**，然后**把三行标记全部删掉**（`<<<<<<<`、`=======`、`>>>>>>>` 一个字都不能留）。

**第三步**：标记完成

```powershell
git add rtl/decoder.v
git commit
git push
```

### 实在搞不定

**不要瞎点、不要 `git reset --hard`、不要删文件夹重来。**
把冲突文件另存一份发群里，让集成帮你解。丢代码是新手最常见的翻车方式，而且很难恢复。

---

## 7. 撤销操作（后悔药）

| 我想…… | 命令 | 危险程度 |
| --- | --- | --- |
| 丢弃某个文件**未提交**的修改 | `git restore rtl/alu.v` | ⚠️ 改了就没了 |
| 取消暂存（add 错了） | `git restore --staged rtl/alu.v` | 安全，改动还在 |
| 撤销最近一次提交，改动保留 | `git reset --soft HEAD~1` | 安全 |
| 看最近 5 条提交 | `git log --oneline -5` | 只读 |
| 看某个文件谁改的 | `git log -p rtl/alu.v` | 只读 |
| 把仓库恢复到远端的样子（**会丢本地改动**） | `git reset --hard origin/main` | ☠️ 极度危险，先问集成 |

**永远不要用**：`git push -f`。这会把别人已经合并的代码冲掉。

---

## 8. 一周的标准节奏

| 时间 | 动作 |
| --- | --- |
| 周一到周二 | 各自在自己分支上写模块、写 tb、跑单元仿真 |
| 周三前 | 把分支推到远端，开 PR，描述里贴仿真输出 |
| 周三晚（集成日） | 集成逐个 review、合并、跑回归、打 tag |
| 周四到周五 | 集成后的联调：谁的模块在整体里跑不通，谁的 owner 修 |
| 周末 | 补文档、写周报、准备下周分工 |

---

## 9. 报错翻译表

| 报错 | 意思 | 怎么办 |
| --- | --- | --- |
| `Updates were rejected because the remote contains work...` | 别人先推了，你本地落后 | `git pull` → 解冲突 → `git push` |
| `Please tell me who you are` | 没配用户名邮箱 | 见 0.2 节 |
| `fatal: not a git repository` | 你不在仓库目录里 | `cd` 到仓库根目录 |
| `error: pathspec 'xxx' did not match any file(s)` | 文件名打错，或路径不对 | `git status` 看真实文件名 |
| `CONFLICT (content): Merge conflict in ...` | 冲突 | 见第 6 节 |
| `Permission denied (publickey)` | 用了 SSH 地址但没配密钥 | 把地址改成 `https://github.com/...` |
| `error: failed to push some refs` | 通常是远端有新提交 | 先 `git pull` |
| `warning: LF will be replaced by CRLF` | 换行符提示，不是错误 | 忽略即可，`.gitattributes` 已处理 |
| `fatal: refusing to merge unrelated histories` | 两个仓库历史不相干 | 找集成处理，别自己加 `--allow-unrelated-histories` |

---

## 10. 三句话总结

1. **开工先 pull，收工先 push。**
2. **只 add 自己的文件，只改自己的模块。**
3. **看不懂的报错就停手，截图发群里。**
