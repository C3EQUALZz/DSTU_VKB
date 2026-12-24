// Консольная программа macOS arm64. Сборка и примеры приведены в README.
.text
.p2align 2
.globl _main
_main:
    stp     x29, x30, [sp, #-96]!
    mov     x29, sp
    stp     x19, x20, [sp, #16]
    stp     x21, x22, [sp, #32]
    stp     x23, x24, [sp, #48]
    stp     x25, x26, [sp, #64]
    stp     x27, x28, [sp, #80]
    sub     sp, sp, #64        // аргументы printf в Darwin передаются через стек
    mov     w27, w0            // argc
    mov     x28, x1            // argv
    mov     x19, #0            // буфер кадра
    mov     x21, #1            // первая запись таблицы
    mov     x22, #30           // последняя запись
    cmp     w27, #4
    b.hi    Lusage
    cmp     w27, #1
    b.eq    Lrandom
    ldr     x0, [x28, #8]
    adrp    x1, Lall@PAGE
    add     x1, x1, Lall@PAGEOFF
    bl      _strcmp
    cbz     w0, Linput
    ldr     x0, [x28, #8]
    adrp    x1, Lalt@PAGE
    add     x1, x1, Lalt@PAGEOFF
    bl      _strcmp
    mov     x21, #31
    cbz     w0, Lsingle
    ldr     x0, [x28, #8]
    bl      Ldecimal
    cbz     x0, Lusage
    cmp     x0, #30
    b.hi    Lusage
    mov     x21, x0
Lsingle:
    mov     x22, x21
Linput:
    cmp     w27, #3
    b.lo    Lrandom
    ldr     x0, [x28, #16]
    bl      _strlen
    cbz     x0, Lusage
    mov     x20, x0            // фактическое K
    cmp     w27, #4
    b.ne    Lcopy
    ldr     x0, [x28, #24]
    bl      Ldecimal
    cmp     x0, x20
    b.ne    Lusage
Lcopy:
    add     x0, x20, #65
    bl      _malloc
    cbz     x0, Lfailure
    mov     x19, x0
    ldr     x1, [x28, #16]
    mov     x2, #0
Lcheck:
    ldrb    w3, [x1, x2]
    sub     w4, w3, #'0'
    cmp     w4, #1
    b.hi    Lusage
    strb    w3, [x19, x2]
    add     x2, x2, #1
    cmp     x2, x20
    b.lo    Lcheck
    b       Lstart

Lrandom:
    mov     x20, #1000
    add     x0, x20, #65
    bl      _malloc
    cbz     x0, Lfailure
    mov     x19, x0
    mov     x1, x20
    bl      _arc4random_buf
    mov     x2, #0
Lgenerate:
    ldrb    w3, [x19, x2]
    and     w3, w3, #1
    add     w3, w3, #'0'
    strb    w3, [x19, x2]
    add     x2, x2, #1
    cmp     x2, x20
    b.lo    Lgenerate

Lstart:
    strb    wzr, [x19, x20]
    mov     x0, x19
    bl      _puts
    adrp    x0, Lheader@PAGE
    add     x0, x0, Lheader@PAGEOFF
    bl      _puts
Lvariant:
    adrp    x9, Ltable@PAGE
    add     x9, x9, Ltable@PAGEOFF
    sub     x10, x21, #1
    add     x9, x9, x10, lsl #4
    ldp     x23, x24, [x9]     // W и маска полинома
    add     x25, x20, x23      // длина кадра

    // Записать W нулей, разделить, затем заменить нули на CRC.
    add     x0, x19, x20
    mov     x1, x23
    mov     x2, #0
    bl      _append_crc
    bl      Lframe_remainder
    mov     x2, x0
    add     x0, x19, x20
    mov     x1, x23
    bl      _append_crc
    bl      Lframe_remainder
    mov     x26, x0
    ldrb    w27, [x19]
    eor     w9, w27, #1
    strb    w9, [x19]
    bl      Lframe_remainder
    strb    w27, [x19]         // вернуть исходный бит
    cbnz    x26, Lfailure
    cbz     x0, Lfailure

    cmp     x21, #31
    mov     x9, #27
    csel    x9, x9, x21, eq
    add     x10, x19, x20
    stp     x9, x20, [sp]
    stp     x23, x25, [sp, #16]
    stp     x10, x26, [sp, #32]
    str     x0, [sp, #48]
    adrp    x0, Lformat@PAGE
    add     x0, x0, Lformat@PAGEOFF
    bl      _printf
    add     x21, x21, #1
    cmp     x21, x22
    b.ls    Lvariant
    adrp    x0, Lok@PAGE
    add     x0, x0, Lok@PAGEOFF
    mov     w20, #0
    b       Lfinish
Lusage:
    adrp    x0, Lhelp@PAGE
    add     x0, x0, Lhelp@PAGEOFF
    mov     w20, #2
    b       Lfinish
Lfailure:
    adrp    x0, Lerror@PAGE
    add     x0, x0, Lerror@PAGEOFF
    mov     w20, #1
Lfinish:
    adrp    x1, ___stderrp@GOTPAGE
    ldr     x1, [x1, ___stderrp@GOTPAGEOFF]
    ldr     x1, [x1]
    bl      _fputs
    mov     x0, x19
    bl      _free
    mov     w0, w20
    mov     sp, x29
    ldp     x19, x20, [sp, #16]
    ldp     x21, x22, [sp, #32]
    ldp     x23, x24, [sp, #48]
    ldp     x25, x26, [sp, #64]
    ldp     x27, x28, [sp, #80]
    ldp     x29, x30, [sp], #96
    ret

Lframe_remainder:
    mov     x0, x19
    mov     x1, x25
    mov     x2, x23
    mov     x3, x24
    b       _crc_remainder

// Разобрать положительное десятичное число. Ноль обозначает ошибку.
Ldecimal:
    mov     x1, #0
    mov     x2, #10
Ldigit:
    ldrb    w3, [x0], #1
    cbz     w3, Lparsed
    sub     w3, w3, #'0'
    cmp     w3, #9
    b.hi    Linvalid
    madd    x1, x1, x2, x3
    lsr     x4, x1, #32
    cbnz    x4, Linvalid
    b       Ldigit
Linvalid:
    mov     x1, #0
Lparsed:
    mov     x0, x1
    ret

.section __TEXT,__cstring,cstring_literals
Lall:    .asciz "all"
Lalt:    .asciz "27-30"
Lheader: .asciz "number\tk\tw\tframe_len\tcrc\tsyndrome\tdamaged"
Lformat: .asciz "%lu\t%lu\t%lu\t%lu\t%s\t%lu\t0x%lX\n"
Lok:     .asciz "INFO: CRC appended, frame verified, first-bit error detected.\n"
Lhelp:   .asciz "Usage: crc-asm [all|1..30|27-30] [BITS [K]]; BITS must be 0/1 and match K.\n"
Lerror:  .asciz "ERROR: allocation or CRC verification failed.\n"

// По 16 байт на вариант. Порядок соответствует строкам методички.
.section __TEXT,__const
.p2align 3
Ltable:
    .quad 16, 0x8005
    .quad  8, 0x07
    .quad 24, 0x5D6DCB
    .quad 16, 0x8BB7
    .quad  5, 0x05
    .quad 32, 0x1EDC6F41
    .quad 10, 0x233
    .quad 24, 0x864CFB
    .quad  8, 0x31
    .quad 32, 0x741B8CD7
    .quad 15, 0x4599
    .quad  4, 0x03
    .quad 32, 0x814141AB
    .quad 16, 0x1021
    .quad  8, 0xD5
    .quad 32, 0x04C11DB7
    .quad  6, 0x03
    .quad 64, 0x1B
    .quad 11, 0x385
    .quad 16, 0x1021
    .quad  5, 0x09
    .quad  6, 0x03
    .quad 16, 0x3D65
    .quad  7, 0x09
    .quad  8, 0x31
    .quad  8, 0x1D
    .quad 32, 0x2030B9C7
    .quad  5, 0x15
    .quad 12, 0x80F
    .quad 64, 0x42F0E1EBA9EA3693
    .quad 30, 0x2030B9C7      // дополнительный опыт 27-30
