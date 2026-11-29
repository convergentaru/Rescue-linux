# Sysvera Rescue — build, USB installation and QEMU test runbook

## 1. Download the build

Open the [Sysvera build and QEMU workflow](https://github.com/convergentaru/Rescue-linux/actions/workflows/sysvera-build-test.yml) and select the latest run for branch `sysvera/full-extraction-20261129`.

Wait until the run is complete. Download the artifact named `sysvera-rescue-<commit-sha>` from the Artifacts section of that successful run. Extract the downloaded ZIP archive into a new folder.

The archive should contain:
- `sysvera-rescue.iso`
- `sysvera-rescue.iso.sha256`
- build and QEMU logs

Do not write an ISO from a failed or incomplete workflow run to a USB drive.

## 2. Verify the ISO

Open a terminal in the folder where you extracted the artifact. For example, if it is in Downloads:

    cd ~/Загрузки
    find . -maxdepth 3 -name sysvera-rescue.iso -print

Change into the directory printed by `find`, then verify the checksum:

    sha256sum -c sysvera-rescue.iso.sha256

Expected result: `sysvera-rescue.iso: OK`. If the checksum file is not beside the ISO, move into the extracted artifact directory first. Do not flash the image if verification fails.

## 3. Identify the USB device — critical

Use a USB drive of at least 16 GB; 32 GB or larger is recommended if you want a persistence partition.

Before plugging in the USB drive, you can inspect the current disks:

    lsblk -o NAME,SIZE,MODEL,TRAN,TYPE,MOUNTPOINTS

Plug in the USB drive and run the same command again. Identify the newly appeared whole device by its size, model and `TRAN=usb`. Example device names are `/dev/sdb` or `/dev/sdc`.

Set the variable to the whole USB device, not a partition. Replace the example with the device you actually identified:

    USB=/dev/sdX
    lsblk -o NAME,SIZE,MODEL,TRAN,TYPE,MOUNTPOINTS "$USB"

Stop if the model or size does not match the USB drive. Never guess the device name. The next write operation erases the selected device.

## 4. Write the ISO to the USB drive

First unmount any mounted partitions belonging to that USB device:

    lsblk -lnpo NAME "$USB" | tail -n +2 | while read -r part; do sudo umount "$part" 2>/dev/null || true; done

Confirm one last time that `USB` points to the correct whole USB device:

    echo "WILL ERASE: $USB"
    lsblk -o NAME,SIZE,MODEL,TRAN,TYPE,MOUNTPOINTS "$USB"

Write the verified ISO. Run this from the directory containing `sysvera-rescue.iso`:

    sudo dd if=sysvera-rescue.iso of="$USB" bs=4M status=progress conv=fsync

Wait for the command to finish and return to the shell prompt. Then run:

    sync
    lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINTS "$USB"

Do not unplug the USB drive while writing or syncing.

## 5. Create the persistence partition

The ISO occupies the beginning of the USB drive. Use the remaining unallocated space for a separate ext4 partition.

1. Open GParted:

       sudo gparted

2. In the top-right device selector, choose the same USB device you wrote in step 4. Verify its model and capacity.
3. Find the unallocated space after the ISO image. Do not modify or format the ISO's existing partitions.
4. Create one new partition in that unallocated space:
   - File system: `ext4`
   - Label: `persistence`
   - Use the available unallocated space; leave the ISO partitions unchanged.
5. Apply the operation and close GParted.

If there is no unallocated space, stop: do not shrink, delete or reformat the ISO partitions to force persistence. Use a larger USB drive instead.

## 6. Add the live-persistence configuration

Find the new partition by its label:

    lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINTS

The new ext4 partition must have label `persistence`. Mount it (replace `/dev/sdX2` with the actual partition shown by `lsblk`):

    sudo mkdir -p /mnt/sysvera-persistence
    sudo mount /dev/sdX2 /mnt/sysvera-persistence
    printf '/ union\n' | sudo tee /mnt/sysvera-persistence/persistence.conf
    sync
    cat /mnt/sysvera-persistence/persistence.conf
    sudo umount /mnt/sysvera-persistence

The file must contain exactly:

    / union

Do not use the whole USB device (for example `/dev/sdX`) in the mount command; use the persistence partition (for example `/dev/sdX2`).

## 7. First boot

1. Safely eject the USB drive from the desktop.
2. Boot the target computer from the USB drive using its one-time boot menu.
3. Select `Sysvera Rescue — Persistent session` in the boot menu.
4. Confirm that XFCE starts and the desktop is usable.
5. Open a terminal and run:

       sysvera-persistence-check mark

6. Reboot, select the persistent entry again, and run:

       sysvera-persistence-check verify

The marker must survive the reboot. If it does not, persistence is not working; do not treat the USB as ready for customer use.

## 8. QEMU test run

Boot the ISO in a disposable virtual machine, attach a separate persistence disk, and exercise repair utilities only against disposable virtual disks.

### Create persistence disk

On a Linux host with e2fsprogs installed:

    ./tools/create-persistence-disk.sh 4G sysvera-persistence.img

The image is ext4, labelled persistence, and contains `/persistence.conf` with `/ union`.

### Create disposable test disk

    qemu-img create -f qcow2 sysvera-test-disk.qcow2 16G

### Boot QEMU

Use KVM if available; otherwise remove `-enable-kvm` and use TCG (slower):

    qemu-system-x86_64 -enable-kvm -m 4096 -smp 2 -cdrom sysvera-rescue.iso -boot d -drive file=sysvera-persistence.img,format=raw,if=virtio -drive file=sysvera-test-disk.qcow2,format=qcow2,if=virtio -nic user,model=virtio-net-pci

Never attach the host's real block devices to this VM.

## 9. Persistence and functional test matrix

Inside the VM:

1. Select `Sysvera Rescue — Persistent session`.
2. Run `sysvera-persistence-check mark`.
3. Reboot and select Persistent session again.
4. Run `sysvera-persistence-check verify`; the marker must still exist.
5. Boot Clean session and confirm it does not use the persistent overlay.
6. Boot Forensic read-only mode and verify no target disk is mounted read-write.

Check:
- XFCE desktop and terminal.
- NetworkManager obtains network connectivity.
- `lsblk`, `smartctl`, `gparted`, `testdisk`, `photorec`, `ddrescue`.
- QEMU disposable disk is detected and can be partitioned/formatted.
- SSH is disabled by default.
- Persistence marker survives reboot only in Persistent session.
- Forensic mode does not mount target filesystems read-write.

A test is passed only after actual guest behavior has been observed and recorded.
