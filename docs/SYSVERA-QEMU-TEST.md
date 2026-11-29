# Sysvera Rescue — QEMU test runbook

## Goal
Boot the ISO in a disposable virtual machine, attach a separate persistence disk,
and exercise repair utilities only against disposable virtual disks.

## Build artifact
The sysvera-build-test GitHub Actions workflow builds sysvera-rescue.iso.
Download the ISO artifact from the workflow run.

## Create persistence disk
On a Linux host with e2fsprogs installed:

    ./tools/create-persistence-disk.sh 4G sysvera-persistence.img

The image is ext4, labelled persistence, and contains /persistence.conf with
/ union. The default GRUB entry enables live-boot persistence.

## QEMU boot
Use KVM if available; otherwise QEMU will use TCG (slower):

    qemu-system-x86_64 -enable-kvm -m 4096 -smp 2       -cdrom sysvera-rescue.iso -boot d       -drive file=sysvera-persistence.img,format=raw,if=virtio       -drive file=sysvera-test-disk.qcow2,format=qcow2,if=virtio       -nic user,model=virtio-net-pci

Create a disposable test disk before boot:

    qemu-img create -f qcow2 sysvera-test-disk.qcow2 16G

Never attach the host's real block devices to this VM.

## Persistence test
Inside the VM:

1. Select Sysvera Rescue — Persistent session.
2. Open a terminal and run sysvera-persistence-check mark.
3. Reboot the VM.
4. Select Persistent session again.
5. Run sysvera-persistence-check verify; the marker must still exist.
6. Boot Clean session and confirm the test marker is not assumed to persist there.
7. Boot Forensic read-only mode and verify no target disk is mounted read-write.

## Functional test matrix
- XFCE desktop and terminal.
- NetworkManager obtains network connectivity.
- lsblk, smartctl, gparted, testdisk, photorec, ddrescue.
- QEMU disposable disk is detected and can be partitioned/formatted.
- SSH is disabled by default.
- Persistence marker survives reboot only in Persistent session.
- Forensic mode does not mount target filesystems read-write.

A test is passed only after the actual guest behavior has been observed and recorded.
