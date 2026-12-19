# nvidia-470xx Arch Linux 构建

NVIDIA 470.256.02 旧版闭源驱动（Arch Linux 打包 + 新内核补丁），全部在 GitHub Actions 的 Arch Linux 容器中构建，本机不参与编译。

## 内容

- `PKGBUILD`：`nvidia-470xx-utils` / `opencl-nvidia-470xx` / `nvidia-470xx-dkms` 三个包
- 补丁：Linux 6.10 → 7.3、GCC 15、conftest 修复、默认开启 DRM modeset、禁用 objtool override
- `ci/build-arch.sh`：容器内构建脚本（打包 + 预编译内核模块）
- `.github/workflows/build.yml`：推送/手动触发，产物上传 Artifacts（打 tag 时同时发布 Release）

## 构建产物

每次构建产出：

- `nvidia-470xx-utils-470.256.02-8.03-x86_64.pkg.tar.zst`
- `opencl-nvidia-470xx-470.256.02-8.03-x86_64.pkg.tar.zst`
- `nvidia-470xx-dkms-470.256.02-8.03-x86_64.pkg.tar.zst`
- `nvidia-470xx-prebuilt-470.256.02-1-x86_64.pkg.tar.zst`：CI 里针对当前 Arch 仓库的 `linux` 与 `linux-zen` 头文件预编译好的内核模块，安装即用，无需 DKMS 在本机编译

## 安装

从 Actions 运行页下载 artifact 后：

```bash
sudo pacman -U nvidia-470xx-utils-*.pkg.tar.zst opencl-nvidia-470xx-*.pkg.tar.zst nvidia-470xx-prebuilt-*.pkg.tar.zst
sudo mkinitcpio -P
```

（若想在本机编译模块，则改装 `nvidia-470xx-dkms` 包，二者冲突。）

## 手动触发构建

```bash
gh workflow run build.yml
```
