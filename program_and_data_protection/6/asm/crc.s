// AArch64, Darwin. x0 — адрес проверенных ASCII-битов, x1 — их число,
// x2 — W (1..64), x3 — младшие W коэффициентов полинома.
// Результат в x0. Функция использует только регистры вызывающей стороны.
.text
.p2align 2
.globl _crc_remainder
_crc_remainder:
    mov     x4, #0
    sub     x5, x2, #1
    mov     x6, #-1
    neg     x7, x2
    lsr     x6, x6, x7      // маска из W единиц
    cbz     x1, Ldone
Ldivide:
    ldrb    w7, [x0], #1
    and     x7, x7, #1      // бит символа '0' или '1'
    lsr     x8, x4, x5      // старший бит до сдвига
    orr     x4, x7, x4, lsl #1
    and     x4, x4, x6
    cbz     x8, Lnext
    eor     x4, x4, x3
Lnext:
    subs    x1, x1, #1
    b.ne    Ldivide
Ldone:
    mov     x0, x4
    ret

// x0 — адрес конца сообщения, x1 — W, x2 — CRC. Пишем от младшего бита
// справа налево. Обнуляем байт после кадра для печати строки CRC.
.globl _append_crc
_append_crc:
    strb    wzr, [x0, x1]
Lappend:
    sub     x1, x1, #1
    and     w3, w2, #1
    add     w3, w3, #'0'
    strb    w3, [x0, x1]
    lsr     x2, x2, #1
    cbnz    x1, Lappend
    ret
