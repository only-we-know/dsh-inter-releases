# DSH inter（Intel Mac 版）

> **非官方声明**：本仓库与 DeepSeek 无关，未获其背书。DeepSeek 名称与标识属其权利人。
> 本仓库提供的是基于上游 DeepSeek Harness（MIT 许可，见 `LICENSE` 与 `THIRD-PARTY-NOTICES.txt`）
> 重打包的 inter 版本，面向 Intel 芯片 Mac 用户。

inter 版与标准版的区别：应用名是 `DeepSeek Harness inter (Intel).app`，数据目录是 `~/.dsh-inter`，
与标准版互不干扰，可以并存（同一台 Mac 登第二个号）。
**请只使用本仓库的 inter 包和 inter 更新源，不要混用标准版的安装包或更新源**，否则应用名和数据目录会被替换回标准版。

不懂命令行也没关系：把本仓库链接发给你的 Agent，让它照下面「给 Agent 的安装步骤」装即可。

## 首次安装（给人看的）

### 1. 先确认你的 Mac 适合哪个包

点屏幕左上角苹果菜单 →「关于本机」，看 macOS 版本（本仓库只支持 Intel 芯片 Mac）：

- macOS 12：下载 `DeepSeekHarness-inter-0.3.0-rc.4-x64-macos12.zip`
- macOS 13 及以上：下载 `DeepSeekHarness-inter-0.3.0-rc.4-x64-macos13.zip`

