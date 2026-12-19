# NVIDIA 470xx / nouveau 固件 —— Arch Linux 云端构建

所有产物都在 **GitHub Actions** 的 Arch Linux 容器里构建，本机不参与编译。

仓库：<https://github.com/lopinnn56/nvidia-470xx-build>

## 为什么要两份东西

本机显卡是 **GeForce G210（G96C，PCI `10de:065f`）**。这是 Tesla 架构的老卡：

- **470.256.02 官方支持列表里没有 `065F`**（`html/supportedchips.html` 里只有 GT218 版本的 `0A23/0A60/0A65`）。装上 470xx 后内核报 `NVRM: No NVIDIA GPU found.`，`/dev/dri/card0` 退化成 simple-framebuffer，niri 起不来。
- 能驱动这块卡的闭源驱动止于 **340.108**，而 340.xx 在 Linux 7.x 上已经编译不过。
- 所以真正在用的方案是 **nouveau + 固件包**。本仓库同时构建这两条线。

## 工作流

| 工作流 | 产物 | 说明 |
|---|---|---|
| `Build nvidia-470xx packages` | `nvidia-470xx-utils` / `opencl-nvidia-470xx` / `nvidia-470xx-dkms` / `nvidia-470xx-prebuilt` | 470xx 全套补丁（Linux 6.10–7.3、GCC 15、conftest、DRM modeset），CI 里预编译 `linux` 和 `linux-zen` 两套内核模块 |
| `Build nouveau-fw (G96 firmware)` | `nouveau-fw-340.108-1-any.pkg.tar.zst` | 从 340.108 / 325.15 官方驱动提取的 nouveau 固件，含 G96 需要的 `nv96_*` 微码 |

## 470xx 产物

- `nvidia-470xx-utils-470.256.02-8.03-x86_64.pkg.tar.zst`
- `opencl-nvidia-470xx-470.256.02-8.03-x86_64.pkg.tar.zst`
- `nvidia-470xx-dkms-470.256.02-8.03-x86_64.pkg.tar.zst`
- `nvidia-470xx-prebuilt-470.256.02-1.<日期>-x86_64.pkg.tar.zst`：CI 里针对当前 Arch 仓库 `linux` 与 `linux-zen` 头文件预编译的模块，安装即用，无需本机 DKMS 编译。构建时逐块 `modinfo -F vermagic` 校验。

## 安装

### 当前机器（G210 / nouveau）

```bash
# 从 nouveau-fw 那次运行的 Artifacts 下载
sudo pacman -U nouveau-fw-340.108-1-any.pkg.tar.zst
sudo mkinitcpio -P
```

已有的 `/etc/mkinitcpio.conf` 里 `MODULES=(nouveau)`，不用再动。`mkinitcpio -P` 只是把这个 early-KMS 配置重新生成一遍，让两个内核的 initramfs 都带上 nouveau 模块；**G96 的固件不需要进 initramfs**，它是驱动初始化后从 `/usr/lib/firmware/nouveau/` 按需加载的。重启后在 SDDM 选 Niri。

### 别的机器（470xx 支持的 Fermi 及更新卡）

```bash
sudo pacman -U \
  nvidia-470xx-utils-*.pkg.tar.zst \
  opencl-nvidia-470xx-*.pkg.tar.zst \
  nvidia-470xx-prebuilt-*.pkg.tar.zst
sudo mkinitcpio -P
```

想在本机编译模块就改装 `nvidia-470xx-dkms`，与 prebuilt 冲突。

## 手动触发

```bash
gh workflow run build.yml
gh workflow run nouveau-fw.yml
```

打 `v*` tag 时两个工作流都会把包直接发到 GitHub Release。
