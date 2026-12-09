# 原版方舟电子通行证 Buildroot 固件

`rhodesisland_epass_defconfig` 使用原版板卡的 U-Boot 2020.07 和 Linux 5.4.99 补丁，构建 `drm_app_neo` 的 360×640 和 720×1280 两个程序。启动时根据设备树选择对应程序。视频由 Cedrus 解码，视频层、C8 叠加层和 RGB565 界面交给 DRM 合成。[板级参考](https://github.com/rhodesepass/buildroot/tree/5d26cf53d67d983be2b08f456c6535151f00b038) · [应用源码](https://github.com/rhodesepass/drm_app_neo/tree/64d3bf9ff750a62ce48c5fdcbe5f4bf2ce51b807)

## 构建

在 Linux 或 WSL2 的 Linux 文件系统里用普通用户运行。源码保留 Git 记录的可执行权限、符号链接和 LF 换行。

```bash
make -C buildroot O="$HOME/epass-build" rhodesisland_epass_defconfig
make -C buildroot O="$HOME/epass-build"
```

首次构建会下载 ARMv5 EABI musl 工具链及各包源码。默认下载缓存位于 `buildroot/dl`。如果源码目录由其他用户管理，可在两条命令中同时指定可写的 `BR2_DL_DIR="$HOME/epass-dl"`。

## 部署

### 板载 SPI NAND

原版 ePass 的正式安装走板载 SPI NAND。固件可按完整 ID 识别 W25N02KV 和 W25N02KW，也保留上游 W25M02GV 支持。烧录前先核对芯片、PCB 版本 `device_rev` 和屏幕 `screen`。[设备树配置](../buildroot/board/rhodesisland/epass/scripts/dtbs.its)

| 构建产物 | 用途 |
| --- | --- |
| `u-boot.bin` | 进入 FEL 后用 XFEL 加载到 RAM，启动 NAND DFU |
| `u-boot-sunxi-with-nand-spl.bin` | 通过 DFU 的 `uboot` 目标写入引导分区 |
| `boot.itb` | 通过 DFU 的 `boot` 目标写入内核和设备树 |
| `rootfs_ubi.img` | 通过 DFU 的 `rootfs` 目标写入系统和 `drm_app_neo` |

按原版 `flash_nand()` 配置实际板卡和屏幕，`flags=0` 保留用户数据分区。引导、启动环境和系统分区会重新写入。三个 DFU 目标写入完成后单独执行 `dfu-util -d 1f3a:1010 -a rootfs -e`，再从板载闪存启动验证。[原版 NAND 烧录流程](https://github.com/rhodesepass/buildroot/blob/5d26cf53d67d983be2b08f456c6535151f00b038/flash.py#L30-L71)

系统会挂载已有的 NAND 数据卷。在数据卷无法挂载时，系统使用 RAM 中的临时 overlay 继续启动，旧分区可留待恢复。串口会记录 `NAND data unavailable, using a temporary overlay`，这时本次运行的设置在重启后丢失。

### SD 卡测试

另有 `sd_image.img` 用于临时启动和排查。在需要走 SD 测试时，从 `$HOME/epass-build/images/` 取出整盘镜像并写入目标卡，再在 `BOOT/env.txt` 中填写实际的 `device_rev` 和 `screen`。镜像默认 `device_rev=0.6`、`screen=hsd`。

## 实机验证

正式验收使用板载 NAND 启动，在 `/proc/cmdline` 中核对 `root=ubi0:rootfs`。从串口确认系统启动、板卡和应用档位，用 `modetest -M sun4i-drm -c -p` 核对屏幕模式和刷新率，用 `dmesg` 检查 Cedrus 初始化。按这块屏的分辨率选一段帧率已知的 H.264 素材。

固件的 `S01app` 会丢弃标准输出和标准错误。板卡完成首次启动后，可以用临时副本恢复日志，继续通过同一启动脚本运行正常应用。

```sh
sed 's|"\$APP" > /dev/null 2>&1|"$APP" >> /tmp/epass-playback.log 2>\&1|' \
    /etc/init.d/S01app > /tmp/epass-playback-init
grep -F '>> /tmp/epass-playback.log 2>&1' /tmp/epass-playback-init
```

看到一条匹配后，通过当前串口会话启用临时脚本。

```sh
: > /tmp/epass-playback.log
/etc/init.d/S01app stop
/bin/sh /tmp/epass-playback-init start
```

通过正常界面播放素材，至少采集三个连续播放窗口。应用每成功提交 400 次带视频图层的 DRM 更新就会记录一行 `vstat`。

```sh
grep -E 'vstat:|drmModeAtomicCommit failed|vdec:|decode.*(error|fail)' /tmp/epass-playback.log
```

- `avg` 和 `max` 是视频提交间隔，单位为微秒。`1,000,000 / avg` 可估算呈现帧率。从第二个窗口起，可用 `400,000,000 / (399 × avg)` 校正窗口分母。
- `N frames(skip K)` 中的 `K / N` 给出队列合并跳过的比例。另行检查 DRM 提交错误、解码错误和可见停顿，并操作界面验证响应。换片或暂停的窗口单独记录。

采集结束后恢复原启动方式。

```sh
/bin/sh /tmp/epass-playback-init stop
/etc/init.d/S01app start
```

需要单独测 Cedrus 解码和 DRM 视频平面时，可在应用的 CMake 构建目录运行 `cmake --build . --target vdec_selftest`。在板上停止主程序后运行 `vdec_selftest <同一素材>`，工具会输出解码帧数、上屏帧数和平均解码时间。完整播放的流畅度以正常应用的 `vstat` 和实机观察为准。