两个包都在本仓库的 [Releases](https://github.com/keji501618950-a11y/dsh-inter-releases/releases) 页面里，
下最新一版（Latest）对应的那个就行。只下与你系统对应的一个，不用两个都下。

### 2. 安装

1. 双击下载好的 zip 解压，得到 `DeepSeek Harness inter (Intel).app`；
2. 把 App 放进你自己的「应用程序」文件夹 `~/Applications`（推荐，自动更新替换时不需要管理员权限；
   放系统 `/Applications` 也可以，但自动更新可能因写权限不足而跳过）；
3. 第一次打开时如果系统提示无法验证开发者：不要直接删。右键（或按住 Control 点）App →「打开」，
   在弹窗里再点「打开」；如果还被拦，去「系统设置 → 隐私与安全性」，在页面下方找到被拦的提示，点「仍要打开」。

### 3. 开启自动更新（重要，只做一次）

装好 App 只是第一步。以后出新版能不能自动更新，取决于这一步有没有做：

1. 把本仓库下载下来（仓库主页 Code → Download ZIP），解压；
2. 在解压出的文件夹里打开终端，按你的系统选 variant，运行：

```bash
# macOS 13 及以上（macOS 12 把 VARIANT 改成 inter-x64-macos12）
export FEED='https://github.com/keji501618950-a11y/dsh-inter-releases/releases/latest/download'
export VARIANT='inter-x64-macos13'
export TARGET="$HOME/Applications/DeepSeek Harness inter (Intel).app"

bash scripts/install-launchagent.sh --feed "$FEED" --variant "$VARIANT" --target "$TARGET"
```

注意：`--feed`、`--variant`、`--target` 三个参数必须照上面写全——脚本的默认值是标准版的，
漏写会把更新指向标准版。

它会装一个每 6 小时自动检查一次的后台任务：有新版就自动下载，
先校验 SHA256、对不上就停手不替换，校验通过才更新。你的数据在 `~/.dsh-inter`，更新不动数据。
卸载自动更新：`bash scripts/install-launchagent.sh --uninstall`。
不想自己敲命令的，把这一步交给你的 Agent（见下）。

### 4. 确认装好了

- App 能正常打开，名字是 `DeepSeek Harness inter (Intel)`；
- 运行 `bash scripts/dsh-intel-updater.sh status` 能看到更新源、variant 和当前版本；
- 登录打不开时可以跑 `bash scripts/login-selfcheck.sh`（无参数）自检登录网络是否正常。

之后不用再管：我们发新版，你这边会自动跟上。

## 给 Agent 的安装步骤

用户把本仓库链接交给你时，按下面顺序执行，每步做完验证再下一步：

1. **判断系统**：`sw_vers -productVersion` 看 macOS 版本，`uname -m` 确认是 Intel（x86_64）。
   macOS 12 用 variant `inter-x64-macos12`，macOS 13 及以上用 `inter-x64-macos13`。
   不是 Intel Mac 就停下告诉用户，不要硬装。
2. **下载**：从最新 Release 下载对应 zip，以及同版的 manifest
   （`latest-inter-x64-macos12.json` / `latest-inter-x64-macos13.json`，与系统对应的那个）。
   更新源基址：`https://github.com/keji501618950-a11y/dsh-inter-releases/releases/latest/download`
3. **验哈希**：用 manifest 里的 `sha256` 校验 zip（`shasum -a 256 <zip>`），
   并核对 manifest 的 `appVersion` 与 `file`。对不上就停下报告，**不要安装**。
4. **安装 App**：解压后把 `DeepSeek Harness inter (Intel).app` 放进 `~/Applications`
   （用户另有指定位置时按用户指定，并把该路径用作下面的 `--target`）。
   已存在同名旧版时先确认用户同意再替换；不要动 `~/.dsh-inter` 里的数据，不要动标准版 App 和 `~/.dsh`。
5. **装自动更新**：先读一遍 `scripts/dsh-intel-updater.sh` 与 `scripts/install-launchagent.sh` 再运行，
   确认脚本下载后验 SHA256、不匹配即退出。然后运行（variant 按第 1 步替换）：

   ```bash
   bash scripts/install-launchagent.sh \
     --feed 'https://github.com/keji501618950-a11y/dsh-inter-releases/releases/latest/download' \
     --variant 'inter-x64-macos13' \
     --target "$HOME/Applications/DeepSeek Harness inter (Intel).app"
   ```

   三个参数必须写全：脚本默认值指向标准版（variant `macos12`、target 标准版 App），漏写会串版。
   装好后是每 6 小时检查一次的 LaunchAgent（`com.deepseek.dsh.intel-updater`）。
6. **自检**：运行 `bash scripts/dsh-intel-updater.sh status` 确认更新源、variant、当前版本正确；
   `launchctl print gui/$(id -u)/com.deepseek.dsh.intel-updater` 确认后台任务在。
   `scripts/login-selfcheck.sh`（无参数）只自检登录网络，登录异常时再跑。
   把结果（装的版本、选的包、哈希校验通过、自检结果）报告给用户。

红线：只用 inter 包和 inter 更新源，不混用标准版 feed；哈希不对不安装、不替换；
不删除用户数据目录；遇到需要用户亲自授权的系统弹窗，停下请用户点，不要绕过。

## 常见问题

**更新是自动的吗？需要我手动下载新版吗？**
首次安装时把自动更新装好（上面第 3 步），之后每 6 小时自动检查，有新版自动下载、验哈希、替换，
不用手动下载。没装自动更新的，也可以手动运行
`bash scripts/dsh-intel-updater.sh apply --feed <更新源> --variant <你的variant> --target <App路径>` 更新一次
（只检查不安装用 `check`，看配置与版本用 `status`）。

**更新会不会丢我的数据？**
不会。数据在 `~/.dsh-inter`，更新只换 App 本身。哈希校验不过时更新会直接停下，旧版原样保留。

**我已经有标准版了，装 inter 会冲突吗？**
不冲突。inter 应用名和数据目录（`~/.dsh-inter`）都与标准版分开，可以并存。
注意不要用标准版的更新源更新 inter 版。

**下错包了怎么办？**
macOS 12 的机器下成 macos13 包（或反过来），删掉重下对应系统的包即可，数据目录不用动。

## 许可

上游 DeepSeek Harness 采用 MIT 许可，本仓库保留其版权与许可声明，见 `LICENSE`；
第三方依赖许可汇总见 `THIRD-PARTY-NOTICES.txt`。
