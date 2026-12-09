#!/bin/bash

UBOOT_OFFSET=32 # U-Boot begins at 32 KiB in the combined SD image.
PAGESIZE=2048

set -eu

OUTPUT="${BINARIES_DIR}/u-boot-sunxi-with-nand-spl.bin"
UBOOT="${BINARIES_DIR}/u-boot-sunxi-with-spl.bin"

TOOLCHECK=$(od --help | grep 'endia')
if [ "$TOOLCHECK" == "" ]; then
	echo "od cmd is too old not support endia"
	exit -1
fi
# SPL-Size is an uint32 at 16 bytes offset contained in the SPL header
#uboot header offset head in include/configs/sunxi-common.h CONFIG_SYS_SPI_U_BOOT_OFFS so spl max size is CONFIG_SYS_SPI_U_BOOT_OFFS
#f1c100s modify CONFIG_SYS_SPI_U_BOOT_OFFS to 0xd000(52K)
SPLSIZE=$(od -An -t u4 -j16 -N4 "$UBOOT" | xargs)
printf "SPLSIZE:%d(0x%x)\n" $SPLSIZE $SPLSIZE
# Read the uImage payload size from the header in the combined input image.
UBOOTSIZE=$(od --endian=big -An -t u4 -j"$((UBOOT_OFFSET * 1024 + 12))" -N4 "$UBOOT" | xargs)
printf "UBOOTSIZE:%d(0x%x)\n" $UBOOTSIZE $UBOOTSIZE
ALIGNCHECK=$(($PAGESIZE%1024))
if [ "$ALIGNCHECK" -ne "0" ]; then
	echo "Page-size is not 1k alignable and thus not supported by EGON"
	exit -1
fi

KPAGESIZE=$(($PAGESIZE/1024))
SPLBLOCKS=25

echo "Generating boot0 for boot part of max size 0x8000 SPLBLOCKS:$SPLBLOCKS"
dd if="/dev/zero" of="$OUTPUT" bs=1024 count=$((52 - $SPLBLOCKS))

for splcopy in `seq 0 $SPLBLOCKS`;
do
	to=$(($splcopy*$KPAGESIZE))
	echo "Copying block $splcopy to $to" 
	dd if="$UBOOT" of="$OUTPUT" bs=1024 count=1 seek=$to skip=$splcopy conv=notrunc
done

echo "Appending u-boot"
dd if="$UBOOT" of="$OUTPUT" bs=1024 seek=52 skip=$UBOOT_OFFSET conv=notrunc
sync
echo "done"
