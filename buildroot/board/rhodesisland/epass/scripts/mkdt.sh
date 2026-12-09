#!/bin/sh
set -eu

source_dir=board/rhodesisland/epass/devicetree/linux
output_dir="${BINARIES_DIR:?}/dt"
kernel_dir="${BUILD_DIR:?}/linux-5.4.99"
dtc="${HOST_DIR:?}/bin/dtc"
temporary_dir=$(mktemp -d "${BINARIES_DIR}/.epass-dts.XXXXXX")
trap 'rm -f "$temporary_dir/source.dts"; rmdir "$temporary_dir"' EXIT

compile_device_trees()
{
    kind=$1
    extension=$2
    mkdir -p "$output_dir/$kind"
    for dts in "$source_dir/$kind/"*.dts; do
        name=$(basename "$dts" .dts)
        echo "Building ePass $kind device tree: $name"
        cpp -nostdinc -I "$kernel_dir/include" -I "$kernel_dir/arch/arm/boot/dts" \
            -P -undef -x assembler-with-cpp "$dts" > "$temporary_dir/source.dts"
        "$dtc" -@ -I dts -O dtb -o "$output_dir/$kind/$name.$extension" \
            "$temporary_dir/source.dts"
    done
}

compile_device_trees base dtb
compile_device_trees interface dtbo
compile_device_trees ext dtbo
compile_device_trees screen dtbo
