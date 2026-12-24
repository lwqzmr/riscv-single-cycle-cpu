/* 最小裸机链接脚本（适配 v2.1 哈佛架构：imem 1KB + dmem 1KB） */
ENTRY(_start)

MEMORY {
    IMEM (rx)  : ORIGIN = 0x00000000, LENGTH = 1K
    DMEM (rwx) : ORIGIN = 0x00000000, LENGTH = 1K
}

SECTIONS {
    .text : {
        *(.text.init)
        *(.text*)
    } > IMEM

    .data : {
        *(.rodata*)
        *(.data*)
    } > DMEM

    .bss : {
        *(.bss*)
        *(COMMON)
    } > DMEM
}
