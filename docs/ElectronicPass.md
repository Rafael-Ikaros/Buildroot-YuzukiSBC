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

1. 从串口确认系统完成启动，并核对板卡、屏幕及应用档位。用 `modetest -M sun4i-drm -c -p` 查看屏幕模式和 DRM 平面，查看 `dmesg` 中的 Cedrus 初始化结果。
2. 播放实际分辨率的 H.264 素材，观察循环、切换素材和操作界面时的出图与响应。记下素材帧率、连续播放的实际帧率和掉帧情况。
3. 如需区分硬解和画面合成的耗时，可从 `drm_app_neo` 的 CMake 构建目录显式构建 `vdec_selftest`，在实板运行同一素材，记录解码帧数、上屏帧数及平均解码时间。
