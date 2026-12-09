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

构建完成后，从 `$HOME/epass-build/images/` 取出 `sd_image.img`，用整盘烧录工具写入目标 SD 卡。烧录后打开 `BOOT` 分区的 `env.txt`，在首次上电前按实板填写 `device_rev` 和 `screen`。镜像采用上游的 `device_rev=0.6`、`screen=hsd` 默认值，设备树和屏幕选项以 [FIT 配置](../buildroot/board/rhodesisland/epass/scripts/dtbs.its) 为准。

SPI NAND 部署使用 `u-boot-sunxi-with-nand-spl.bin`、`boot.itb` 和 `rootfs_ubi.img`。先核对 PCB 版本、屏幕和现有分区，再按原版板卡的 FEL/DFU 流程烧录。[原版烧录说明](https://github.com/rhodesepass/buildroot/tree/5d26cf53d67d983be2b08f456c6535151f00b038#%E7%9B%B4%E6%8E%A5%E7%83%A7%E5%BD%95%E7%B3%BB%E7%BB%9F)

## 实机验证

从串口确认系统启动、板卡和应用档位。用 `modetest -M sun4i-drm -c -p` 核对屏幕模式和刷新率，用 `dmesg` 检查 Cedrus 初始化。按这块屏的分辨率选一段帧率已知的 H.264 素材。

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
