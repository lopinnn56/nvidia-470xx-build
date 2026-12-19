#!/bin/bash
# 回退到 nouveau（开源驱动）
#
# 注意顺序：先改配置再卸包。反过来的话，卸载包时 pacman 会触发
# mkinitcpio 重建 initramfs，而此时 /etc/mkinitcpio.conf 里仍写着
# MODULES=(nvidia ...)，会报 "ERROR: module not found: 'nvidia'"，
# 生成不完整的 initramfs。
#
# 本机 GPU：GeForce G210 (G96, PCI 10de:065f)
# 该卡最高只支持 NVIDIA 340.xx Legacy 闭源驱动，470xx 驱动会直接
# 忽略这块卡（内核日志 "NVRM: No NVIDIA GPU found."），导致
# /dev/dri/card0 退化成 simple-framebuffer，niri 无法初始化 renderer
# 而崩溃，只能回落到 Xorg + Hyprland。所以闭源方案在这台机器上不成立，
# 必须使用 nouveau。
set -euo pipefail

echo "==> [1/5] 备份当前配置"
BACKUP_DIR="$HOME/driver-rollback-backup-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP_DIR"
cp -a /etc/mkinitcpio.conf "$BACKUP_DIR/" 2>/dev/null || true
cp -a /etc/default/grub "$BACKUP_DIR/" 2>/dev/null || true
cp -a /etc/modprobe.d "$BACKUP_DIR/" 2>/dev/null || true
echo "    备份到 $BACKUP_DIR"

echo "==> [2/5] 清除 mkinitcpio 中的 nvidia 模块硬编码"
sudo sed -i 's/^MODULES=.*/MODULES=()/' /etc/mkinitcpio.conf

echo "==> [3/5] 删除 nouveau 黑名单与 nvidia modprobe/udev 配置"
sudo rm -f /etc/modprobe.d/blacklist-nouveau.conf
sudo rm -f /etc/lib/modprobe.d/nvidia-470xx-utils.conf
sudo rm -f /usr/lib/modprobe.d/nvidia-470xx-utils.conf

echo "==> [4/5] 清除 GRUB 内核参数中的 nvidia 选项"
sudo sed -i 's/ *nvidia-drm\.modeset=1 nvidia_drm\.fbdev=1//' /etc/default/grub
sudo sed -i 's/ *nvidia-drm\.modeset=1//' /etc/default/grub
sudo sed -i 's/ *nvidia_drm\.fbdev=1//' /etc/default/grub

echo "==> [5/5] 卸载 nvidia 闭源驱动包并重建引导"
sudo pacman -Rns --noconfirm nvidia-470xx-dkms nvidia-470xx-utils opencl-nvidia-470xx || true
sudo mkinitcpio -P
sudo grub-mkconfig -o /boot/grub/grub.cfg

echo
echo "==> 校验"
grep '^MODULES=' /etc/mkinitcpio.conf
grep 'GRUB_CMDLINE_LINUX_DEFAULT' /etc/default/grub
ls /etc/modprobe.d/ 2>/dev/null || echo "/etc/modprobe.d 已为空"
if sudo grep -q nvidia /boot/grub/grub.cfg 2>/dev/null; then
    echo "警告: grub.cfg 仍有 nvidia 残留，请检查"
else
    echo "grub.cfg 无 nvidia 残留"
fi

echo
echo "回退完成，重启后生效。重启后在 SDDM 登录界面选择 Niri 会话。"
